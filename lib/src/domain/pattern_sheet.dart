import 'bead_color.dart';

class PatternSheet {
  const PatternSheet({
    required this.size,
    required this.cells,
    required this.palette,
  });

  final int size;
  final List<BeadColor?> cells;
  final List<BeadColor> palette;

  int get beadCount => cells.whereType<BeadColor>().length;

  Map<String, int> get inventory {
    final counts = <String, int>{};
    for (final color in cells.whereType<BeadColor>()) {
      counts.update(color.code, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  BeadColor? colorAt(int row, int column) => cells[row * size + column];
}
