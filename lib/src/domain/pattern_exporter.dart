import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'pattern_sheet.dart';

class PatternExporter {
  const PatternExporter._();

  static Uint8List render(PatternSheet sheet, {int cellPixels = 34}) {
    final output = img.Image(
      width: sheet.size * cellPixels,
      height: sheet.size * cellPixels,
      numChannels: 4,
    );
    img.fill(output, color: img.ColorRgb8(255, 255, 255));
    final textColor = img.ColorRgb8(35, 38, 34);
    final gridColor = img.ColorRgb8(205, 209, 197);
    for (var row = 0; row < sheet.size; row++) {
      for (var column = 0; column < sheet.size; column++) {
        final color = sheet.colorAt(row, column);
        final x = column * cellPixels;
        final y = row * cellPixels;
        if (color != null) {
          img.fillRect(
            output,
            x1: x,
            y1: y,
            x2: x + cellPixels - 1,
            y2: y + cellPixels - 1,
            color: img.ColorRgb8(color.red, color.green, color.blue),
          );
          if (cellPixels >= 18) {
            img.drawString(
              output,
              color.code,
              font: img.arial14,
              x: x + math.max(1, (cellPixels - color.code.length * 8) ~/ 2),
              y: y + (cellPixels - 14) ~/ 2,
              color: textColor,
            );
          }
        } else {
          img.fillRect(
            output,
            x1: x,
            y1: y,
            x2: x + cellPixels - 1,
            y2: y + cellPixels - 1,
            color: img.ColorRgb8(246, 246, 239),
          );
        }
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
    return Uint8List.fromList(img.encodePng(output));
  }
}
