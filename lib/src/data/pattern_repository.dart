import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../domain/pattern_sheet.dart';
import '../services/pattern_remote_data_source.dart';
import '../services/user_facing_error.dart';
import 'local_pattern_store.dart';
import 'pattern_record.dart';

class PatternRepository extends ChangeNotifier {
  PatternRepository({
    required this._local,
    required this._currentUserId,
    this._remote,
  });

  final PatternLocalDataSource _local;
  final String? Function() _currentUserId;
  final PatternRemoteDataSource? _remote;
  final Uuid _uuid = const Uuid();
  final List<PatternRecord> _records = <PatternRecord>[];
  Future<void>? _activeSync;
  bool _loaded = false;
  String? _lastSyncError;

  bool get isLoaded => _loaded;
  bool get canSync => _remote != null && _currentUserId() != null;
  String? get lastSyncError => _lastSyncError;
  List<PatternRecord> get allRecords => List.unmodifiable(_records);

  List<PatternRecord> get visibleRecords {
    final userId = _currentUserId();
    final visible = _records.where((record) {
      if (record.deletedAt != null) return false;
      if (record.userId == null) return true;
      return userId != null && record.userId == userId;
    }).toList();
    visible.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(visible);
  }

  Future<void> load() async {
    if (_loaded) return;
    _records
      ..clear()
      ..addAll(await _local.readAll());
    _loaded = true;
    notifyListeners();
  }

  Future<PatternRecord> saveGeneratedSheet(
    PatternSheet sheet, {
    String? name,
  }) async {
    await load();
    final now = DateTime.now().toUtc();
    final userId = _currentUserId();
    final record = PatternRecord.fromSheet(
      id: _uuid.v4(),
      userId: userId,
      name: name ?? '${sheet.width}×${sheet.height} 图纸',
      sheet: sheet,
      now: now,
      syncStatus: userId != null && _remote != null
          ? PatternSyncStatus.pending
          : PatternSyncStatus.localOnly,
    );
    _records.add(record);
    await _persist();
    notifyListeners();
    if (userId != null && _remote != null) unawaited(_syncIgnoringFailure());
    return record;
  }

  Future<PatternRecord> updateGeneratedSheet(
    String id,
    PatternSheet sheet,
  ) async {
    await load();
    final index = _records.indexWhere((record) => record.id == id);
    if (index < 0) return saveGeneratedSheet(sheet);
    final old = _records[index];
    final now = DateTime.now().toUtc();
    final userId = _currentUserId() ?? old.userId;
    final record = old.copyWith(
      userId: userId,
      name: '${sheet.width}×${sheet.height} 图纸',
      gridSize: sheet.width,
      width: sheet.width,
      height: sheet.height,
      cells: sheet.cells.map((color) => color?.code).toList(growable: false),
      colorCounts: Map<String, int>.from(sheet.inventory),
      updatedAt: now,
      clearDeletedAt: true,
      syncStatus: _remote != null && userId != null
          ? PatternSyncStatus.pending
          : PatternSyncStatus.localOnly,
      clearLastSyncError: true,
    );
    _records[index] = record;
    await _persist();
    notifyListeners();
    if (userId != null && _remote != null) unawaited(_syncIgnoringFailure());
    return record;
  }

  Future<void> rename(String id, String name) async {
    await load();
    final index = _records.indexWhere((record) => record.id == id);
    if (index < 0) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final old = _records[index];
    _records[index] = old.copyWith(
      name: trimmed,
      updatedAt: DateTime.now().toUtc(),
      syncStatus:
          _remote != null &&
              _currentUserId() == old.userId &&
              old.userId != null
          ? PatternSyncStatus.pending
          : old.syncStatus,
      clearLastSyncError: true,
    );
    await _persist();
    notifyListeners();
    if (canSync) unawaited(_syncIgnoringFailure());
  }

  Future<void> softDelete(String id) async {
    await load();
    final index = _records.indexWhere((record) => record.id == id);
    if (index < 0) return;
    final old = _records[index];
    final now = DateTime.now().toUtc();
    final userId = _currentUserId();
    _records[index] = old.copyWith(
      deletedAt: now,
      updatedAt: now,
      syncStatus: _remote != null && userId != null && old.userId == userId
          ? PatternSyncStatus.pending
          : old.syncStatus,
      clearLastSyncError: true,
    );
    await _persist();
    notifyListeners();
    if (canSync) unawaited(_syncIgnoringFailure());
  }

  Future<void> handleAuthChanged() async {
    await load();
    final userId = _currentUserId();
    if (userId != null) {
      var changed = false;
      for (var index = 0; index < _records.length; index++) {
        final record = _records[index];
        if (record.userId == null) {
          _records[index] = record.copyWith(
            userId: userId,
            syncStatus: _remote == null
                ? PatternSyncStatus.localOnly
                : PatternSyncStatus.pending,
            clearLastSyncError: true,
          );
          changed = true;
        }
      }
      if (changed) await _persist();
      notifyListeners();
      if (_remote != null) await _syncIgnoringFailure();
    } else {
      _lastSyncError = null;
      notifyListeners();
    }
  }

  Future<void> sync() {
    final active = _activeSync;
    if (active != null) return active;
    final future = _syncInternal();
    _activeSync = future;
    return future.whenComplete(() {
      _activeSync = null;
      if (canSync &&
          _records.any(
            (record) =>
                record.userId == _currentUserId() &&
                record.syncStatus == PatternSyncStatus.pending,
          )) {
        scheduleMicrotask(() => unawaited(_syncIgnoringFailure()));
      }
    });
  }

  Future<void> _syncIgnoringFailure() async {
    try {
      await sync();
    } catch (_) {
      // Local persistence remains usable when the network is unavailable.
    }
  }

  Future<void> _syncInternal() async {
    await load();
    final remote = _remote;
    final userId = _currentUserId();
    if (remote == null || userId == null) return;

    try {
      _lastSyncError = null;
      final remoteRecords = await remote.fetch(userId: userId);
      final remoteById = {
        for (final record in remoteRecords) record.id: record,
      };
      var changed = false;

      for (final remoteRecord in remoteRecords) {
        final index = _records.indexWhere(
          (record) => record.id == remoteRecord.id,
        );
        if (index < 0) {
          _records.add(remoteRecord);
          changed = true;
          continue;
        }
        final localRecord = _records[index];
        if (remoteRecord.updatedAt.isAfter(localRecord.updatedAt)) {
          _records[index] = remoteRecord;
          changed = true;
        } else if (localRecord.userId == userId &&
            localRecord.updatedAt.isAfter(remoteRecord.updatedAt)) {
          _records[index] = localRecord.copyWith(
            syncStatus: PatternSyncStatus.pending,
            clearLastSyncError: true,
          );
          changed = true;
        } else if (localRecord.syncStatus != PatternSyncStatus.synced) {
          _records[index] = localRecord.copyWith(
            syncStatus: PatternSyncStatus.synced,
            clearLastSyncError: true,
          );
          changed = true;
        }
      }

      final localForUser = _records
          .where((record) => record.userId == userId)
          .toList(growable: false);
      var attemptedUpload = false;
      for (final localRecord in localForUser) {
        final remoteRecord = remoteById[localRecord.id];
        final shouldUpload =
            remoteRecord == null ||
            localRecord.updatedAt.isAfter(remoteRecord.updatedAt) ||
            localRecord.syncStatus != PatternSyncStatus.synced;
        if (!shouldUpload) continue;

        attemptedUpload = true;
        await remote.upsert(record: localRecord, userId: userId);

        // Do not mark a newer local edit synced if it happened during the request.
        final currentIndex = _records.indexWhere(
          (record) => record.id == localRecord.id,
        );
        if (currentIndex >= 0 &&
            _records[currentIndex].updatedAt.isAtSameMomentAs(
              localRecord.updatedAt,
            )) {
          _records[currentIndex] = _records[currentIndex].copyWith(
            syncStatus: PatternSyncStatus.synced,
            clearLastSyncError: true,
          );
          changed = true;
        }
      }

      if (attemptedUpload) {
        // Re-read after writes so a concurrent, newer device edit remains the
        // winner even if it landed between our initial pull and upsert.
        final verifiedRecords = await remote.fetch(userId: userId);
        for (final remoteRecord in verifiedRecords) {
          final index = _records.indexWhere(
            (record) => record.id == remoteRecord.id,
          );
          if (index < 0) {
            _records.add(remoteRecord);
            changed = true;
            continue;
          }
          final localRecord = _records[index];
          if (remoteRecord.updatedAt.isAfter(localRecord.updatedAt)) {
            _records[index] = remoteRecord;
            changed = true;
          } else if (remoteRecord.updatedAt.isAtSameMomentAs(
                localRecord.updatedAt,
              ) &&
              localRecord.syncStatus != PatternSyncStatus.synced) {
            _records[index] = localRecord.copyWith(
              syncStatus: PatternSyncStatus.synced,
              clearLastSyncError: true,
            );
            changed = true;
          }
        }
      }

      if (changed) await _persist();
      notifyListeners();
    } catch (error) {
      final message = userFacingError(
        error,
        fallback: '图纸同步失败，请检查网络后重试。',
      );
      _lastSyncError = message;
      var changed = false;
      final userIdNow = _currentUserId();
      for (var index = 0; index < _records.length; index++) {
        final record = _records[index];
        if (record.userId == userIdNow &&
            record.syncStatus != PatternSyncStatus.synced) {
          _records[index] = record.copyWith(
            syncStatus: PatternSyncStatus.failed,
            lastSyncError: message,
          );
          changed = true;
        }
      }
      if (changed) await _persist();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _persist() => _local.writeAll(_records);
}
