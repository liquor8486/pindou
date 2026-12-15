import 'package:flutter_test/flutter_test.dart';
import 'package:pindou/src/data/local_pattern_store.dart';
import 'package:pindou/src/data/pattern_record.dart';
import 'package:pindou/src/data/pattern_repository.dart';
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/pattern_sheet.dart';
import 'package:pindou/src/services/pattern_remote_data_source.dart';

void main() {
  const userId = 'user-1';
  final baseTime = DateTime.utc(2026, 12, 13);
  const bead = BeadColor(
    code: 'A01',
    series: 'A',
    hex: '#FF0000',
    red: 255,
    green: 0,
    blue: 0,
  );

  PatternRecord makeRecord({
    String id = 'pattern-1',
    String? owner = userId,
    String name = '本地图纸',
    DateTime? updatedAt,
    DateTime? deletedAt,
    PatternSyncStatus status = PatternSyncStatus.pending,
  }) {
    return PatternRecord(
      id: id,
      userId: owner,
      name: name,
      gridSize: 2,
      cells: const ['A01', 'A01', null, 'A01'],
      colorCounts: const {'A01': 3},
      createdAt: baseTime,
      updatedAt: updatedAt ?? baseTime,
      deletedAt: deletedAt,
      syncStatus: status,
      lastSyncError: null,
    );
  }

  test(
    'generated sheet stores only grid data and exact color counts locally',
    () async {
      final local = MemoryPatternLocalDataSource();
      final repo = PatternRepository(local: local, currentUserId: () => null);
      final sheet = PatternSheet(
        size: 2,
        cells: const [bead, null, bead, bead],
        palette: const [bead],
      );

      final saved = await repo.saveGeneratedSheet(sheet);

      expect(saved.name, '2×2 图纸');
      expect(saved.syncStatus, PatternSyncStatus.localOnly);
      expect(saved.cells, ['A01', null, 'A01', 'A01']);
      expect(saved.beadCount, 3);
      expect(
        saved.toLocalJson().keys,
        containsAll([
          'id',
          'user_id',
          'name',
          'grid_size',
          'cells',
          'color_counts',
          'created_at',
          'updated_at',
          'deleted_at',
        ]),
      );
      expect(saved.toLocalJson().keys, isNot(contains('image')));
      expect((await local.readAll()).single.id, saved.id);
      repo.dispose();
    },
  );

  test('newer cloud record wins local timestamp merge', () async {
    final local = MemoryPatternLocalDataSource([
      makeRecord(name: 'local', status: PatternSyncStatus.synced),
    ]);
    final remote = FakePatternRemote([
      makeRecord(
        name: 'cloud',
        updatedAt: baseTime.add(const Duration(minutes: 1)),
        status: PatternSyncStatus.synced,
      ),
    ]);
    final repo = PatternRepository(
      local: local,
      currentUserId: () => userId,
      remote: remote,
    );

    await repo.sync();

    expect(repo.visibleRecords.single.name, 'cloud');
    expect(remote.upserts, isEmpty);
    repo.dispose();
  });

  test('newer local update uploads and syncs to cloud', () async {
    final local = MemoryPatternLocalDataSource([
      makeRecord(
        name: 'local latest',
        updatedAt: baseTime.add(const Duration(minutes: 1)),
        status: PatternSyncStatus.synced,
      ),
    ]);
    final remote = FakePatternRemote([makeRecord(name: 'cloud old')]);
    final repo = PatternRepository(
      local: local,
      currentUserId: () => userId,
      remote: remote,
    );

    await repo.sync();

    expect(remote.upserts.single.name, 'local latest');
    expect(repo.visibleRecords.single.syncStatus, PatternSyncStatus.synced);
    repo.dispose();
  });

  test('a concurrently newer cloud edit wins after a stale upsert', () async {
    final local = MemoryPatternLocalDataSource([
      makeRecord(
        name: 'local upload',
        updatedAt: baseTime.add(const Duration(minutes: 1)),
        status: PatternSyncStatus.pending,
      ),
    ]);
    late final FakePatternRemote remote;
    remote = FakePatternRemote(
      [makeRecord(name: 'cloud snapshot')],
      onUpsert: (_) {
        remote.records[0] = makeRecord(
          name: 'concurrent cloud winner',
          updatedAt: baseTime.add(const Duration(minutes: 2)),
          status: PatternSyncStatus.synced,
        );
      },
    );
    final repo = PatternRepository(
      local: local,
      currentUserId: () => userId,
      remote: remote,
    );

    await repo.sync();

    expect(repo.visibleRecords.single.name, 'concurrent cloud winner');
    expect(repo.visibleRecords.single.syncStatus, PatternSyncStatus.synced);
    repo.dispose();
  });
  test(
    'soft deletion participates in last-write-wins sync and remains hidden',
    () async {
      final local = MemoryPatternLocalDataSource([
        makeRecord(status: PatternSyncStatus.synced),
      ]);
      final remote = FakePatternRemote([
        makeRecord(status: PatternSyncStatus.synced),
      ]);
      final repo = PatternRepository(
        local: local,
        currentUserId: () => userId,
        remote: remote,
      );
      await repo.load();

      await repo.softDelete('pattern-1');
      await repo.sync();

      expect(repo.visibleRecords, isEmpty);
      expect(remote.upserts.single.deletedAt, isNotNull);
      expect((await local.readAll()).single.deletedAt, isNotNull);
      repo.dispose();
    },
  );

  test(
    'sync failures preserve local record and expose retryable failed status',
    () async {
      final local = MemoryPatternLocalDataSource([makeRecord()]);
      final remote = FakePatternRemote([], shouldFail: true);
      final repo = PatternRepository(
        local: local,
        currentUserId: () => userId,
        remote: remote,
      );

      await expectLater(repo.sync(), throwsA(isA<StateError>()));

      expect(repo.visibleRecords.single.syncStatus, PatternSyncStatus.failed);
      expect(repo.lastSyncError, isNotNull);
      expect((await local.readAll()).single.id, 'pattern-1');
      repo.dispose();
    },
  );

  test('records belonging to another account stay hidden locally', () async {
    String? activeUser = userId;
    final local = MemoryPatternLocalDataSource([
      makeRecord(id: 'a-pattern', owner: 'user-1'),
      makeRecord(id: 'b-pattern', owner: 'user-2'),
      makeRecord(
        id: 'unclaimed',
        owner: null,
        status: PatternSyncStatus.localOnly,
      ),
    ]);
    final repo = PatternRepository(
      local: local,
      currentUserId: () => activeUser,
    );
    await repo.load();

    expect(
      repo.visibleRecords.map((record) => record.id),
      containsAll(['a-pattern', 'unclaimed']),
    );
    expect(
      repo.visibleRecords.map((record) => record.id),
      isNot(contains('b-pattern')),
    );

    activeUser = 'user-2';
    expect(
      repo.visibleRecords.map((record) => record.id),
      contains('b-pattern'),
    );
    expect(
      repo.visibleRecords.map((record) => record.id),
      isNot(contains('a-pattern')),
    );
    repo.dispose();
  });
  test('unclaimed local works transfer only when a user signs in', () async {
    String? currentUser;
    final local = MemoryPatternLocalDataSource([
      makeRecord(owner: null, status: PatternSyncStatus.localOnly),
    ]);
    final remote = FakePatternRemote([]);
    final repo = PatternRepository(
      local: local,
      currentUserId: () => currentUser,
      remote: remote,
    );
    await repo.load();
    expect(remote.upserts, isEmpty);

    currentUser = userId;
    await repo.handleAuthChanged();

    expect(remote.upserts.single.userId, userId);
    expect(repo.visibleRecords.single.syncStatus, PatternSyncStatus.synced);
    repo.dispose();
  });
}

class FakePatternRemote implements PatternRemoteDataSource {
  FakePatternRemote(this.records, {this.shouldFail = false, this.onUpsert});

  final List<PatternRecord> records;
  final bool shouldFail;
  final List<PatternRecord> upserts = <PatternRecord>[];
  final void Function(PatternRecord record)? onUpsert;

  @override
  Future<List<PatternRecord>> fetch({required String userId}) async {
    if (shouldFail) throw StateError('offline');
    return records.where((record) => record.userId == userId).toList();
  }

  @override
  Future<void> upsert({
    required PatternRecord record,
    required String userId,
  }) async {
    if (shouldFail) throw StateError('offline');
    upserts.add(record);
    onUpsert?.call(record);
  }
}
