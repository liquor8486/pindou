// Frozen v0.2.6 generator retained only for reproducible synthetic comparisons.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/pattern_sheet.dart';

/// Image-to-grid conversion with a conservative pixel-art cleanup path.
///
/// CIE76 thresholds are intentionally conservative: ΔE <= 4 is used only for
/// an isolated speckle whose surrounding colours agree, and ΔE <= 3 for a
/// colour used at most twice. Larger differences are kept to preserve details.
class LegacyPatternGenerator {
  const LegacyPatternGenerator._();

  static const double _isolatedNoiseDeltaE = 4;
  static const double _rareColorMergeDeltaE = 3;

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
    final labs = colors.map((c) => _toLab(c.red, c.green, c.blue)).toList();
    final pixelArt = _detectPixelArt(source, size);
    final regions = pixelArt == null
        ? _sampleRegions(source, size)
        : pixelArt.sample(source, size);

    final initial = regions
        .map(
          (region) => region == null
              ? null
              : _nearest(_toLab(region.red, region.green, region.blue), labs),
        )
        .toList(growable: false);
    final usage = List<int>.filled(colors.length, 0);
    for (final index in initial) {
      if (index != null) usage[index]++;
    }
    final retainedIndexes = List<int>.generate(colors.length, (i) => i)
      ..sort((a, b) {
        final byUse = usage[b].compareTo(usage[a]);
        return byUse != 0 ? byUse : colors[a].code.compareTo(colors[b].code);
      });
    final retained = retainedIndexes
        .take(math.min(maxColors, colors.length))
        .toList(growable: false);
    final retainedColors = retained
        .map((i) => colors[i])
        .toList(growable: false);
    final retainedLabs = retained.map((i) => labs[i]).toList(growable: false);
    final matched = <int?>[];
    for (final region in regions) {
      matched.add(
        region == null
            ? null
            : _nearest(
                _toLab(region.red, region.green, region.blue),
                retainedLabs,
              ),
      );
    }
    var cleaned = matched;
    if (pixelArt != null) {
      cleaned = _removePixelArtNoise(cleaned, size: size, labs: retainedLabs);
    }
    // This is deliberately limited to nearly indistinguishable colours and
    // at most two beads; the photo regression fixture protects the legacy
    // decisions for ordinary photographic input.
    cleaned = _mergeRareColors(
      cleaned,
      labs: retainedLabs,
      maxDeltaE: _rareColorMergeDeltaE,
    );
    return PatternSheet(
      size: size,
      cells: List.unmodifiable(
        cleaned.map((index) => index == null ? null : retainedColors[index]),
      ),
      palette: List.unmodifiable(retainedColors),
    );
  }

  static List<_Rgb?> _sampleRegions(img.Image source, int size) {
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
    return regions;
  }

  static List<int?> _removePixelArtNoise(
    List<int?> cells, {
    required int size,
    required List<_Lab> labs,
  }) {
    final background = _mode(cells);
    if (background == null) return cells;
    // Decide from an immutable snapshot so one removed speck cannot make a
    // neighbouring real detail look isolated on the next iteration.
    final source = List<int?>.from(cells);
    final cleaned = List<int?>.from(cells);
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final index = row * size + column;
        final current = source[index];
        if (current == null || current == background) continue;
        final neighbours = <int>[];
        for (final offset in const <List<int>>[
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ]) {
          final r = row + offset[0];
          final c = column + offset[1];
          if (r < 0 || r >= size || c < 0 || c >= size) continue;
          final neighbour = source[r * size + c];
          if (neighbour != null) neighbours.add(neighbour);
        }
        // A border cell has fewer than four neighbours and is not treated as
        // an isolated speck: preserving silhouettes is safer than flattening
        // an edge detail.
        if (neighbours.length != 4 || neighbours.any((n) => n == current)) {
          continue;
        }
        final nearBackground = neighbours
            .where(
              (n) => _deltaE(labs[n], labs[background]) <= _isolatedNoiseDeltaE,
            )
            .length;
        if (nearBackground == 4 &&
            _deltaE(labs[current], labs[background]) <= _isolatedNoiseDeltaE) {
          cleaned[index] = background;
          continue;
        }
        final neighbourMode = _mode(neighbours);
        if (neighbourMode == null || neighbourMode == current) continue;
        if (neighbours.every((n) => n != current) &&
            _deltaE(labs[current], labs[neighbourMode]) <=
                _isolatedNoiseDeltaE &&
            neighbours.every(
              (n) =>
                  _deltaE(labs[n], labs[neighbourMode]) <= _isolatedNoiseDeltaE,
            )) {
          cleaned[index] = neighbourMode;
        }
      }
    }
    return cleaned;
  }

  static List<int?> _mergeRareColors(
    List<int?> cells, {
    required List<_Lab> labs,
    required double maxDeltaE,
  }) {
    final result = List<int?>.from(cells);
    var changed = true;
    while (changed) {
      changed = false;
      final counts = List<int>.filled(labs.length, 0);
      for (final cell in result) {
        if (cell != null) counts[cell]++;
      }
      for (var source = 0; source < counts.length; source++) {
        if (counts[source] == 0 || counts[source] > 2) continue;
        var target = -1;
        var bestDistance = double.infinity;
        for (var candidate = 0; candidate < counts.length; candidate++) {
          if (candidate == source || counts[candidate] == 0) continue;
          final distance = _deltaE(labs[source], labs[candidate]);
          if (distance <= maxDeltaE && distance < bestDistance) {
            bestDistance = distance;
            target = candidate;
          }
        }
        if (target < 0) continue;
        for (var index = 0; index < result.length; index++) {
          if (result[index] == source) result[index] = target;
        }
        changed = true;
      }
    }
    return result;
  }

  static int? _mode(Iterable<int?> values) {
    final counts = <int, int>{};
    for (final value in values) {
      if (value != null) {
        counts.update(value, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  static _PixelArtGrid? _detectPixelArt(img.Image source, int targetSize) {
    final colorBins = <int>{};
    final sampleStep = math.max(
      1,
      math.max(source.width, source.height) ~/ 256,
    );
    for (var y = 0; y < source.height; y += sampleStep) {
      for (var x = 0; x < source.width; x += sampleStep) {
        final pixel = source.getPixel(x, y);
        if (pixel.a.toInt() == 0) continue;
        colorBins.add(
          _binKey(pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt()),
        );
        if (colorBins.length > 96) return null;
      }
    }
    if (colorBins.length < 2) return null;
    final maximumBlock = math.min(
      64,
      math.min(source.width, source.height) ~/ 3,
    );
    _GridScore? best;
    for (var blockSize = 2; blockSize <= maximumBlock; blockSize++) {
      for (var offsetY = 0; offsetY < blockSize; offsetY++) {
        for (var offsetX = 0; offsetX < blockSize; offsetX++) {
          final score = _scoreGrid(
            source,
            blockSize,
            offsetX,
            offsetY,
            targetSize,
          );
          if (score != null && (best == null || score.value > best.value)) {
            best = score;
          }
        }
      }
    }
    if (best == null ||
        best.consistency < .9 ||
        best.transitions < .03 ||
        best.distinctBins < 2) {
      return null;
    }
    return _PixelArtGrid(best.blockSize, best.offsetX, best.offsetY);
  }

  static _GridScore? _scoreGrid(
    img.Image source,
    int blockSize,
    int offsetX,
    int offsetY,
    int targetSize,
  ) {
    final columns = (source.width - offsetX) ~/ blockSize;
    final rows = (source.height - offsetY) ~/ blockSize;
    // A handful of giant tiles can make an ordinary illustration appear
    // artificially coherent. Require enough repeated cells to estimate a
    // real source grid rather than fitting only the large background/shapes.
    if (columns < 12 || rows < 12) return null;
    final stepX = math.max(1, columns ~/ 8);
    final stepY = math.max(1, rows ~/ 8);
    var matching = 0;
    var samples = 0;
    final sampledModes = <List<int?>>[];
    final bins = <int>{};
    for (var row = 0; row < rows; row += stepY) {
      final rowModes = <int?>[];
      for (var column = 0; column < columns; column += stepX) {
        final mode = _blockMode(
          source,
          offsetX + column * blockSize,
          offsetY + row * blockSize,
          blockSize,
        );
        rowModes.add(mode);
        if (mode == null) continue;
        bins.add(mode);
        for (final sample in _blockSamples(
          source,
          offsetX + column * blockSize,
          offsetY + row * blockSize,
          blockSize,
        )) {
          samples++;
          if (_binKey(sample.red, sample.green, sample.blue) == mode) {
            matching++;
          }
        }
      }
      sampledModes.add(rowModes);
    }
    var transitions = 0;
    var comparisons = 0;
    for (var row = 0; row < sampledModes.length; row++) {
      for (var column = 0; column < sampledModes[row].length; column++) {
        final mode = sampledModes[row][column];
        if (mode == null) continue;
        if (column + 1 < sampledModes[row].length) {
          final right = sampledModes[row][column + 1];
          if (right != null) {
            comparisons++;
            if (right != mode) transitions++;
          }
        }
        if (row + 1 < sampledModes.length &&
            column < sampledModes[row + 1].length) {
          final below = sampledModes[row + 1][column];
          if (below != null) {
            comparisons++;
            if (below != mode) transitions++;
          }
        }
      }
    }
    if (samples == 0 || comparisons == 0) return null;
    final consistency = matching / samples;
    final transitionRate = transitions / comparisons;
    final estimatedLogicalSize = math.sqrt(rows * columns);
    final targetScalePenalty =
        .02 * math.log(estimatedLogicalSize / targetSize).abs();
    return _GridScore(
      blockSize,
      offsetX,
      offsetY,
      consistency,
      transitionRate,
      bins.length,
      consistency * .72 +
          transitionRate * .24 +
          math.min(.04, bins.length / 1000) -
          targetScalePenalty,
    );
  }

  static int? _blockMode(img.Image source, int x0, int y0, int blockSize) {
    final counts = <int, int>{};
    for (final pixel in _blockSamples(source, x0, y0, blockSize)) {
      final key = _binKey(pixel.red, pixel.green, pixel.blue);
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  static List<_Rgb> _blockSamples(
    img.Image source,
    int x0,
    int y0,
    int blockSize,
  ) {
    final samples = <_Rgb>[];
    final step = math.max(1, blockSize ~/ 3);
    for (var y = y0; y < y0 + blockSize && y < source.height; y += step) {
      for (var x = x0; x < x0 + blockSize && x < source.width; x += step) {
        final pixel = source.getPixel(x, y);
        if (pixel.a.toInt() == 0) continue;
        final alpha = pixel.a.toInt() / 255;
        samples.add(
          _Rgb(
            (pixel.r.toInt() * alpha + 255 * (1 - alpha)).round(),
            (pixel.g.toInt() * alpha + 255 * (1 - alpha)).round(),
            (pixel.b.toInt() * alpha + 255 * (1 - alpha)).round(),
          ),
        );
      }
    }
    return samples;
  }

  static _Rgb? _dominantPixel(
    img.Image source,
    int x0,
    int y0,
    int x1,
    int y1,
  ) {
    x0 = x0.clamp(0, source.width - 1).toInt();
    y0 = y0.clamp(0, source.height - 1).toInt();
    x1 = x1.clamp(x0 + 1, source.width).toInt();
    y1 = y1.clamp(y0 + 1, source.height).toInt();
    final stride = math.max(1, math.max(x1 - x0, y1 - y0) ~/ 32);
    final bins = <int, Map<int, int>>{};
    for (var y = y0; y < y1; y += stride) {
      for (var x = x0; x < x1; x += stride) {
        final pixel = source.getPixel(x, y);
        final alpha = pixel.a.toInt();
        if (alpha == 0) continue;
        final factor = alpha / 255;
        final red = (pixel.r.toInt() * factor + 255 * (1 - factor)).round();
        final green = (pixel.g.toInt() * factor + 255 * (1 - factor)).round();
        final blue = (pixel.b.toInt() * factor + 255 * (1 - factor)).round();
        final key = (red << 16) | (green << 8) | blue;
        bins
            .putIfAbsent(_binKey(red, green, blue), () => <int, int>{})
            .update(key, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    if (bins.isEmpty) return null;
    final winningBin = bins.values.reduce((a, b) {
      final left = a.values.fold<int>(0, (sum, value) => sum + value);
      final right = b.values.fold<int>(0, (sum, value) => sum + value);
      return left >= right ? a : b;
    });
    final winningPixel = winningBin.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
    return _Rgb(
      (winningPixel >> 16) & 255,
      (winningPixel >> 8) & 255,
      winningPixel & 255,
    );
  }

  static int _binKey(int red, int green, int blue) =>
      ((red >> 4) << 8) | ((green >> 4) << 4) | (blue >> 4);

  static int _nearest(_Lab target, List<_Lab> candidates) {
    var bestIndex = 0;
    var bestDistance = double.infinity;
    for (var index = 0; index < candidates.length; index++) {
      final distance = _deltaE(target, candidates[index]);
      if (distance < bestDistance) {
        bestDistance = distance;
        bestIndex = index;
      }
    }
    return bestIndex;
  }

  static double _deltaE(_Lab first, _Lab second) {
    final dl = first.l - second.l;
    final da = first.a - second.a;
    final db = first.b - second.b;
    return math.sqrt(dl * dl + da * da + db * db);
  }

  static _Lab _toLab(int red, int green, int blue) {
    double linear(int value) {
      final channel = value / 255;
      return channel <= 0.04045
          ? channel / 12.92
          : math.pow((channel + .055) / 1.055, 2.4).toDouble();
    }

    final r = linear(red);
    final g = linear(green);
    final b = linear(blue);
    final x = (r * .4124564 + g * .3575761 + b * .1804375) / .95047;
    final y = r * .2126729 + g * .7151522 + b * .0721750;
    final z = (r * .0193339 + g * .1191920 + b * .9503041) / 1.08883;
    double pivot(double value) => value > .008856451679
        ? math.pow(value, 1 / 3).toDouble()
        : 7.787037037 * value + 16 / 116;
    final fx = pivot(x);
    final fy = pivot(y);
    final fz = pivot(z);
    return _Lab(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz));
  }
}

class _PixelArtGrid {
  const _PixelArtGrid(this.blockSize, this.offsetX, this.offsetY);
  final int blockSize;
  final int offsetX;
  final int offsetY;

  List<_Rgb?> sample(img.Image source, int size) {
    final columns = (source.width - offsetX) ~/ blockSize;
    final rows = (source.height - offsetY) ~/ blockSize;
    final logical = <_Rgb?>[];
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        logical.add(
          LegacyPatternGenerator._dominantPixel(
            source,
            offsetX + column * blockSize,
            offsetY + row * blockSize,
            offsetX + (column + 1) * blockSize,
            offsetY + (row + 1) * blockSize,
          ),
        );
      }
    }
    final result = <_Rgb?>[];
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        if (rows >= size && columns >= size) {
          final row0 = row * rows ~/ size;
          final row1 = math.max(row0 + 1, (row + 1) * rows ~/ size);
          final column0 = column * columns ~/ size;
          final column1 = math.max(column0 + 1, (column + 1) * columns ~/ size);
          final values = <_Rgb>[];
          for (var r = row0; r < row1; r++) {
            for (var c = column0; c < column1; c++) {
              final value = logical[r * columns + c];
              if (value != null) values.add(value);
            }
          }
          result.add(_modeRgb(values));
        } else {
          final r = math.min(rows - 1, ((row + .5) * rows / size).floor());
          final c = math.min(
            columns - 1,
            ((column + .5) * columns / size).floor(),
          );
          result.add(logical[r * columns + c]);
        }
      }
    }
    return result;
  }

  static _Rgb? _modeRgb(List<_Rgb> values) {
    if (values.isEmpty) return null;
    final counts = <int, int>{};
    final byKey = <int, _Rgb>{};
    for (final value in values) {
      final key = (value.red << 16) | (value.green << 8) | value.blue;
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
      byKey[key] = value;
    }
    final key = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    return byKey[key];
  }
}

class _GridScore {
  const _GridScore(
    this.blockSize,
    this.offsetX,
    this.offsetY,
    this.consistency,
    this.transitions,
    this.distinctBins,
    this.value,
  );
  final int blockSize;
  final int offsetX;
  final int offsetY;
  final double consistency;
  final double transitions;
  final int distinctBins;
  final double value;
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
