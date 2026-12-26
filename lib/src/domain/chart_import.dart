import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'bead_color.dart';
import 'pattern_sheet.dart';
import 'region_pattern_quantizer.dart';

/// For upright, tightly cropped, square-cell colour charts. Never invent
/// missing labels on monochrome symbol charts.
PatternSheet recognizeChart(Uint8List bytes, BeadPalette palette) {
  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (info == null || info.width * info.height > 24000000) {
    throw const FormatException('图纸过大或格式无法读取。');
  }
  final decoded = decoder!.decodeFrame(0);
  if (decoded == null) throw const FormatException('无法读取图纸。');
  final im = img.bakeOrientation(decoded);
  List<double> transitions(bool horizontal) {
    final n = horizontal ? im.width : im.height,
        m = horizontal ? im.height : im.width;
    final score = List.filled(n, 0.0);
    final stride = math.max(1, m ~/ 120);
    for (int a = 1; a < n; a++) {
      var run = 0;
      var prev = -1;
      for (int b = stride ~/ 2; b < m; b += stride) {
        final p = im.getPixel(horizontal ? a : b, horizontal ? b : a),
            q = im.getPixel(horizontal ? a - 1 : b, horizontal ? b : a - 1);
        if (p.a == 0 && q.a == 0) {
          run = 0;
          continue;
        }
        final diff =
            (p.r - q.r).abs() +
            (p.g - q.g).abs() +
            (p.b - q.b).abs() +
            (p.a - q.a).abs();
        final signal = diff.round() ~/ 16;
        run = signal > 1 && (signal - prev).abs() < 2 ? run + 1 : 1;
        prev = signal;
        // Long, consistent transitions are grid borders; letters only make short runs.
        score[a] += math.min(120, diff) * math.min(run * run, 256);
      }
    }
    return score;
  }

  final xs = transitions(true), ys = transitions(false);
  double agreement(List<double> v, int n) {
    final step = v.length / n;
    double sum = 0, total = 0;
    for (var i = 1; i < v.length; i++) {
      total += v[i];
      final line = (i / step).round();
      if (line > 0 && line < n && (i - line * step).abs() <= 1.35) sum += v[i];
    }
    if (total == 0) return 0;
    // Penalize subdivisions that mistake the regularly centred text for grid lines.
    double edge = 0, mid = 0;
    double peak(double pos) {
      final i = pos.round().clamp(1, v.length - 2);
      return math.max(v[i - 1], math.max(v[i], v[i + 1]));
    }

    for (int k = 1; k < n; k++) {
      edge += peak(k * step) / (n - 1);
    }
    for (int k = 0; k < n; k++) {
      mid += peak((k + .5) * step) / n;
    }
    return sum / total - 2.7 / step + .50 * (edge - mid) / (edge + mid + 1);
  }

  int cols = 0, rows = 0;
  double best = .10;
  for (int x = 2; x <= 104 && x <= im.width ~/ 5; x++) {
    final step = im.width / x, y = (im.height / step).round();
    if (y < 2 || y > 104 || (step - im.height / y).abs() > step * .035) {
      continue;
    }
    final ax = agreement(xs, x), ay = agreement(ys, y);
    if (math.min(ax, ay) < .045) continue;
    final s = (ax + ay) / 2;
    if (s > best) {
      best = s;
      cols = x;
      rows = y;
    }
  }
  if (cols == 0) {
    throw const FormatException('未识别到规则方格。请裁去标题、图例和外边距，只保留正向彩色网格。');
  }
  final cells = <BeadColor?>[], cache = <int, BeadColor>{};
  for (int row = 0; row < rows; row++) {
    for (int col = 0; col < cols; col++) {
      final hist = <int, int>{};
      for (int j = 0; j < 9; j++) {
        for (int i = 0; i < 9; i++) {
          final p = im.getPixel(
            ((col + .10 + i * .10) * im.width / cols).floor(),
            ((row + .10 + j * .10) * im.height / rows).floor(),
          );
          final rgb = p.aNormalized < .5
              ? -1
              : (p.r.toInt() << 16) | (p.g.toInt() << 8) | p.b.toInt();
          hist.update(rgb, (a) => a + 1, ifAbsent: () => 1);
        }
      }
      final rgb = hist.keys.reduce((a, b) => hist[a]! >= hist[b]! ? a : b);
      cells.add(
        rgb == -1
            ? null
            : cache.putIfAbsent(rgb, () {
                final r = rgb >> 16, g = (rgb >> 8) & 255, b = rgb & 255;
                return RegionPatternQuantizer.nearestMard(
                  r,
                  g,
                  b,
                  palette.colors,
                );
              }),
      );
    }
  }
  return PatternSheet(
    width: cols,
    height: rows,
    cells: cells,
    palette: cells.whereType<BeadColor>().toSet().toList(),
  );
}
