import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:material_ui/material_ui.dart';
import 'package:pindou/src/data/pattern_record.dart';
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/features/library/pattern_thumbnail.dart';
import 'package:pindou/src/services/pattern_thumbnail_cache.dart';
import 'package:pindou/src/widgets/transparency_checkerboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pindou_thumbnails_');
  });
  tearDown(() => root.delete(recursive: true));

  test(
    'local and synced records render the stored color codes and alpha',
    () async {
      final cache = PatternThumbnailCache(cacheDirectory: () async => root);
      final palette = await BeadPalette.load();
      final first = palette.colors.first;
      final last = palette.colors.last;
      final local = _record(cells: [first.code, null, last.code, first.code]);
      final remote = PatternRecord.fromRemoteJson(
        _record(
          id: 'remote',
          cells: [last.code, last.code, first.code, null],
        ).toRemoteJson(remoteUserId: 'owner'),
      );

      final localPreview = image.decodePng((await cache.load(local))!)!;
      final remotePreview = image.decodePng((await cache.load(remote))!)!;

      expect((localPreview.width, localPreview.height), (2, 2));
      expect(_rgba(localPreview, 0, 0), [
        first.red,
        first.green,
        first.blue,
        255,
      ]);
      expect(localPreview.getPixel(1, 0).a, 0);
      expect(_rgba(remotePreview, 0, 0), [
        last.red,
        last.green,
        last.blue,
        255,
      ]);
      expect(remotePreview.getPixel(1, 1).a, 0);
    },
  );

  test(
    'deduplicates requests, reuses disk PNG and refreshes revised cells',
    () async {
      final palette = await BeadPalette.load();
      final first = palette.colors.first;
      final last = palette.colors.last;
      final record = _record(cells: [first.code, null, null, null]);
      final cache = PatternThumbnailCache(cacheDirectory: () async => root);

      final pending = cache.load(record);
      expect(cache.load(record), same(pending));
      final original = (await pending)!;
      expect(await cache.load(record), same(original));

      var paletteReads = 0;
      final nextSession = PatternThumbnailCache(
        cacheDirectory: () async => root,
        loadPalette: () async {
          paletteReads++;
          return palette;
        },
      );
      expect(await nextSession.load(record), original);
      expect(paletteReads, 0);

      final revised = record.copyWith(
        cells: [last.code, null, null, null],
        updatedAt: record.updatedAt.add(const Duration(microseconds: 1)),
      );
      final revisedPreview = image.decodePng(
        (await nextSession.load(revised))!,
      )!;
      expect(_rgba(revisedPreview, 0, 0), [
        last.red,
        last.green,
        last.blue,
        255,
      ]);
      expect(paletteReads, 1);
    },
  );

  test('rectangular thumbnail keeps aspect and transparent cells', () async {
    final palette = await BeadPalette.load();
    final first = palette.colors.first;
    final cache = PatternThumbnailCache(cacheDirectory: () async => root);
    final now = DateTime.utc(2026, 12, 15);
    final record = PatternRecord(
      id: 'rect-thumbnail',
      userId: null,
      name: '3×2 图纸',
      width: 3,
      height: 2,
      cells: [first.code, null, null, null, first.code, null],
      colorCounts: {first.code: 2},
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
      syncStatus: PatternSyncStatus.localOnly,
      lastSyncError: null,
    );

    final preview = image.decodePng((await cache.load(record))!)!;
    expect((preview.width, preview.height), (3, 2));
    expect(preview.getPixel(1, 0).a, 0);
    expect(preview.getPixel(1, 1).a, 255);
  });

  test('unavailable disk cache still permits a preview', () async {
    final palette = await BeadPalette.load();
    final record = _record(
      cells: [palette.colors.first.code, null, null, null],
    );
    final cache = PatternThumbnailCache(
      cacheDirectory: () async =>
          throw const FileSystemException('unavailable'),
    );
    expect(await cache.load(record), isNotNull);
  });

  testWidgets('legacy and invalid grids display the original fallback', (
    tester,
  ) async {
    final current = _record();
    final legacy = PatternRecord.fromLocalJson(
      current.toLocalJson()..remove('cells'),
    );
    final cache = PatternThumbnailCache(cacheDirectory: () async => root);
    for (final record in [
      legacy,
      current.copyWith(cells: ['UnknownCode', null, null, null]),
      current.copyWith(cells: [null, null, null, null]),
    ]) {
      expect(await tester.runAsync(() => cache.load(record)), isNull);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: PatternThumbnail(record: record, cache: cache),
          ),
        ),
      );
      expect(find.byType(TransparencyCheckerboard), findsOneWidget);
      final fallback = find.byIcon(Icons.grid_4x4_rounded);
      expect(fallback, findsOneWidget);
      expect(tester.getSize(fallback), const Size(50, 50));
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}

List<num> _rgba(image.Image preview, int x, int y) {
  final pixel = preview.getPixel(x, y);
  return [pixel.r, pixel.g, pixel.b, pixel.a];
}

PatternRecord _record({String id = 'local', List<String?> cells = const []}) {
  final now = DateTime.utc(2026, 12, 15);
  return PatternRecord(
    id: id,
    userId: null,
    name: '52×52 图纸',
    gridSize: 2,
    cells: cells,
    colorCounts: const {},
    createdAt: now,
    updatedAt: now,
    deletedAt: null,
    syncStatus: PatternSyncStatus.localOnly,
    lastSyncError: null,
  );
}
