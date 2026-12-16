import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pindou/src/domain/bead_color.dart';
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

  test('photo-like gradients keep the legacy cell decisions', () {
    final palette = <BeadColor>[
      _bead('DARK', 38, 48, 62),
      _bead('BLUE', 56, 112, 156),
      _bead('GREEN', 110, 150, 88),
      _bead('SKIN', 224, 174, 132),
      _bead('LIGHT', 238, 224, 198),
      _bead('WHITE', 250, 249, 246),
    ];
    final samples = <img.Image>[_photoLikeSample(0), _photoLikeSample(1)];
    final expectedCellDigests = <String>[
      'decc021b2e166fe1220e5ea9394a97864ca05ceacf130fcbac1cbe953030b703',
      '912110ff024d2186db3b53eed2b69313bec75cf08c942b4b6c6e8659bec655f5',
    ];

    for (var sampleIndex = 0; sampleIndex < samples.length; sampleIndex++) {
      final sheet = PatternGenerator.generate(
        imageBytes: Uint8List.fromList(img.encodePng(samples[sampleIndex])),
        size: 17,
        colors: palette,
        maxColors: palette.length,
      );
      final cellSignature = sheet.cells
          .map((color) => color?.code ?? '-')
          .join(',');
      expect(
        sha256.convert(utf8.encode(cellSignature)).toString(),
        expectedCellDigests[sampleIndex],
      );
    }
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
