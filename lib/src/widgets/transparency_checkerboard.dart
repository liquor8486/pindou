import 'package:material_ui/material_ui.dart';

/// Neutral backing used only by UI previews; exported PNG pixels stay alpha 0.
class TransparencyCheckerboard extends StatelessWidget {
  const TransparencyCheckerboard({
    required this.child,
    this.cellSize = 8,
    super.key,
  });

  static const Color lightCell = Color(0xFFC9CCD1);
  static const Color darkCell = Color(0xFFB8BCC2);

  final Widget child;
  final double cellSize;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TransparencyCheckerboardPainter(cellSize),
    child: child,
  );
}

class _TransparencyCheckerboardPainter extends CustomPainter {
  const _TransparencyCheckerboardPainter(this.cellSize);

  final double cellSize;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(TransparencyCheckerboard.lightCell, BlendMode.src);
    final paint = Paint()..color = TransparencyCheckerboard.darkCell;
    final rows = (size.height / cellSize).ceil();
    final columns = (size.width / cellSize).ceil();
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        if ((row + column).isEven) continue;
        canvas.drawRect(
          Rect.fromLTWH(column * cellSize, row * cellSize, cellSize, cellSize),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TransparencyCheckerboardPainter oldDelegate) =>
      cellSize != oldDelegate.cellSize;
}
