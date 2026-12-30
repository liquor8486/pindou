import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/data/pattern_record.dart';
import 'package:pindou/src/domain/pattern_exporter.dart';
import 'package:pindou/src/domain/region_pattern_quantizer.dart';
import 'package:pindou/src/domain/subject_pattern_generator.dart';

const _colors = <BeadColor>[
  BeadColor(
    code: 'WHITE',
    series: 'test',
    hex: '#FFFFFF',
    red: 255,
    green: 255,
    blue: 255,
  ),
  BeadColor(
    code: 'BLACK',
    series: 'test',
    hex: '#000000',
    red: 0,
    green: 0,
    blue: 0,
  ),
  BeadColor(
    code: 'BLUE',
    series: 'test',
    hex: '#2868D8',
    red: 40,
    green: 104,
    blue: 216,
  ),
  BeadColor(
    code: 'RED',
    series: 'test',
    hex: '#E62828',
    red: 230,
    green: 40,
    blue: 40,
  ),
  BeadColor(
    code: 'PINK',
    series: 'test',
    hex: '#E878A8',
    red: 232,
    green: 120,
    blue: 168,
  ),
  BeadColor(
    code: 'GREEN',
    series: 'test',
    hex: '#40A850',
    red: 64,
    green: 168,
    blue: 80,
  ),
  BeadColor(
    code: 'YELLOW',
    series: 'test',
    hex: '#F0C830',
    red: 240,
    green: 200,
    blue: 48,
  ),
];

Uint8List _encode(img.Image source) =>
    Uint8List.fromList(img.encodePng(source));

void main() {
  test(
    'opaque image background stays gridded and enclosed white stays a bead',
    () {
      final source = img.Image(width: 128, height: 128, numChannels: 3);
      img.fill(source, color: img.ColorRgb8(255, 255, 255));
      img.fillCircle(
        source,
        x: 64,
        y: 64,
        radius: 42,
        color: img.ColorRgb8(40, 104, 216),
      );
      img.fillCircle(
        source,
        x: 64,
        y: 64,
        radius: 14,
        color: img.ColorRgb8(255, 255, 255),
      );
      final sheet = SubjectPatternGenerator.generate(
        imageBytes: _encode(source),
        colors: _colors,
      ).sheet;
      expect(sheet.cells.first, isNotNull);
      expect(sheet.colorAt(sheet.height ~/ 2, sheet.width ~/ 2)?.code, 'WHITE');
      expect(sheet.beadCount, sheet.cells.length);
      expect(sheet.inventory.values.reduce((a, b) => a + b), sheet.beadCount);
      final png = img.decodePng(PatternExporter.render(sheet, cellPixels: 16))!;
      expect(png.getPixel(8, 8).a, 255);
      final record = PatternRecord.fromSheet(
        id: 'test',
        userId: 'u',
        name: 'circle',
        sheet: sheet,
        now: DateTime.utc(2026),
        syncStatus: PatternSyncStatus.synced,
      );
      final restored = PatternRecord.fromRemoteJson(
        record.toRemoteJson(remoteUserId: 'u'),
      ).toSheet(BeadPalette(_colors));
      expect(
        restored.cells.map((c) => c?.code),
        orderedEquals(sheet.cells.map((c) => c?.code)),
      );
      expect(restored.inventory, sheet.inventory);
    },
  );
  test('white background and enclosed white are both kept as color cells', () {
    final source = img.Image(width: 140, height: 190, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      source,
      x1: 42,
      y1: 18,
      x2: 97,
      y2: 169,
      color: img.ColorRgb8(40, 104, 216),
    );
    img.fillRect(
      source,
      x1: 61,
      y1: 76,
      x2: 80,
      y2: 110,
      color: img.ColorRgb8(255, 255, 255),
    );

    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
    );
    final sheet = result.sheet;

    expect(result.complexity, SubjectComplexity.simple);
    expect(sheet.width, 40);
    expect(sheet.height, 54);
    expect(sheet.height - sheet.width, greaterThan(1));
    expect(sheet.inventory.keys, contains('WHITE'));
    expect(sheet.inventory.keys, contains('BLUE'));
    expect(sheet.inventory.keys, isNot(contains('BLACK')));
    expect(result.backgroundRemoved, isFalse);
    expect(result.backgroundChoiceAvailable, isFalse);
    expect(sheet.cells.every((color) => color != null), isTrue);
  });

  test('black border-connected background keeps enclosed black details', () {
    final source = img.Image(width: 180, height: 120, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(0, 0, 0));
    img.fillRect(
      source,
      x1: 25,
      y1: 20,
      x2: 154,
      y2: 99,
      color: img.ColorRgb8(255, 255, 255),
    );
    img.fillRect(
      source,
      x1: 76,
      y1: 43,
      x2: 90,
      y2: 57,
      color: img.ColorRgb8(0, 0, 0),
    );

    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
    );

    expect(result.sheet.width, 54);
    expect(result.sheet.height, 36);
    expect(result.sheet.inventory.keys, contains('WHITE'));
    expect(result.sheet.inventory.keys, contains('BLACK'));
    expect(result.backgroundRemoved, isFalse);
    expect(result.sheet.cells.every((color) => color != null), isTrue);
  });

  test(
    'white body, pink feature and dark eye stay visible on white backdrop',
    () {
      final source = img.Image(width: 96, height: 120, numChannels: 4);
      img.fill(source, color: img.ColorRgb8(255, 255, 255));
      img.fillRect(
        source,
        x1: 22,
        y1: 16,
        x2: 73,
        y2: 108,
        color: img.ColorRgb8(250, 249, 247),
      );
      img.fillRect(
        source,
        x1: 28,
        y1: 4,
        x2: 39,
        y2: 34,
        color: img.ColorRgb8(232, 120, 168),
      );
      img.fillCircle(
        source,
        x: 49,
        y: 52,
        radius: 3,
        color: img.ColorRgb8(0, 0, 0),
      );

      final result = SubjectPatternGenerator.generate(
        imageBytes: _encode(source),
        colors: _colors,
      );

      expect(result.backgroundRemoved, isFalse);
      expect(result.sheet.cells.every((color) => color != null), isTrue);
      expect(result.sheet.inventory.keys, contains('WHITE'));
      expect(result.sheet.inventory.keys, contains('PINK'));
      expect(result.sheet.inventory.keys, contains('BLACK'));
    },
  );

  test('keeps corner ornaments instead of guessing an opaque background', () {
    final source = img.Image(width: 160, height: 120, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      source,
      x1: 45,
      y1: 18,
      x2: 112,
      y2: 103,
      color: img.ColorRgb8(40, 104, 216),
    );
    // A detached feature inside the subject bounds remains part of the body.
    img.fillRect(
      source,
      x1: 70,
      y1: 43,
      x2: 75,
      y2: 48,
      color: img.ColorRgb8(0, 0, 0),
    );
    // A small decoration in the upper-left corner is outside the main body.
    img.fillRect(
      source,
      x1: 4,
      y1: 4,
      x2: 11,
      y2: 11,
      color: img.ColorRgb8(230, 40, 40),
    );

    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
    );

    expect(result.backgroundRemoved, isFalse);
    expect(result.sheet.width, 52);
    expect(result.sheet.height, 39);
    expect(result.sheet.inventory.keys, contains('BLUE'));
    expect(result.sheet.inventory.keys, contains('BLACK'));
    expect(result.sheet.inventory.keys, contains('RED'));
  });

  test('uses the entire opaque frame including marks at both corners', () {
    final source = img.Image(width: 100, height: 100, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(238, 224, 205));
    img.fillRect(
      source,
      x1: 19,
      y1: 17,
      x2: 80,
      y2: 82,
      color: img.ColorRgb8(40, 104, 216),
    );
    img.fillRect(
      source,
      x1: 0,
      y1: 0,
      x2: 5,
      y2: 5,
      color: img.ColorRgb8(0, 0, 0),
    );
    img.fillRect(
      source,
      x1: 94,
      y1: 94,
      x2: 99,
      y2: 99,
      color: img.ColorRgb8(0, 0, 0),
    );

    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
      includeStageDiagnostics: true,
    );

    expect(result.backgroundRemoved, isFalse);
    expect(result.sheet.size, 52);
    expect(result.sheet.width, 52);
    expect(result.sheet.height, 52);
    expect(result.diagnostics['legacyCandidateRetainedMask'], isNotNull);
  });

  test('full-frame sparse pixel texture remains intact', () {
    final source = img.Image(width: 100, height: 100, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(68, 160, 68));
    for (var y = 0; y < 100; y += 10) {
      for (var x = 0; x < 100; x += 10) {
        final accent = (x + y) % 20 == 0
            ? img.ColorRgb8(14, 112, 14)
            : img.ColorRgb8(73, 213, 73);
        img.fillRect(source, x1: x, y1: y, x2: x + 1, y2: y + 1, color: accent);
      }
    }
    for (var offset = 0; offset < 100; offset += 10) {
      source.setPixelRgb(99, offset, 14, 112, 14);
      source.setPixelRgb(offset, 99, 73, 213, 73);
    }

    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
      includeStageDiagnostics: true,
    );

    expect(result.backgroundRemoved, isFalse);
    expect(result.sheet.beadCount, result.sheet.cells.length);
    expect(result.backgroundChoiceAvailable, isFalse);
    expect(result.diagnostics['distributedPatternCheck'], isNotNull);
  });

  test('photographic diffuse border defaults to preserve, not crop', () {
    final source = img.Image(width: 120, height: 90, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(100, 80, 60));
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(
          x,
          y,
          (55 + x).clamp(0, 255),
          (35 + y).clamp(0, 255),
          (30 + ((x + y) % 61)).clamp(0, 255),
        );
      }
    }
    img.fillRect(
      source,
      x1: 35,
      y1: 20,
      x2: 84,
      y2: 69,
      color: img.ColorRgb8(230, 40, 40),
    );
    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
      includeStageDiagnostics: true,
    );

    expect(result.backgroundChoiceAvailable, isFalse);
    expect(result.preserveBackground, isTrue);
    expect(result.backgroundRemoved, isFalse);
    expect(result.sheet.width, greaterThanOrEqualTo(60));
    expect(result.sheet.width, lessThanOrEqualTo(78));
    expect(result.sheet.height, lessThan(result.sheet.width));
    expect(result.diagnostics['borderDistribution'], isNotNull);
  });

  test('preserve-background choice keeps detached corner decorations', () {
    final source = img.Image(width: 120, height: 100, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      source,
      x1: 35,
      y1: 20,
      x2: 84,
      y2: 79,
      color: img.ColorRgb8(40, 104, 216),
    );
    img.fillRect(
      source,
      x1: 4,
      y1: 4,
      x2: 12,
      y2: 12,
      color: img.ColorRgb8(230, 40, 40),
    );

    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
      preserveBackground: true,
    );

    expect(result.preserveBackground, isTrue);
    expect(result.sheet.inventory.keys, contains('RED'));
  });

  test(
    'transparent source preserves aspect and transparent holes as empty',
    () {
      final source = img.Image(width: 120, height: 80, numChannels: 4);
      img.fill(source, color: img.ColorRgba8(0, 0, 0, 0));
      img.fillRect(
        source,
        x1: 20,
        y1: 10,
        x2: 100,
        y2: 70,
        color: img.ColorRgb8(230, 40, 40),
      );
      for (var y = 31; y <= 47; y++) {
        for (var x = 55; x <= 68; x++) {
          source.setPixelRgba(x, y, 0, 0, 0, 0);
        }
      }

      final result = SubjectPatternGenerator.generate(
        imageBytes: _encode(source),
        colors: _colors,
      );

      expect(result.sheet.width, 52);
      expect(result.sheet.height, 39);
      expect(result.sheet.cells.any((color) => color == null), isTrue);
      expect(result.sheet.inventory.keys, contains('RED'));
      expect(result.backgroundChoiceAvailable, isFalse);
    },
  );

  test('simple image starts near 52 cells; simpler/finer preserves ratio', () {
    final source = img.Image(width: 160, height: 100, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      source,
      x1: 20,
      y1: 20,
      x2: 139,
      y2: 79,
      color: img.ColorRgb8(230, 40, 40),
    );
    final bytes = _encode(source);

    final simple = SubjectPatternGenerator.generate(
      imageBytes: bytes,
      colors: _colors,
    );
    final simpler = SubjectPatternGenerator.generate(
      imageBytes: bytes,
      colors: _colors,
      detailAdjustment: -6,
    );
    final finer = SubjectPatternGenerator.generate(
      imageBytes: bytes,
      colors: _colors,
      detailAdjustment: 6,
    );

    expect(simple.complexity, SubjectComplexity.simple);
    expect(simple.sheet.size, 52);
    expect(simple.sheet.inventory.length, lessThanOrEqualTo(12));
    expect(simpler.sheet.size, 52);
    expect(finer.sheet.size, 58);
    final originalRatio = simple.sheet.width / simple.sheet.height;
    expect(
      simpler.sheet.width / simpler.sheet.height,
      closeTo(originalRatio, .06),
    );
    expect(finer.sheet.width / finer.sheet.height, closeTo(originalRatio, .06));
  });

  test('separated same-color subjects raise content resolution', () {
    final single = img.Image(width: 140, height: 100, numChannels: 4);
    final multiple = img.Image(width: 140, height: 100, numChannels: 4);
    img.fill(single, color: img.ColorRgb8(255, 255, 255));
    img.fill(multiple, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      single,
      x1: 26,
      y1: 36,
      x2: 114,
      y2: 64,
      color: img.ColorRgb8(230, 40, 40),
    );
    for (final x in [40, 70, 100]) {
      img.fillCircle(
        multiple,
        x: x,
        y: 50,
        radius: 15,
        color: img.ColorRgb8(230, 40, 40),
      );
    }

    final one = SubjectPatternGenerator.generate(
      imageBytes: _encode(single),
      colors: _colors,
    );
    final many = SubjectPatternGenerator.generate(
      imageBytes: _encode(multiple),
      colors: _colors,
    );

    expect(
      (many.diagnostics['sizeDecision']
          as Map)['separatedProminentColorRegions'],
      greaterThan(
        (one.diagnostics['sizeDecision']
                as Map)['separatedProminentColorRegions']
            as int,
      ),
    );
    expect(many.sheet.size, greaterThan(one.sheet.size));
  });

  test(
    'complexity estimate is content-based and caps the long edge at 104',
    () {
      final source = img.Image(width: 80, height: 120, numChannels: 4);
      img.fill(source, color: img.ColorRgb8(20, 30, 40));
      for (var y = 0; y < source.height; y++) {
        for (var x = 0; x < source.width; x++) {
          source.setPixelRgb(
            x,
            y,
            (x * 37 + y * 19) % 256,
            (x * 11 + y * 43) % 256,
            (x * 53 + y * 7) % 256,
          );
        }
      }
      final palette = [
        ..._colors,
        for (var index = 0; index < 30; index++)
          BeadColor(
            code: 'C$index',
            series: 'test',
            hex: '#000000',
            red: (index * 71) % 256,
            green: (index * 113) % 256,
            blue: (index * 37) % 256,
          ),
      ];
      final result = SubjectPatternGenerator.generate(
        imageBytes: _encode(source),
        colors: palette,
        detailAdjustment: 100,
      );

      expect(result.complexity, SubjectComplexity.complex);
      expect(result.sheet.size, 104);
      expect(result.sheet.inventory.length, lessThanOrEqualTo(24));
      expect(result.sheet.width, lessThan(result.sheet.height));
    },
  );

  test('compact high-contrast minority feature remains a counted bead', () {
    final source = img.Image(width: 104, height: 104, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(40, 104, 216));
    // One source pixel expands to a compact 2x2 sample mode inside one output
    // cell; it has a high Lab contrast but is too small to win a majority.
    source.setPixelRgb(52, 52, 232, 120, 168);

    final result = SubjectPatternGenerator.generate(
      imageBytes: _encode(source),
      colors: _colors,
      includeStageDiagnostics: true,
    );

    expect(result.sheet.size, greaterThanOrEqualTo(52));
    expect(result.sheet.inventory.keys, contains('PINK'));
    expect(
      result.sheet.inventory.values.fold<int>(0, (sum, count) => sum + count),
      result.sheet.beadCount,
    );
  });

  test('small pink accent survives a crowded global color budget', () {
    final source = img.Image(width: 120, height: 120, numChannels: 4);
    final blocks = <img.Color>[
      img.ColorRgb8(230, 40, 40),
      img.ColorRgb8(64, 168, 80),
      img.ColorRgb8(40, 104, 216),
      img.ColorRgb8(240, 200, 48),
      img.ColorRgb8(255, 255, 255),
      img.ColorRgb8(0, 0, 0),
    ];
    for (var row = 0; row < 2; row++) {
      for (var column = 0; column < 3; column++) {
        img.fillRect(
          source,
          x1: column * 40,
          y1: row * 60,
          x2: column * 40 + 39,
          y2: row * 60 + 59,
          color: blocks[row * 3 + column],
        );
      }
    }
    // A connected 2x2 high-contrast accent sits within one 4x4 output cell.
    img.fillRect(
      source,
      x1: 10,
      y1: 10,
      x2: 11,
      y2: 11,
      color: img.ColorRgb8(232, 120, 168),
    );

    final result = RegionPatternQuantizer.generate(
      source: source,
      width: 30,
      height: 30,
      palette: _colors,
      maxColors: 6,
      alignContours: true,
      analysis: const SubjectImageAnalysis(
        type: SubjectImageType.flatIllustration,
        uniqueColorBins: 7,
        effectiveColorBins: 7,
        grayscaleFraction: .2,
        edgeDensity: .1,
        pixelGridScore: 0,
        pixelBlockSize: null,
      ),
    );

    expect(result.cells.any((color) => color?.code == 'PINK'), isTrue);
    expect(
      result.cells
          .whereType<BeadColor>()
          .map((color) => color.code)
          .toSet()
          .length,
      lessThanOrEqualTo(6),
    );
  });

  test('compact high-contrast minority mode is locked through cleanup', () {
    final source = img.Image(width: 80, height: 80, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(40, 104, 216));
    // A connected 2×2 mode covers 25% of one 4×4 source-cell footprint.
    img.fillRect(
      source,
      x1: 38,
      y1: 38,
      x2: 39,
      y2: 39,
      color: img.ColorRgb8(232, 120, 168),
    );

    final result = RegionPatternQuantizer.generate(
      source: source,
      width: 20,
      height: 20,
      palette: _colors,
      maxColors: 7,
      analysis: const SubjectImageAnalysis(
        type: SubjectImageType.flatIllustration,
        uniqueColorBins: 2,
        effectiveColorBins: 2,
        grayscaleFraction: 0,
        edgeDensity: .02,
        pixelGridScore: 0,
        pixelBlockSize: null,
      ),
    );

    expect(result.preservedFeatureCells, 1);
    expect(result.cells[9 * 20 + 9]?.code, 'PINK');
  });

  test('supported dark contour stays connected on a light subject', () {
    final source = img.Image(width: 120, height: 120, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(239, 226, 195));
    img.fillRect(
      source,
      x1: 32,
      y1: 32,
      x2: 87,
      y2: 87,
      color: img.ColorRgb8(255, 255, 255),
    );
    // One-pixel supported strokes deliberately occupy a minority of each
    // four-sample footprint, like a thin antialiased outline after reduction.
    for (var x = 31; x <= 88; x++) {
      source.setPixelRgb(x, 31, 64, 49, 55);
      source.setPixelRgb(x, 88, 64, 49, 55);
    }
    for (var y = 31; y <= 88; y++) {
      source.setPixelRgb(31, y, 64, 49, 55);
      source.setPixelRgb(88, y, 64, 49, 55);
    }
    img.fillRect(
      source,
      x1: 44,
      y1: 48,
      x2: 47,
      y2: 51,
      color: img.ColorRgb8(40, 104, 216),
    );
    img.fillRect(
      source,
      x1: 72,
      y1: 48,
      x2: 75,
      y2: 51,
      color: img.ColorRgb8(40, 104, 216),
    );
    img.fillRect(
      source,
      x1: 58,
      y1: 60,
      x2: 61,
      y2: 63,
      color: img.ColorRgb8(232, 120, 168),
    );

    final result = RegionPatternQuantizer.generate(
      source: source,
      width: 30,
      height: 30,
      palette: _colors,
      maxColors: 7,
      alignContours: true,
      analysis: const SubjectImageAnalysis(
        type: SubjectImageType.flatIllustration,
        uniqueColorBins: 4,
        effectiveColorBins: 4,
        grayscaleFraction: .1,
        edgeDensity: .08,
        pixelGridScore: 0,
        pixelBlockSize: null,
      ),
    );

    expect(result.preservedFeatureCells, greaterThan(8));
    expect(
      result.cells.where((cell) => cell?.code == 'BLACK').length,
      greaterThan(24),
    );
    expect(
      result.cells.where((cell) => cell?.code == 'BLUE').length,
      greaterThan(1),
    );
  });

  test(
    'supported diagonal outline modes are preserved as a connected stroke',
    () {
      final source = img.Image(width: 120, height: 120, numChannels: 4);
      img.fill(source, color: img.ColorRgb8(239, 226, 195));
      img.fillRect(
        source,
        x1: 32,
        y1: 32,
        x2: 87,
        y2: 87,
        color: img.ColorRgb8(255, 255, 255),
      );
      for (var step = 0; step < 58; step++) {
        source.setPixelRgb(31 + step, 31 + step, 64, 49, 55);
        source.setPixelRgb(31 + step, 32 + step, 64, 49, 55);
      }
      final result = RegionPatternQuantizer.generate(
        source: source,
        width: 30,
        height: 30,
        palette: _colors,
        maxColors: 7,
        alignContours: true,
        analysis: const SubjectImageAnalysis(
          type: SubjectImageType.flatIllustration,
          uniqueColorBins: 3,
          effectiveColorBins: 3,
          grayscaleFraction: .1,
          edgeDensity: .08,
          pixelGridScore: 0,
          pixelBlockSize: null,
        ),
      );

      final diagonal = [
        for (var index = 7; index < 22; index++)
          result.cells[index * 30 + index],
      ];
      expect(
        diagonal.where((color) => color?.code == 'BLACK').length,
        greaterThanOrEqualTo(14),
      );
    },
  );

  test('repeated sparse high-contrast modes survive in a low-color image', () {
    const darkGreen = BeadColor(
      code: 'DARK_GREEN',
      series: 'test',
      hex: '#007030',
      red: 0,
      green: 112,
      blue: 48,
    );
    final source = img.Image(width: 80, height: 80, numChannels: 4);
    img.fill(source, color: img.ColorRgb8(40, 168, 80));
    for (final point in const <(int, int)>[
      (1, 1),
      (6, 2),
      (12, 3),
      (17, 4),
      (3, 8),
      (9, 12),
    ]) {
      img.fillRect(
        source,
        x1: point.$1 * 4 + 1,
        y1: point.$2 * 4 + 1,
        x2: point.$1 * 4 + 2,
        y2: point.$2 * 4 + 2,
        color: img.ColorRgb8(0, 112, 48),
      );
    }

    final result = RegionPatternQuantizer.generate(
      source: source,
      width: 20,
      height: 20,
      palette: <BeadColor>[..._colors, darkGreen],
      maxColors: 7,
      analysis: const SubjectImageAnalysis(
        type: SubjectImageType.flatIllustration,
        uniqueColorBins: 2,
        effectiveColorBins: 2,
        grayscaleFraction: 0,
        edgeDensity: .1,
        pixelGridScore: 0,
        pixelBlockSize: null,
      ),
    );

    expect(result.preservedFeatureCells, greaterThanOrEqualTo(4));
    expect(result.cells.where((color) => color?.code != 'GREEN'), isNotEmpty);
  });

  test(
    'high effective color detail raises the default long edge toward 78',
    () {
      final source = img.Image(width: 120, height: 120, numChannels: 4);
      for (var row = 0; row < 6; row++) {
        for (var column = 0; column < 6; column++) {
          img.fillRect(
            source,
            x1: column * 20,
            y1: row * 20,
            x2: column * 20 + 19,
            y2: row * 20 + 19,
            color: img.ColorRgb8(
              (column * 41 + row * 17) % 256,
              (column * 13 + row * 47) % 256,
              (column * 59 + row * 23) % 256,
            ),
          );
        }
      }

      final result = SubjectPatternGenerator.generate(
        imageBytes: _encode(source),
        colors: _colors,
      );

      expect(
        result.diagnostics['effectiveColorBins95Percent'],
        greaterThanOrEqualTo(24),
      );
      expect(result.sheet.size, inInclusiveRange(70, 84));
      final flat = img.Image(width: 120, height: 120, numChannels: 4);
      img.fill(flat, color: img.ColorRgb8(255, 255, 255));
      img.fillRect(
        flat,
        x1: 25,
        y1: 25,
        x2: 94,
        y2: 94,
        color: img.ColorRgb8(230, 40, 40),
      );
      final simple = SubjectPatternGenerator.generate(
        imageBytes: _encode(flat),
        colors: _colors,
      );
      expect(result.sheet.size - simple.sheet.size, greaterThanOrEqualTo(15));
    },
  );

  test(
    'uncertain photographic border defaults to preserve-background choice',
    () {
      final source = img.Image(width: 80, height: 60, numChannels: 4);
      img.fill(source, color: img.ColorRgb8(20, 30, 40));
      for (var y = 0; y < source.height; y++) {
        for (var x = 0; x < source.width; x++) {
          source.setPixelRgb(
            x,
            y,
            80 + (x * 2) % 90,
            100 + (y * 2) % 90,
            110 + (x + y) % 80,
          );
        }
      }
      final result = SubjectPatternGenerator.generate(
        imageBytes: _encode(source),
        colors: _colors,
      );

      expect(result.backgroundChoiceAvailable, isFalse);
      expect(result.preserveBackground, isTrue);
      expect(result.backgroundRemoved, isFalse);
    },
  );

  test(
    'rescues a JPEG-connected neutral subject instead of making it background',
    () {
      final source = img.Image(width: 400, height: 480, numChannels: 4);
      img.fill(source, color: img.ColorRgb8(250, 238, 182));
      img.fillRect(
        source,
        x1: 80,
        y1: 80,
        x2: 319,
        y2: 399,
        color: img.ColorRgb8(90, 60, 40),
        alphaBlend: false,
      );
      img.fillRect(
        source,
        x1: 88,
        y1: 88,
        x2: 311,
        y2: 391,
        color: img.ColorRgb8(255, 255, 255),
        alphaBlend: false,
      );
      // A gradual JPEG-like light bridge reaches the border. The dark outline
      // on the other sides is the generic evidence that this is a subject fill.
      for (var x = 160; x <= 239; x++) {
        for (var y = 40; y < 88; y++) {
          final t = (y - 40) / 48;
          source.setPixelRgb(
            x,
            y,
            (250 + (255 - 250) * t).round(),
            (238 + (255 - 238) * t).round(),
            (182 + (255 - 182) * t).round(),
          );
        }
      }
      final result = SubjectPatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodeJpg(source, quality: 82)),
        colors: const [
          BeadColor(
            code: 'BG',
            series: 'test',
            hex: '#FAEEB6',
            red: 250,
            green: 238,
            blue: 182,
          ),
          BeadColor(
            code: 'DARK',
            series: 'test',
            hex: '#5A3C28',
            red: 90,
            green: 60,
            blue: 40,
          ),
          BeadColor(
            code: 'WHITE',
            series: 'test',
            hex: '#FFFFFF',
            red: 255,
            green: 255,
            blue: 255,
          ),
        ],
        includeStageDiagnostics: true,
      );

      expect(result.imageType, SubjectImageType.pixelArt);
      expect(result.backgroundRemoved, isFalse);
      expect(result.sheet.inventory, contains('WHITE'));
      expect(result.sheet.inventory, contains('BG'));
      expect(
        result.diagnostics['borderFlood'],
        containsPair('neutralSubjectRescuedPixels', greaterThan(0)),
      );
    },
  );
}
