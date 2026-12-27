import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'pattern_sheet.dart';

class PatternExporter {
  const PatternExporter._();

  static Uint8List render(
    PatternSheet sheet, {
    int cellPixels = 34,
    bool showColorCodes = true,
    String? highlightedColorCode,
  }) {
    final output = img.Image(
      width: sheet.width * cellPixels,
      height: sheet.height * cellPixels,
      numChannels: 4,
    );
    final textColor = img.ColorRgb8(35, 38, 34);
    final gridColor = img.ColorRgb8(205, 209, 197);
    for (var row = 0; row < sheet.height; row++) {
      for (var column = 0; column < sheet.width; column++) {
        final color = sheet.colorAt(row, column);
        final x = column * cellPixels;
        final y = row * cellPixels;
        if (color != null) {
          final isHighlighted =
              highlightedColorCode == null ||
              color.code == highlightedColorCode;
          final neutral = highlightedColorCode == null ? 0 : 238;
          final fill = isHighlighted
              ? img.ColorRgb8(color.red, color.green, color.blue)
              : img.ColorRgb8(
                  ((color.red + neutral * 2) / 3).round(),
                  ((color.green + neutral * 2) / 3).round(),
                  ((color.blue + neutral * 2) / 3).round(),
                );
          img.fillRect(
            output,
            x1: x,
            y1: y,
            x2: x + cellPixels - 1,
            y2: y + cellPixels - 1,
            color: fill,
          );
          if (showColorCodes && cellPixels >= 18) {
            img.drawString(
              output,
              color.code,
              font: img.arial14,
              x: x + math.max(1, (cellPixels - color.code.length * 8) ~/ 2),
              y: y + (cellPixels - 14) ~/ 2,
              color: textColor,
            );
          }
        }
        // Empty cells remain fully transparent in the exported PNG.
        if (color != null) {
          img.drawRect(
            output,
            x1: x,
            y1: y,
            x2: x + cellPixels - 1,
            y2: y + cellPixels - 1,
            color: gridColor,
            thickness: 1,
          );
        }
      }
    }
    return Uint8List.fromList(img.encodePng(output));
  }
}
