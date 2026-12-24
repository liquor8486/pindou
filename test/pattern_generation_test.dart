import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/color_merge_strength.dart';
import 'package:pindou/src/domain/pattern_exporter.dart';
import 'package:pindou/src/domain/pattern_generator.dart';
import 'package:pindou/src/domain/pattern_sheet.dart';
import 'package:pindou/src/domain/region_pattern_quantizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled MARD color chart contains 221 unique codes', () async {
    final palette = await BeadPalette.load();
    expect(palette.colors, hasLength(221));
    expect(palette.colors.map((color) => color.code).toSet(), hasLength(221));
    expect(palette.colors.first.hex, matches(RegExp(r'^#[0-9A-Fa-f]{6}$')));
  });

  test('52 × 52 inventory exactly counts every non-transparent cell', () async {
    final palette = await BeadPalette.load();
    final source = img.Image(width: 104, height: 104, numChannels: 4);
    img.fill(source, color: img.ColorRgba8(245, 125, 90, 255));
    // The top-left 2×2 source pixels form one fully transparent grid cell.
    img.fillRect(
      source,
      x1: 0,
      y1: 0,
      x2: 1,
      y2: 1,
      color: img.ColorRgba8(0, 0, 0, 0),
      alphaBlend: false,
    );

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: 52,
      colors: palette.colors,
      maxColors: 221,
    );

    expect(sheet.cells, hasLength(52 * 52));
    expect(sheet.beadCount, 52 * 52 - 1);
    expect(
      sheet.inventory.values.fold<int>(0, (sum, count) => sum + count),
      sheet.beadCount,
    );
    expect(sheet.colorAt(0, 0), isNull);
    expect(sheet.colorAt(0, 1), isNotNull);
  });

  test('cell uses a dominant sampled pixel instead of an average color', () {
    const red = BeadColor(
      code: 'R',
      series: 'F',
      hex: '#FF0000',
      red: 255,
      green: 0,
      blue: 0,
    );
    const blue = BeadColor(
      code: 'B',
      series: 'C',
      hex: '#0000FF',
      red: 0,
      green: 0,
      blue: 255,
    );
    final source = img.Image(width: 10, height: 10, numChannels: 4);
    for (var y = 0; y < 10; y++) {
      for (var x = 0; x < 10; x++) {
        final color = x < 8 ? red : blue;
        source.setPixelRgba(x, y, color.red, color.green, color.blue, 255);
      }
    }

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: 1,
      colors: const [red, blue],
      maxColors: 1,
    );

    expect(sheet.colorAt(0, 0)?.code, 'R');
  });

  test('compact high-contrast minority mode survives every cleanup stage', () {
    final base = _bead('BASE', 218, 198, 156);
    final feature = _bead('FEATURE', 42, 24, 20);
    const size = 16;
    const cellPixels = 12;
    final source = img.Image(
      width: size * cellPixels,
      height: size * cellPixels,
      numChannels: 4,
    );
    img.fill(
      source,
      color: img.ColorRgba8(base.red, base.green, base.blue, 255),
    );
    // A compact 5x5 minority cluster occupies 17.4% of one cell. Neighboring
    // cells stay coherent, creating the high-contrast surround required by
    // the generic lock rule.
    img.fillRect(
      source,
      x1: 7 * cellPixels + 3,
      y1: 7 * cellPixels + 3,
      x2: 7 * cellPixels + 7,
      y2: 7 * cellPixels + 7,
      color: img.ColorRgba8(feature.red, feature.green, feature.blue, 255),
      alphaBlend: false,
    );

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: size,
      colors: [base, feature],
      maxColors: 2,
    );

    expect(sheet.colorAt(7, 7)?.code, 'FEATURE');
    expect(sheet.palette.map((color) => color.code), contains('FEATURE'));
    expect(sheet.inventory['FEATURE'], 1);
    expect(sheet.beadCount, size * size);
    expect(
      sheet.inventory.values.fold<int>(0, (sum, count) => sum + count),
      sheet.beadCount,
    );
  });

  test(
    'pixel-art sampling aligns offset 4px source cells to the 29x29 grid',
    () {
      final fixture = _pixelArtFixture(includeDots: false);
      final sheet = PatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodePng(fixture.image)),
        size: 29,
        colors: fixture.colors,
        maxColors: fixture.colors.length,
      );

      final mismatches = <String>[];
      for (var row = 0; row < 29; row++) {
        for (var column = 0; column < 29; column++) {
          final expected = fixture.expected[row * 29 + column];
          final actual = sheet.colorAt(row, column)?.code;
          if (actual != expected) {
            mismatches.add('($row,$column):$actual!=$expected');
          }
        }
      }
      expect(mismatches, isEmpty, reason: mismatches.take(30).join('; '));
      expect(sheet.beadCount, 29 * 29);
    },
  );

  test(
    'pixel-art block sampling keeps grouped eyes, nose, and cheeks together',
    () {
      final white = _bead('WHITE', 255, 255, 255);
      final outline = _bead('OUTLINE', 88, 58, 48);
      final pink = _bead('PINK', 242, 150, 142);
      const gridWidth = 11;
      const gridHeight = 10;
      const block = 12;
      final source = img.Image(
        width: gridWidth * block,
        height: gridHeight * block,
        numChannels: 4,
      );
      img.fill(
        source,
        color: img.ColorRgba8(white.red, white.green, white.blue, 255),
      );
      void cell(int row, int column, BeadColor color) {
        img.fillRect(
          source,
          x1: column * block,
          y1: row * block,
          x2: (column + 1) * block - 1,
          y2: (row + 1) * block - 1,
          color: img.ColorRgba8(color.red, color.green, color.blue, 255),
          alphaBlend: false,
        );
      }

      for (final coordinate in [
        (1, 2),
        (1, 3),
        (1, 7),
        (1, 8),
        (2, 1),
        (2, 9),
        (3, 1),
        (3, 9),
        (7, 1),
        (7, 9),
        (8, 2),
        (8, 3),
        (8, 4),
        (8, 6),
        (8, 7),
        (8, 8),
      ]) {
        cell(coordinate.$1, coordinate.$2, outline);
      }
      cell(4, 3, outline);
      cell(4, 7, outline);
      cell(6, 5, outline);
      cell(7, 3, pink);
      cell(7, 4, pink);
      cell(7, 6, pink);
      cell(7, 7, pink);

      final result = RegionPatternQuantizer.generate(
        source: source,
        width: gridWidth,
        height: gridHeight,
        palette: [white, outline, pink],
        maxColors: 3,
        analysis: const SubjectImageAnalysis(
          type: SubjectImageType.pixelArt,
          uniqueColorBins: 3,
          effectiveColorBins: 3,
          grayscaleFraction: 0,
          edgeDensity: .2,
          pixelGridScore: .9,
          pixelBlockSize: block,
        ),
      );

      expect(result.cells[4 * gridWidth + 3]?.code, 'OUTLINE');
      expect(result.cells[4 * gridWidth + 7]?.code, 'OUTLINE');
      expect(result.cells[6 * gridWidth + 5]?.code, 'OUTLINE');
      expect(result.cells[7 * gridWidth + 3]?.code, 'PINK');
      expect(result.cells[7 * gridWidth + 4]?.code, 'PINK');
      expect(result.cells[7 * gridWidth + 6]?.code, 'PINK');
      expect(result.cells[7 * gridWidth + 7]?.code, 'PINK');
    },
  );

  test(
    'pixel-art repeated minority mode survives while isolated specks do not',
    () {
      final fill = _bead('FILL', 72, 165, 72);
      final mark = _bead('MARK', 30, 88, 42);
      const grid = 24;
      const scale = 8;
      final repeated = img.Image(width: grid * scale, height: grid * scale);
      img.fill(
        repeated,
        color: img.ColorRgba8(fill.red, fill.green, fill.blue, 255),
      );
      for (var row = 2; row < grid; row += 4) {
        for (var column = 2; column < grid; column += 4) {
          repeated.setPixelRgba(
            column * scale + 3,
            row * scale + 3,
            mark.red,
            mark.green,
            mark.blue,
            255,
          );
        }
      }
      const analysis = SubjectImageAnalysis(
        type: SubjectImageType.pixelArt,
        uniqueColorBins: 2,
        effectiveColorBins: 2,
        grayscaleFraction: 0,
        edgeDensity: .1,
        pixelGridScore: .8,
        pixelBlockSize: scale,
      );
      final pattern = RegionPatternQuantizer.generate(
        source: repeated,
        width: grid,
        height: grid,
        palette: [fill, mark],
        maxColors: 2,
        analysis: analysis,
      );
      expect(
        pattern.cells.where((cell) => cell?.code == 'MARK').length,
        greaterThan(8),
      );
      final isolated = RegionPatternQuantizer.generate(
        source: repeated,
        width: grid,
        height: grid,
        palette: [fill, mark],
        maxColors: 2,
        analysis: analysis,
        preserveRepeatedPixelTexture: false,
      );
      expect(isolated.cells.every((cell) => cell?.code == 'FILL'), isTrue);

      final specks = img.Image(width: grid * scale, height: grid * scale);
      img.fill(
        specks,
        color: img.ColorRgba8(fill.red, fill.green, fill.blue, 255),
      );
      for (final coordinate in [(1, 2), (6, 17), (13, 8), (19, 19), (22, 4)]) {
        specks.setPixelRgba(
          coordinate.$1 * scale + 3,
          coordinate.$2 * scale + 3,
          mark.red,
          mark.green,
          mark.blue,
          255,
        );
      }
      final noise = RegionPatternQuantizer.generate(
        source: specks,
        width: grid,
        height: grid,
        palette: [fill, mark],
        maxColors: 2,
        analysis: analysis,
      );
      expect(noise.cells.every((cell) => cell?.code == 'FILL'), isTrue);
    },
  );

  test('near-color isolated cleanup preserves true features across all image families', () {
    final base = _bead('BASE', 184, 120, 96);
    final near = _bead('NEAR', 202, 120, 96);
    final feature = _bead('FEATURE', 30, 22, 20);
    const width = 12;
    const height = 12;
    const sourceCell = 8;
    final source = img.Image(
      width: width * sourceCell,
      height: height * sourceCell,
      numChannels: 4,
    );
    img.fill(
      source,
      color: img.ColorRgba8(base.red, base.green, base.blue, 255),
    );
    void paintCell(int row, int column, BeadColor color) {
      img.fillRect(
        source,
        x1: column * sourceCell,
        y1: row * sourceCell,
        x2: (column + 1) * sourceCell - 1,
        y2: (row + 1) * sourceCell - 1,
        color: img.ColorRgba8(color.red, color.green, color.blue, 255),
        alphaBlend: false,
      );
    }

    paintCell(4, 4, near);
    paintCell(8, 8, feature);
    for (final family in SubjectImageType.values) {
      final result = RegionPatternQuantizer.generate(
        source: source,
        width: width,
        height: height,
        palette: [base, near, feature],
        maxColors: 3,
        analysis: SubjectImageAnalysis(
          type: family,
          uniqueColorBins: 3,
          effectiveColorBins: 3,
          grayscaleFraction: family == SubjectImageType.lineArt ? .9 : 0,
          edgeDensity: .2,
          pixelGridScore: .9,
          pixelBlockSize: sourceCell,
        ),
      );
      expect(
        result.cells[4 * width + 4]?.code,
        'BASE',
        reason: '$family should merge an unsupported near-color island',
      );
      expect(
        result.cells[8 * width + 8]?.code,
        'FEATURE',
        reason: '$family should preserve a high-contrast source feature',
      );
    }
  });

  test(
    'region coherence calms near-color checkerboards but keeps a strong edge',
    () {
      final first = _bead('FIRST', 150, 100, 90);
      final second = _bead('SECOND', 158, 100, 90);
      final dark = _bead('DARK', 25, 24, 26);
      final light = _bead('LIGHT', 225, 220, 210);
      const grid = 12;
      const scale = 4;
      final noisy = img.Image(width: grid * scale, height: grid * scale);
      for (var y = 0; y < grid * scale; y++) {
        for (var x = 0; x < grid * scale; x++) {
          final color = ((x ~/ scale) + (y ~/ scale)).isEven ? first : second;
          noisy.setPixelRgba(x, y, color.red, color.green, color.blue, 255);
        }
      }
      final checker = RegionPatternQuantizer.generate(
        source: noisy,
        width: grid,
        height: grid,
        palette: [first, second],
        maxColors: 2,
        analysis: const SubjectImageAnalysis(
          type: SubjectImageType.photograph,
          uniqueColorBins: 2,
          effectiveColorBins: 2,
          grayscaleFraction: 0,
          edgeDensity: .2,
          pixelGridScore: 0,
          pixelBlockSize: null,
        ),
      );
      var colorTransitions = 0;
      for (var y = 0; y < grid; y++) {
        for (var x = 0; x < grid; x++) {
          final current = checker.cells[y * grid + x];
          if (x + 1 < grid &&
              current?.code != checker.cells[y * grid + x + 1]?.code) {
            colorTransitions++;
          }
          if (y + 1 < grid &&
              current?.code != checker.cells[(y + 1) * grid + x]?.code) {
            colorTransitions++;
          }
        }
      }
      expect(colorTransitions, lessThan(grid * grid));

      final edge = img.Image(width: grid * scale, height: grid * scale);
      for (var y = 0; y < grid * scale; y++) {
        for (var x = 0; x < grid * scale; x++) {
          final color = x < grid * scale ~/ 2 ? dark : light;
          edge.setPixelRgba(x, y, color.red, color.green, color.blue, 255);
        }
      }
      final sharp = RegionPatternQuantizer.generate(
        source: edge,
        width: grid,
        height: grid,
        palette: [dark, light],
        maxColors: 2,
        analysis: const SubjectImageAnalysis(
          type: SubjectImageType.photograph,
          uniqueColorBins: 2,
          effectiveColorBins: 2,
          grayscaleFraction: 0,
          edgeDensity: .1,
          pixelGridScore: 0,
          pixelBlockSize: null,
        ),
      );
      for (var y = 0; y < grid; y++) {
        expect(sharp.cells[y * grid + grid ~/ 2 - 1]?.code, 'DARK');
        expect(sharp.cells[y * grid + grid ~/ 2]?.code, 'LIGHT');
      }
    },
  );

  test('pixel-art classifier tolerates JPEG-like color variation', () {
    final fixture = _pixelArtFixture(includeDots: false);
    final compressed = img.decodeJpg(
      img.encodeJpg(fixture.image, quality: 82),
    )!;
    final analysis = RegionPatternQuantizer.analyze(compressed);

    expect(analysis.type, SubjectImageType.pixelArt);
    expect(analysis.pixelGridScore, greaterThan(.18));
    expect(analysis.pixelBlockSize, isNotNull);
    expect(analysis.effectiveColorBins, lessThan(72));
  });

  test('JPEG-compressed flat art uses robust color coverage for classification', () {
    final source = img.Image(width: 192, height: 144, numChannels: 3);
    img.fill(source, color: img.ColorRgb8(250, 236, 214));
    img.fillCircle(
      source,
      x: 94,
      y: 78,
      radius: 54,
      color: img.ColorRgb8(190, 116, 66),
    );
    img.fillCircle(
      source,
      x: 73,
      y: 78,
      radius: 6,
      color: img.ColorRgb8(50, 32, 28),
    );
    img.fillCircle(
      source,
      x: 116,
      y: 78,
      radius: 6,
      color: img.ColorRgb8(50, 32, 28),
    );
    img.fillCircle(
      source,
      x: 94,
      y: 93,
      radius: 9,
      color: img.ColorRgb8(238, 143, 145),
    );
    final compressed = img.decodeJpg(img.encodeJpg(source, quality: 78))!;
    final analysis = RegionPatternQuantizer.analyze(compressed);

    expect(analysis.uniqueColorBins, greaterThan(72));
    expect(analysis.effectiveColorBins, lessThanOrEqualTo(32));
    expect(analysis.type, SubjectImageType.flatIllustration);
  });

  test('smooth natural photo remains on the photo path', () {
    final samples = <img.Image>[_photoLikeSample(0), _photoLikeSample(1)];
    for (final sample in samples) {
      final analysis = RegionPatternQuantizer.analyze(sample);
      expect(analysis.type, SubjectImageType.photograph);
    }
  });

  test(
    'Lab smoothing calms textured flats without blurring a sharp edge or eye',
    () {
      final flat = _bead('FLAT', 132, 94, 76);
      final light = _bead('LIGHT', 224, 220, 210);
      final eye = _bead('EYE', 18, 16, 16);
      const size = 16;
      const cellPixels = 10;
      final source = img.Image(
        width: size * cellPixels,
        height: size * cellPixels,
        numChannels: 4,
      );
      for (var y = 0; y < source.height; y++) {
        for (var x = 0; x < source.width; x++) {
          final base = x < source.width ~/ 2 ? flat : light;
          // Low-amplitude, non-periodic channel texture deliberately makes
          // this unlike a pixel-art grid while retaining a hard silhouette.
          final redNoise = (x * 17 + y * 31) % 17 - 8;
          final greenNoise = (x * 29 + y * 13) % 17 - 8;
          final blueNoise = (x * 7 + y * 23) % 17 - 8;
          source.setPixelRgba(
            x,
            y,
            (base.red + redNoise).clamp(0, 255),
            (base.green + greenNoise).clamp(0, 255),
            (base.blue + blueNoise).clamp(0, 255),
            255,
          );
        }
      }
      img.fillRect(
        source,
        x1: 45,
        y1: 45,
        x2: 46,
        y2: 46,
        color: img.ColorRgba8(18, 16, 16, 255),
        alphaBlend: false,
      );

      final sheet = PatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodePng(source)),
        size: size,
        colors: [flat, light, eye],
        maxColors: 3,
      );

      expect(sheet.colorAt(4, 4)?.code, 'EYE');
      for (var row = 0; row < size; row++) {
        for (var column = 0; column < size; column++) {
          if (row == 4 && column == 4) continue;
          expect(
            sheet.colorAt(row, column)?.code,
            column < size ~/ 2 ? 'FLAT' : 'LIGHT',
            reason: 'strong silhouette boundary must stay on the source edge',
          );
        }
      }
      expect(sheet.palette.length, lessThanOrEqualTo(3));
      expect(sheet.beadCount, size * size);
    },
  );

  test(
    'pixel-art cleanup flattens close background dots but keeps face details',
    () {
      final fixture = _pixelArtFixture();
      final sheet = PatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodePng(fixture.image)),
        size: 29,
        colors: fixture.colors,
        maxColors: fixture.colors.length,
      );

      expect(sheet.colorAt(2, 2)?.code, 'BG');
      expect(sheet.colorAt(21, 3)?.code, 'BG');
      expect(sheet.colorAt(9, 9)?.code, 'EYE');
      expect(sheet.colorAt(10, 10)?.code, 'CHEEK');
      expect(sheet.colorAt(9, 18)?.code, 'EYE');
      expect(sheet.colorAt(11, 20)?.code, 'CHEEK');
      expect(
        sheet.inventory.values.fold<int>(0, (sum, value) => sum + value),
        29 * 29,
      );
    },
  );

  test('photo-like gradients keep complete coverage and a bounded palette', () {
    final palette = <BeadColor>[
      _bead('DARK', 38, 48, 62),
      _bead('BLUE', 56, 112, 156),
      _bead('GREEN', 110, 150, 88),
      _bead('SKIN', 224, 174, 132),
      _bead('LIGHT', 238, 224, 198),
      _bead('WHITE', 250, 249, 246),
    ];
    final samples = <img.Image>[_photoLikeSample(0), _photoLikeSample(1)];
    for (var sampleIndex = 0; sampleIndex < samples.length; sampleIndex++) {
      for (final size in [29, 52]) {
        final sheet = PatternGenerator.generate(
          imageBytes: Uint8List.fromList(img.encodePng(samples[sampleIndex])),
          size: size,
          colors: palette,
          maxColors: palette.length,
        );
        expect(sheet.beadCount, size * size);
        expect(
          sheet.inventory.values.fold<int>(0, (sum, count) => sum + count),
          size * size,
        );
        expect(sheet.palette.length, lessThanOrEqualTo(palette.length));
      }
    }
  });

  test(
    'coherent high-contrast detail survives; single-pixel noise does not',
    () {
      final background = _bead('BG', 205, 207, 205);
      final black = _bead('BLACK', 15, 15, 15);
      final colors = [background, black];

      Uint8List encode({required bool cluster}) {
        final source = img.Image(width: 10, height: 10, numChannels: 4);
        img.fill(source, color: img.ColorRgba8(205, 207, 205, 255));
        if (cluster) {
          img.fillRect(
            source,
            x1: 4,
            y1: 4,
            x2: 5,
            y2: 5,
            color: img.ColorRgba8(15, 15, 15, 255),
            alphaBlend: false,
          );
        } else {
          source.setPixelRgba(4, 4, 15, 15, 15, 255);
        }
        return Uint8List.fromList(img.encodePng(source));
      }

      final detail = PatternGenerator.generate(
        imageBytes: encode(cluster: true),
        size: 1,
        colors: colors,
        maxColors: 2,
      );
      final noise = PatternGenerator.generate(
        imageBytes: encode(cluster: false),
        size: 1,
        colors: colors,
        maxColors: 2,
      );

      expect(detail.colorAt(0, 0)?.code, 'BLACK');
      expect(noise.colorAt(0, 0)?.code, 'BG');
    },
  );

  test('background speckles flatten while coherent shadows remain', () {
    final background = _bead('BG', 240, 240, 240);
    final speck = _bead('SPECK', 246, 246, 246);
    final shadow = _bead('SHADOW', 214, 214, 214);
    final source = img.Image(width: 17, height: 17, numChannels: 4);
    img.fill(source, color: img.ColorRgba8(240, 240, 240, 255));
    source.setPixelRgba(3, 3, 246, 246, 246, 255);
    img.fillRect(
      source,
      x1: 8,
      y1: 8,
      x2: 11,
      y2: 11,
      color: img.ColorRgba8(214, 214, 214, 255),
      alphaBlend: false,
    );

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: 17,
      colors: [background, speck, shadow],
      maxColors: 3,
    );

    expect(sheet.colorAt(3, 3)?.code, 'BG');
    expect(sheet.colorAt(9, 9)?.code, 'SHADOW');
    expect(sheet.beadCount, 17 * 17);
    expect(
      sheet.inventory.values.fold<int>(0, (sum, count) => sum + count),
      17 * 17,
    );
  });

  test('near-identical rare colors merge without changing bead count', () {
    final base = _bead('BASE', 80, 80, 80);
    final rare = _bead('RARE', 82, 82, 82);
    final source = img.Image(width: 2, height: 2, numChannels: 4);
    source.setPixelRgba(0, 0, 80, 80, 80, 255);
    source.setPixelRgba(1, 0, 80, 80, 80, 255);
    source.setPixelRgba(0, 1, 80, 80, 80, 255);
    source.setPixelRgba(1, 1, 82, 82, 82, 255);

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: 2,
      colors: [base, rare],
      maxColors: 2,
    );

    expect(sheet.cells, everyElement(base));
    expect(sheet.inventory, {'BASE': 4});
    expect(
      sheet.inventory.values.fold<int>(0, (sum, count) => sum + count),
      sheet.beadCount,
    );
  });

  test(
    'spatial optimization converges a flat alternating Lab checkerboard',
    () {
      final first = _bead('GRAY-A', 100, 100, 100);
      final second = _bead('GRAY-B', 134, 134, 134);
      const size = 9;
      const cellPixels = 8;
      final source = img.Image(
        width: size * cellPixels,
        height: size * cellPixels,
        numChannels: 4,
      );
      for (var row = 0; row < size; row++) {
        for (var column = 0; column < size; column++) {
          final value = (row + column).isEven ? 117 : 120;
          img.fillRect(
            source,
            x1: column * cellPixels,
            y1: row * cellPixels,
            x2: (column + 1) * cellPixels - 1,
            y2: (row + 1) * cellPixels - 1,
            color: img.ColorRgba8(value, value, value, 255),
            alphaBlend: false,
          );
        }
      }

      final sheet = PatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodePng(source)),
        size: size,
        colors: [first, second],
        maxColors: 2,
      );

      expect(sheet.palette.length, 1);
      expect(sheet.beadCount, size * size);
    },
  );

  test('high-contrast source boundary stays sharp under spatial penalty', () {
    final dark = _bead('DARK', 20, 24, 28);
    final light = _bead('LIGHT', 245, 242, 236);
    const size = 8;
    const cellPixels = 10;
    final source = img.Image(
      width: size * cellPixels,
      height: size * cellPixels,
      numChannels: 4,
    );
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final color = column < size ~/ 2 ? dark : light;
        img.fillRect(
          source,
          x1: column * cellPixels,
          y1: row * cellPixels,
          x2: (column + 1) * cellPixels - 1,
          y2: (row + 1) * cellPixels - 1,
          color: img.ColorRgba8(color.red, color.green, color.blue, 255),
          alphaBlend: false,
        );
      }
    }

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: size,
      colors: [dark, light],
      maxColors: 2,
    );

    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        expect(sheet.colorAt(row, column)?.code, column < 4 ? 'DARK' : 'LIGHT');
      }
    }
  });

  test('protected detail cell is exempt from the spatial penalty', () {
    final background = _bead('BG', 205, 207, 205);
    final eye = _bead('EYE', 15, 15, 15);
    const size = 7;
    const cellPixels = 10;
    final source = img.Image(
      width: size * cellPixels,
      height: size * cellPixels,
      numChannels: 4,
    );
    img.fill(source, color: img.ColorRgba8(205, 207, 205, 255));
    img.fillRect(
      source,
      x1: 3 * cellPixels + 4,
      y1: 3 * cellPixels + 4,
      x2: 3 * cellPixels + 5,
      y2: 3 * cellPixels + 5,
      color: img.ColorRgba8(15, 15, 15, 255),
      alphaBlend: false,
    );

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: size,
      colors: [background, eye],
      maxColors: 2,
      mergeStrength: ColorMergeStrength.strong,
    );

    expect(sheet.colorAt(3, 3)?.code, 'EYE');
    expect(
      sheet.cells.where((cell) => cell?.code == 'EYE').length,
      1,
      reason: 'isolated source noise must not multiply into protected details',
    );
  });

  test('palette budget gives highest-contrast details first claim', () {
    const size = 7;
    const cellPixels = 10;
    final background = _bead('BG', 190, 190, 190);
    final softDetail = _bead('SOFT', 210, 80, 70);
    final mediumDetail = _bead('MEDIUM', 90, 150, 80);
    final eye = _bead('EYE', 8, 8, 10);
    final source = img.Image(
      width: size * cellPixels,
      height: size * cellPixels,
      numChannels: 4,
    );
    img.fill(
      source,
      color: img.ColorRgba8(
        background.red,
        background.green,
        background.blue,
        255,
      ),
    );

    void fillCell(int row, int column, BeadColor color) {
      img.fillRect(
        source,
        x1: column * cellPixels,
        y1: row * cellPixels,
        x2: (column + 1) * cellPixels - 1,
        y2: (row + 1) * cellPixels - 1,
        color: img.ColorRgba8(color.red, color.green, color.blue, 255),
      );
    }

    fillCell(1, 1, softDetail);
    fillCell(3, 3, mediumDetail);
    fillCell(5, 5, eye);

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: size,
      colors: [background, softDetail, mediumDetail, eye],
      maxColors: 3,
    );

    expect(sheet.palette.length, lessThanOrEqualTo(3));
    expect(sheet.palette.map((color) => color.code), contains('EYE'));
    expect(sheet.colorAt(5, 5)?.code, 'EYE');
    expect(sheet.beadCount, size * size);
  });

  test(
    'detail target stays distinct when nearest MARD code matches surround',
    () {
      const size = 7;
      const cellPixels = 1;
      final background = _bead('BG', 95, 95, 95);
      final separated = _bead('DETAIL', 115, 115, 115);
      final source = img.Image(
        width: size * cellPixels,
        height: size * cellPixels,
        numChannels: 4,
      );
      img.fill(source, color: img.ColorRgba8(95, 95, 95, 255));
      img.fillRect(
        source,
        x1: 3 * cellPixels,
        y1: 3 * cellPixels,
        x2: 4 * cellPixels - 1,
        y2: 4 * cellPixels - 1,
        color: img.ColorRgba8(0, 0, 0, 255),
      );

      final sheet = PatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodePng(source)),
        size: size,
        colors: [background, separated],
        maxColors: 2,
      );

      expect(sheet.colorAt(3, 3)?.code, 'DETAIL');
      expect(sheet.colorAt(3, 2)?.code, 'BG');
      expect(sheet.beadCount, size * size);
    },
  );

  test('multiple salient regions share a capped palette without vanishing', () {
    const size = 9;
    const cellPixels = 8;
    final background = _bead('BG', 190, 190, 190);
    final firstDetail = _bead('DARK-A', 12, 24, 38);
    final secondDetail = _bead('DARK-B', 45, 13, 22);
    final source = img.Image(
      width: size * cellPixels,
      height: size * cellPixels,
      numChannels: 4,
    );
    img.fill(source, color: img.ColorRgba8(190, 190, 190, 255));
    for (final detail in [firstDetail, secondDetail]) {
      final column = detail == firstDetail ? 2 : 6;
      img.fillRect(
        source,
        x1: column * cellPixels,
        y1: column * cellPixels,
        x2: (column + 1) * cellPixels - 1,
        y2: (column + 1) * cellPixels - 1,
        color: img.ColorRgba8(detail.red, detail.green, detail.blue, 255),
      );
    }

    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: size,
      colors: [background, firstDetail, secondDetail],
      maxColors: 2,
    );

    expect(sheet.colorAt(2, 2)?.code, isNot('BG'));
    expect(sheet.colorAt(6, 6)?.code, isNot('BG'));
    expect(sheet.palette.length, lessThanOrEqualTo(2));
    expect(sheet.beadCount, size * size);
  });

  test(
    'rare low-contrast color merges without changing bead count or budget',
    () {
      final base = _bead('BASE', 100, 100, 100);
      final shadow = _bead('SHADOW', 200, 200, 200);
      final rare = _bead('RARE', 150, 150, 150);
      const size = 7;
      const cellPixels = 8;
      final source = img.Image(
        width: size * cellPixels,
        height: size * cellPixels,
        numChannels: 4,
      );
      img.fill(source, color: img.ColorRgba8(100, 100, 100, 255));
      for (var row = 2; row <= 4; row++) {
        for (var column = 2; column <= 4; column++) {
          img.fillRect(
            source,
            x1: column * cellPixels,
            y1: row * cellPixels,
            x2: (column + 1) * cellPixels - 1,
            y2: (row + 1) * cellPixels - 1,
            color: img.ColorRgba8(200, 200, 200, 255),
            alphaBlend: false,
          );
        }
      }
      img.fillRect(
        source,
        x1: 3 * cellPixels,
        y1: 3 * cellPixels,
        x2: 4 * cellPixels - 1,
        y2: 4 * cellPixels - 1,
        color: img.ColorRgba8(150, 150, 150, 255),
        alphaBlend: false,
      );

      final sheet = PatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodePng(source)),
        size: size,
        colors: [base, shadow, rare],
        maxColors: 3,
      );

      expect(sheet.palette.map((color) => color.code), isNot(contains('RARE')));
      expect(sheet.palette.length, lessThanOrEqualTo(3));
      expect(sheet.beadCount, size * size);
      expect(
        sheet.inventory.values.fold<int>(0, (sum, count) => sum + count),
        size * size,
      );
    },
  );

  test(
    'automatic budgets cap palette while manual maxColors takes priority',
    () {
      final colors = List<BeadColor>.generate(
        12,
        (index) => _bead('C$index', 20 + index * 18, 50 + index * 12, 90),
      );
      final source = img.Image(width: 120, height: 120, numChannels: 4);
      for (var y = 0; y < source.height; y++) {
        for (var x = 0; x < source.width; x++) {
          final index = (x ~/ 10 + y ~/ 10) % colors.length;
          final color = colors[index];
          source.setPixelRgba(x, y, color.red, color.green, color.blue, 255);
        }
      }
      final bytes = Uint8List.fromList(img.encodePng(source));
      final budgeted = PatternGenerator.generate(
        imageBytes: bytes,
        size: 29,
        colors: colors,
        maxColors: 18,
      );
      final manual = PatternGenerator.generate(
        imageBytes: bytes,
        size: 29,
        colors: colors,
        maxColors: 2,
      );

      expect(budgeted.palette.length, lessThanOrEqualTo(18));
      expect(manual.palette.length, lessThanOrEqualTo(2));
      expect(manual.beadCount, 29 * 29);
      expect(
        manual.inventory.values.fold<int>(0, (sum, count) => sum + count),
        manual.beadCount,
      );
    },
  );

  test('stronger Lab merge never adds shades or loses beads', () {
    final colors = [
      _bead('GRAY-A', 130, 130, 130),
      _bead('GRAY-B', 136, 136, 136),
      _bead('GRAY-C', 153, 153, 153),
      _bead('BLUE', 30, 80, 190),
    ];
    final source = img.Image(width: 20, height: 20, numChannels: 4);
    final regions = [
      (0, 0, colors[0]),
      (1, 0, colors[1]),
      (0, 1, colors[2]),
      (1, 1, colors[3]),
    ];
    for (final (column, row, color) in regions) {
      img.fillRect(
        source,
        x1: column * 10,
        y1: row * 10,
        x2: column * 10 + 9,
        y2: row * 10 + 9,
        color: img.ColorRgba8(color.red, color.green, color.blue, 255),
        alphaBlend: false,
      );
    }

    generate(ColorMergeStrength strength) => PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: 2,
      colors: colors,
      maxColors: colors.length,
      mergeStrength: strength,
    );

    final light = generate(ColorMergeStrength.light);
    final balanced = generate(ColorMergeStrength.balanced);
    expect(
      balanced.inventory.length,
      lessThanOrEqualTo(light.inventory.length),
    );
    expect(light.beadCount, 4);
    expect(balanced.beadCount, 4);
    expect(
      balanced.inventory.values.fold<int>(0, (sum, count) => sum + count),
      4,
    );
  });

  test('export creates a readable PNG with the requested dimensions', () async {
    final palette = await BeadPalette.load();
    final source = img.Image(width: 29, height: 29, numChannels: 4);
    img.fill(source, color: img.ColorRgba8(80, 160, 100, 255));
    final sheet = PatternGenerator.generate(
      imageBytes: Uint8List.fromList(img.encodePng(source)),
      size: 29,
      colors: palette.colors,
      maxColors: 32,
    );

    final exported = img.decodeImage(PatternExporter.render(sheet));
    expect(exported, isNotNull);
    expect(exported!.width, 29 * 34);
    expect(exported.height, 29 * 34);
  });

  test('rectangular PNG exports preserve transparent empty cells', () {
    final coral = _bead('CORAL', 235, 90, 70);
    final sheet = PatternSheet(
      width: 3,
      height: 2,
      cells: [coral, null, null, null, coral, null],
      palette: [coral],
    );
    final exported = img.decodeImage(
      PatternExporter.render(sheet, cellPixels: 4),
    )!;

    expect(sheet.beadCount, 2);
    expect(exported.width, 12);
    expect(exported.height, 8);
    expect(exported.getPixel(1, 1).a, 255);
    expect(exported.getPixel(5, 1).a, 0);
    expect(exported.getPixel(9, 5).a, 0);
  });
}

class _PixelArtFixture {
  const _PixelArtFixture(this.image, this.colors, this.expected);
  final img.Image image;
  final List<BeadColor> colors;
  final List<String> expected;
}

BeadColor _bead(String code, int red, int green, int blue) => BeadColor(
  code: code,
  series: 'test',
  hex:
      '#${red.toRadixString(16).padLeft(2, '0')}${green.toRadixString(16).padLeft(2, '0')}${blue.toRadixString(16).padLeft(2, '0')}',
  red: red,
  green: green,
  blue: blue,
);

_PixelArtFixture _pixelArtFixture({bool includeDots = true}) {
  const block = 4;
  const offsetX = 2;
  const offsetY = 1;
  const size = 29;
  final background = _bead('BG', 205, 207, 205);
  final closeDot = _bead('DOT', 212, 214, 212);
  final bunny = _bead('BUNNY', 246, 241, 220);
  final bear = _bead('BEAR', 142, 91, 58);
  final eye = _bead('EYE', 28, 24, 25);
  final cheek = _bead('CHEEK', 232, 115, 127);
  final colors = [background, closeDot, bunny, bear, eye, cheek];
  final expected = List<String>.filled(size * size, 'BG');
  void put(int row, int column, String code) {
    expected[row * size + column] = code;
  }

  // Two simple, original pixel-art characters: a rabbit and a bear.
  for (var row = 7; row <= 14; row++) {
    for (var column = 6; column <= 12; column++) {
      if (row == 7 && (column < 8 || column > 10)) continue;
      put(row, column, 'BUNNY');
    }
  }
  for (final row in [4, 5, 6]) {
    put(row, 7, 'BUNNY');
    put(row, 10, 'BUNNY');
  }
  put(9, 9, 'EYE');
  put(10, 10, 'CHEEK');

  for (var row = 8; row <= 14; row++) {
    for (var column = 17; column <= 23; column++) {
      put(row, column, 'BEAR');
    }
  }
  for (final column in [17, 22]) {
    put(7, column, 'BEAR');
    put(8, column, 'BEAR');
  }
  put(9, 18, 'EYE');
  put(11, 20, 'CHEEK');

  // Low-contrast decorative dots in a broad, flat background.
  if (includeDots) {
    put(2, 2, 'DOT');
    put(21, 3, 'DOT');
    put(25, 25, 'DOT');
  }

  final image = img.Image(
    width: offsetX + size * block + 2,
    height: offsetY + size * block + 2,
    numChannels: 4,
  );
  img.fill(image, color: img.ColorRgba8(205, 207, 205, 255));
  final byCode = {for (final color in colors) color.code: color};
  for (var row = 0; row < size; row++) {
    for (var column = 0; column < size; column++) {
      final color = byCode[expected[row * size + column]]!;
      img.fillRect(
        image,
        x1: offsetX + column * block,
        y1: offsetY + row * block,
        x2: offsetX + (column + 1) * block - 1,
        y2: offsetY + (row + 1) * block - 1,
        color: img.ColorRgba8(color.red, color.green, color.blue, 255),
        alphaBlend: false,
      );
    }
  }
  return _PixelArtFixture(image, colors, expected);
}

img.Image _photoLikeSample(int variant) {
  final image = img.Image(width: 160, height: 120, numChannels: 4);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final light =
          (math.sin((x + variant * 9) / 24) * 13 +
                  math.cos((y + variant * 7) / 19) * 11 +
                  35 *
                      math.exp(
                        -((x - 76) * (x - 76) + (y - 58) * (y - 58)) / 1800,
                      ))
              .round();
      final texture = ((x * 17 + y * 31 + variant * 13) % 9) - 4;
      final red = (72 + x * .48 + light + texture).round().clamp(0, 255);
      final green = (89 + y * .52 + light + texture).round().clamp(0, 255);
      final blue = (112 + (x + y) * .27 + light ~/ 2 + texture).round().clamp(
        0,
        255,
      );
      image.setPixelRgba(x, y, red, green, blue, 255);
    }
  }
  return image;
}
