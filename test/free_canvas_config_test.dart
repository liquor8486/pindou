import 'package:flutter_test/flutter_test.dart';
import 'package:pindou/src/domain/free_canvas_config.dart';

void main() {
  test('shape masks preserve dimensions and account for real usable beads', () {
    const square = FreeCanvasConfig(width: 31, height: 19);
    const hex = FreeCanvasConfig(
      shape: CanvasShape.hexagon,
      width: 31,
      height: 19,
    );
    const circle = FreeCanvasConfig(
      shape: CanvasShape.circle,
      width: 31,
      height: 19,
    );
    expect(square.validBeads, 31 * 19);
    expect(hex.validBeads, greaterThan(0));
    expect(hex.validBeads, lessThan(square.validBeads));
    expect(circle.validBeads, greaterThan(0));
    expect(circle.validBeads, lessThan(square.validBeads));
    for (final shape in CanvasShape.values) {
      final c = FreeCanvasConfig(shape: shape, width: 31, height: 19);
      for (var y = 0; y < c.height; y++) {
        for (var x = 0; x < c.width; x++) {
          expect(
            c.contains(x, y),
            c.contains(c.width - 1 - x, c.height - 1 - y),
          );
        }
      }
      if (shape == CanvasShape.square) {
        expect(c.validBeads, c.width * c.height);
      } else {
        expect(c.validBeads, lessThan(c.width * c.height));
      }
    }
  });
  test('size limits and included colour series are explicit', () {
    expect(FreeCanvasConfig.presets, [36, 52, 78, 104, 156, 200]);
    expect(FreeCanvasConfig.maxDimension, 256);
    const maximum = FreeCanvasConfig(width: 256, height: 256);
    expect(maximum.validBeads, 256 * 256);
    const config = FreeCanvasConfig(
      width: 52,
      height: 52,
      enabledSeries: {'A', 'M'},
    );
    expect(config.enabledSeries, {'A', 'M'});
    expect(config.sameAs(config.copyWith(enabledSeries: {'M', 'A'})), isTrue);
    expect(config.sameAs(config.copyWith(shape: CanvasShape.circle)), isFalse);
  });

  test('grid sections scale with board size using whole-grid intervals', () {
    final small = freeCanvasGridStep(36, 36);
    final medium = freeCanvasGridStep(104, 78);
    final large = freeCanvasGridStep(256, 200);
    expect(small, greaterThanOrEqualTo(1));
    expect(medium, greaterThanOrEqualTo(small));
    expect(256 / large, greaterThan(104 / medium));
    for (final step in [small, medium, large]) {
      expect(step, greaterThanOrEqualTo(1));
      expect(step, lessThanOrEqualTo(256));
    }
  });
}
