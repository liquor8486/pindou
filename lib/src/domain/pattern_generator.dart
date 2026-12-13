import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../domain/bead_color.dart';
import '../domain/pattern_sheet.dart';

class PatternGenerator {
  const PatternGenerator._();

  static PatternSheet generate({
    required Uint8List imageBytes,
    required int size,
    required List<BeadColor> colors,
    required int maxColors,
  }) {
    if (size <= 0 || colors.isEmpty || maxColors <= 0) {
      throw ArgumentError('尺寸、色卡和颜色上限必须大于零');
    }
    final source = img.decodeImage(imageBytes);
    if (source == null) throw const FormatException('无法识别这张图片');
    final labs = colors.map((color) => _toLab(color.red, color.green, color.blue)).toList();
    final regions = <_Rgb?>[];

    for (var row = 0; row < size; row++) {
      final y0 = row * source.height ~/ size;
      final y1 = math.max(y0 + 1, (row + 1) * source.height ~/ size);
      for (var column = 0; column < size; column++) {
        final x0 = column * source.width ~/ size;
        final x1 = math.max(x0 + 1, (column + 1) * source.width ~/ size);
        regions.add(_dominantPixel(source, x0, y0, x1, y1));
      }
    }

    // Select the most-used initial MARD matches, then rematch every cell to
    // that reduced palette in CIE Lab (CIE76 ΔE), never RGB distance.
    final usage = List<int>.filled(colors.length, 0);
    for (final region in regions) {
      if (region == null) continue;
      usage[_nearest(_toLab(region.red, region.green, region.blue), labs)]++;
    }
    final retainedIndexes = List<int>.generate(colors.length, (index) => index)
      ..sort((a, b) {
        final byUse = usage[b].compareTo(usage[a]);
        return byUse != 0 ? byUse : colors[a].code.compareTo(colors[b].code);
      });
    final retained = retainedIndexes.take(math.min(maxColors, colors.length)).toList();
    final retainedLabs = retained.map((index) => labs[index]).toList();
    final cells = <BeadColor?>[];
    for (final region in regions) {
      if (region == null) {
        cells.add(null);
      } else {
        cells.add(colors[retained[_nearest(
          _toLab(region.red, region.green, region.blue),
          retainedLabs,
        )]]);
      }
    }
    return PatternSheet(
      size: size,
      cells: List.unmodifiable(cells),
      palette: List.unmodifiable(retained.map((index) => colors[index])),
    );
  }

  static _Rgb? _dominantPixel(img.Image source, int x0, int y0, int x1, int y1) {
    final width = x1 - x0;
    final height = y1 - y0;
    final stride = math.max(1, math.max(width, height) ~/ 32);
    // Quantized bins locate the modal hue, while the output is an actual
    // most-frequent sampled RGB pixel rather than an averaged color.
    final bins = <int, Map<int, int>>{};
    for (var y = y0; y < y1; y += stride) {
      for (var x = x0; x < x1; x += stride) {
        final pixel = source.getPixel(x, y);
        final alpha = pixel.a.toInt();
        if (alpha == 0) continue;
        final a = alpha / 255;
        final red = (pixel.r.toInt() * a + 255 * (1 - a)).round();
        final green = (pixel.g.toInt() * a + 255 * (1 - a)).round();
        final blue = (pixel.b.toInt() * a + 255 * (1 - a)).round();
        final key = (red << 16) | (green << 8) | blue;
        final bin = ((red >> 4) << 8) | ((green >> 4) << 4) | (blue >> 4);
        bins.putIfAbsent(bin, () => <int, int>{}).update(
          key,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }
    if (bins.isEmpty) return null;
    Map<int, int>? winningBin;
    var winningCount = -1;
    for (final candidate in bins.values) {
      final count = candidate.values.fold<int>(0, (sum, value) => sum + value);
      if (count > winningCount) {
        winningCount = count;
        winningBin = candidate;
      }
    }
    var winningPixel = 0;
    var pixelCount = -1;
    for (final entry in winningBin!.entries) {
      if (entry.value > pixelCount) {
        pixelCount = entry.value;
        winningPixel = entry.key;
      }
    }
    return _Rgb((winningPixel >> 16) & 255, (winningPixel >> 8) & 255, winningPixel & 255);
  }

  static int _nearest(_Lab target, List<_Lab> candidates) {
    var bestIndex = 0;
    var bestDistance = double.infinity;
    for (var index = 0; index < candidates.length; index++) {
      final candidate = candidates[index];
      final dl = target.l - candidate.l;
      final da = target.a - candidate.a;
      final db = target.b - candidate.b;
      final distance = dl * dl + da * da + db * db;
      if (distance < bestDistance) {
        bestDistance = distance;
        bestIndex = index;
      }
    }
    return bestIndex;
  }

  static _Lab _toLab(int red, int green, int blue) {
    double linear(int value) {
      final channel = value / 255;
      return channel <= 0.04045
          ? channel / 12.92
          : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
    }

    final r = linear(red);
    final g = linear(green);
    final b = linear(blue);
    final x = (r * 0.4124564 + g * 0.3575761 + b * 0.1804375) / 0.95047;
    final y = r * 0.2126729 + g * 0.7151522 + b * 0.0721750;
    final z = (r * 0.0193339 + g * 0.1191920 + b * 0.9503041) / 1.08883;
    double pivot(double value) => value > 0.008856451679
        ? math.pow(value, 1 / 3).toDouble()
        : 7.787037037 * value + 16 / 116;
    final fx = pivot(x);
    final fy = pivot(y);
    final fz = pivot(z);
    return _Lab(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz));
  }
}

class _Rgb {
  const _Rgb(this.red, this.green, this.blue);
  final int red;
  final int green;
  final int blue;
}

class _Lab {
  const _Lab(this.l, this.a, this.b);
  final double l;
  final double a;
  final double b;
}
