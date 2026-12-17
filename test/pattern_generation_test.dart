import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/color_merge_strength.dart';
import 'package:pindou/src/domain/pattern_exporter.dart';
import 'package:pindou/src/domain/pattern_generator.dart';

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

  test('stronger Lab merge setting reduces shades without losing beads', () {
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
    expect(balanced.inventory.length, lessThan(light.inventory.length));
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
