import 'dart:math' as math;

enum CanvasShape { square, hexagon, circle }

/// Returns an integer grid section interval that scales with the board.
/// Smaller boards get fewer section lines; larger boards get more, while the
/// interval stays on a readable whole-grid multiple instead of a fixed 10.
int freeCanvasGridStep(int width, int height) {
  final longest = math.max(1, math.max(width, height));
  final targetSections = math.sqrt(longest).round().clamp(3, 16);
  final rawStep = (longest / targetSections).ceil();
  if (rawStep < 5) return rawStep;
  return math.max(5, ((rawStep + 2) ~/ 5) * 5);
}

class FreeCanvasConfig {
  const FreeCanvasConfig({
    this.shape = CanvasShape.square,
    this.width = 24,
    this.height = 12,
    this.enabledSeries = const {'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'M'},
  });
  final CanvasShape shape;
  final int width, height;
  final Set<String> enabledSeries;
  // Common board sizes are shown as visual cards in the setup sheet. Custom
  // dimensions remain available up to maxDimension.
  static const presets = [36, 52, 78, 104, 156, 200];
  static const maxDimension = 256;
  bool sameAs(FreeCanvasConfig other) =>
      shape == other.shape &&
      width == other.width &&
      height == other.height &&
      enabledSeries.length == other.enabledSeries.length &&
      enabledSeries.containsAll(other.enabledSeries);
  int get validBeads {
    var count = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (contains(x, y)) count++;
      }
    }
    return count;
  }

  bool contains(int x, int y) {
    if (x < 0 || x >= width || y < 0 || y >= height) return false;
    switch (shape) {
      case CanvasShape.square:
        return true;
      case CanvasShape.circle:
        final dx = (2 * x + 1 - width) / width,
            dy = (2 * y + 1 - height) / height;
        return dx * dx + dy * dy <= 1;
      case CanvasShape.hexagon:
        final dx = (2 * x + 1 - width).abs() / width,
            dy = (2 * y + 1 - height).abs() / height;
        return dx <= 1 && dy <= 1 && dx * .5 + dy <= .75;
    }
  }

  FreeCanvasConfig copyWith({
    CanvasShape? shape,
    int? width,
    int? height,
    Set<String>? enabledSeries,
  }) => FreeCanvasConfig(
    shape: shape ?? this.shape,
    width: width ?? this.width,
    height: height ?? this.height,
    enabledSeries: enabledSeries ?? this.enabledSeries,
  );
}
