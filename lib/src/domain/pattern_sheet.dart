import 'bead_color.dart';

class PatternSheet {
  const PatternSheet({
    int? size,
    int? width,
    int? height,
    required this.cells,
    required this.palette,
  }) : width = width ?? size ?? 0,
       height = height ?? size ?? 0;

  /// Number of columns. Older callers can continue to pass [size] for a
  /// square sheet; new sheets store independent dimensions.
  final int width;
  final int height;
  final List<BeadColor?> cells;
  final List<BeadColor> palette;

  /// Compatibility alias for code which only needs the grid's long edge.
  /// Cell indexing and persistence must use [width] and [height].
  int get size => width > height ? width : height;

  int get beadCount => cells.whereType<BeadColor>().length;

  Map<String, int> get inventory {
    final counts = <String, int>{};
    for (final color in cells.whereType<BeadColor>()) {
      counts.update(color.code, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  BeadColor? colorAt(int row, int column) => cells[row * width + column];
}
