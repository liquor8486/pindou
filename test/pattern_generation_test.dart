import 'dart:typed_data';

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
    expect(sheet.inventory.values.fold<int>(0, (sum, count) => sum + count), sheet.beadCount);
    expect(sheet.colorAt(0, 0), isNull);
    expect(sheet.colorAt(0, 1), isNotNull);
  });

  test('cell uses a dominant sampled pixel instead of an average color', () {
    const red = BeadColor(code: 'R', series: 'F', hex: '#FF0000', red: 255, green: 0, blue: 0);
    const blue = BeadColor(code: 'B', series: 'C', hex: '#0000FF', red: 0, green: 0, blue: 255);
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
