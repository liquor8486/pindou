import 'dart:math' as math;

import 'package:image/image.dart' as img;

import 'bead_color.dart';

/// Image families receive different bounded working rasters and segmentation
/// rules. Classification is content based and is also exported in diagnostics.
enum SubjectImageType { flatIllustration, lineArt, pixelArt, photograph }

class SubjectImageAnalysis {
  const SubjectImageAnalysis({
    required this.type,
    required this.uniqueColorBins,
    required this.grayscaleFraction,
    required this.edgeDensity,
    required this.pixelGridScore,
    required this.pixelBlockSize,
  });

  final SubjectImageType type;
  final int uniqueColorBins;
  final double grayscaleFraction;
  final double edgeDensity;
  final double pixelGridScore;
  final int? pixelBlockSize;

  Map<String, Object?> toJson() => <String, Object?>{
    'type': type.name,
    'uniqueColorBins': uniqueColorBins,
    'grayscaleFraction': grayscaleFraction,
    'edgeDensity': edgeDensity,
    'pixelGridScore': pixelGridScore,
    'pixelBlockSize': pixelBlockSize,
  };
}

class RegionQuantizationResult {
  const RegionQuantizationResult({
    required this.cells,
    required this.segmentationRegions,
  });

  final List<BeadColor?> cells;
  final int segmentationRegions;
}

/// Deterministic global color-region segmentation followed by area-coverage
/// assignment to output cells. Unlike independent per-cell nearest-color
/// matching, the source is first quantized into a shared region map; a cell is
/// then assigned from the regions covering it.
class RegionPatternQuantizer {
  const RegionPatternQuantizer._();

  static SubjectImageAnalysis analyze(img.Image source) {
    const probeEdge = 144;
    final longest = math.max(source.width, source.height);
    final probe = longest > probeEdge
        ? img.copyResize(
            source,
            width: math.max(1, (source.width * probeEdge / longest).round()),
            height: math.max(1, (source.height * probeEdge / longest).round()),
            interpolation: img.Interpolation.nearest,
          )
        : source;
    final bins = <int>{};
    var visible = 0;
    var grayscale = 0;
    var edgeCount = 0;
    var edgePairs = 0;
    final reusable = probe.getPixel(0, 0);
    for (var y = 0; y < probe.height; y++) {
      for (var x = 0; x < probe.width; x++) {
        final pixel = probe.getPixel(x, y, reusable);
        if (pixel.a.toInt() <= 8) continue;
        final r = pixel.r.toInt();
        final g = pixel.g.toInt();
        final b = pixel.b.toInt();
        visible++;
        bins.add(((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4));
        if (_chroma(r, g, b) <= 18) grayscale++;
        if (x + 1 < probe.width) {
          final next = probe.getPixel(x + 1, y, reusable);
          if (next.a.toInt() > 8) {
            edgePairs++;
            if (_deltaRgb(
                  r,
                  g,
                  b,
                  next.r.toInt(),
                  next.g.toInt(),
                  next.b.toInt(),
                ) >=
                28) {
              edgeCount++;
            }
          }
        }
        if (y + 1 < probe.height) {
          final next = probe.getPixel(x, y + 1, reusable);
          if (next.a.toInt() > 8) {
            edgePairs++;
            if (_deltaRgb(
                  r,
                  g,
                  b,
                  next.r.toInt(),
                  next.g.toInt(),
                  next.b.toInt(),
                ) >=
                28) {
              edgeCount++;
            }
          }
        }
      }
    }
    final grayscaleFraction = visible == 0 ? 0.0 : grayscale / visible;
    final edgeDensity = edgePairs == 0 ? 0.0 : edgeCount / edgePairs;
    final grid = _pixelGridScore(probe);
    final SubjectImageType type;
    if (grid.$1 >= .955 && bins.length <= 96) {
      type = SubjectImageType.pixelArt;
    } else if (grayscaleFraction >= .78 &&
        bins.length <= 52 &&
        edgeDensity >= .12) {
      type = SubjectImageType.lineArt;
    } else if (bins.length <= 72 && edgeDensity <= .48) {
      type = SubjectImageType.flatIllustration;
    } else {
      type = SubjectImageType.photograph;
    }
    return SubjectImageAnalysis(
      type: type,
      uniqueColorBins: bins.length,
      grayscaleFraction: grayscaleFraction,
      edgeDensity: edgeDensity,
      pixelGridScore: grid.$1,
      pixelBlockSize: grid.$2,
    );
  }

  static RegionQuantizationResult generate({
    required img.Image source,
    required int width,
    required int height,
    required List<BeadColor> palette,
    required int maxColors,
    required SubjectImageAnalysis analysis,
    bool alignContours = false,
  }) {
    if (palette.isEmpty || width <= 0 || height <= 0) {
      throw ArgumentError('图纸尺寸和色卡必须有效');
    }
    const samplesPerCell = 4;
    final work = img.copyResize(
      source,
      width: width * samplesPerCell,
      height: height * samplesPerCell,
      interpolation:
          (alignContours || analysis.type == SubjectImageType.pixelArt)
          ? img.Interpolation.nearest
          : img.Interpolation.linear,
    );
    final colors = <int, _Mass>{};
    final reusable = work.getPixel(0, 0);
    for (var y = 0; y < work.height; y++) {
      for (var x = 0; x < work.width; x++) {
        final pixel = work.getPixel(x, y, reusable);
        if (pixel.a.toInt() <= 1) continue;
        final r = pixel.r.toInt();
        final g = pixel.g.toInt();
        final b = pixel.b.toInt();
        final key = ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3);
        colors.putIfAbsent(key, () => _Mass()).add(r, g, b);
      }
    }
    if (colors.isEmpty) {
      return RegionQuantizationResult(
        cells: List<BeadColor?>.filled(width * height, null),
        segmentationRegions: 0,
      );
    }
    final points = colors.entries
        .map((entry) => _Point.fromMass(entry.key, entry.value))
        .toList(growable: false);
    final regionBudget = math.min(maxColors, points.length);
    final centers = alignContours
        ? _subjectCenters(points, regionBudget)
        : _medianCut(points, regionBudget);
    final pixelRegions = List<int>.filled(work.width * work.height, -1);
    final regionWeights = List<int>.filled(centers.length, 0);
    final regionSums = List<_Lab>.generate(
      centers.length,
      (_) => const _Lab(0, 0, 0),
      growable: false,
    );
    final colorToRegion = <int, int>{};
    for (final entry in colors.entries) {
      final point = _Point.fromMass(entry.key, entry.value);
      var best = 0;
      var bestDistance = double.infinity;
      for (var index = 0; index < centers.length; index++) {
        final distance = _distanceSquared(point.lab, centers[index]);
        if (distance < bestDistance) {
          best = index;
          bestDistance = distance;
        }
      }
      colorToRegion[entry.key] = best;
      regionWeights[best] += point.weight;
      regionSums[best] = regionSums[best] + point.lab * point.weight;
    }
    final regionLabs = List<_Lab>.generate(centers.length, (index) {
      final weight = regionWeights[index];
      return weight == 0 ? centers[index] : regionSums[index] / weight;
    }, growable: false);
    for (var y = 0; y < work.height; y++) {
      for (var x = 0; x < work.width; x++) {
        final pixel = work.getPixel(x, y, reusable);
        if (pixel.a.toInt() <= 1) continue;
        final key =
            ((pixel.r.toInt() >> 3) << 10) |
            ((pixel.g.toInt() >> 3) << 5) |
            (pixel.b.toInt() >> 3);
        pixelRegions[y * work.width + x] = colorToRegion[key]!;
      }
    }

    // Merge only neighboring region prototypes, and only when their shared
    // boundary is perceptually small. This is a deterministic region-adjacency
    // merge, not a global color-count or per-cell cleanup pass.
    final adjacency = <int, int>{};
    for (var y = 0; y < work.height; y++) {
      for (var x = 0; x < work.width; x++) {
        final first = pixelRegions[y * work.width + x];
        if (first < 0) continue;
        if (x + 1 < work.width) {
          _recordPair(adjacency, first, pixelRegions[y * work.width + x + 1]);
        }
        if (y + 1 < work.height) {
          _recordPair(adjacency, first, pixelRegions[(y + 1) * work.width + x]);
        }
      }
    }
    final parent = List<int>.generate(centers.length, (index) => index);
    final mergedWeights = List<int>.from(regionWeights);
    final mergedLabs = List<_Lab>.from(regionLabs);
    final links = adjacency.keys.toList()
      ..sort((a, b) {
        final byDistance =
            _distanceSquared(
              regionLabs[a >> 16],
              regionLabs[a & 0xffff],
            ).compareTo(
              _distanceSquared(regionLabs[b >> 16], regionLabs[b & 0xffff]),
            );
        return byDistance != 0 ? byDistance : a.compareTo(b);
      });
    final mergeLimit = switch (analysis.type) {
      SubjectImageType.flatIllustration => 6.5,
      SubjectImageType.lineArt => 2.0,
      SubjectImageType.pixelArt => 0.0,
      SubjectImageType.photograph => 2.8,
    };
    for (final link in links) {
      var first = _find(parent, link >> 16);
      var second = _find(parent, link & 0xffff);
      if (first == second) continue;
      final distance = math.sqrt(
        _distanceSquared(mergedLabs[first], mergedLabs[second]),
      );
      if (distance > mergeLimit) continue;
      if (mergedWeights[first] < mergedWeights[second]) {
        final swap = first;
        first = second;
        second = swap;
      }
      final total = mergedWeights[first] + mergedWeights[second];
      mergedLabs[first] =
          (mergedLabs[first] * mergedWeights[first] +
              mergedLabs[second] * mergedWeights[second]) /
          total;
      mergedWeights[first] = total;
      parent[second] = first;
    }

    final regionColors = List<BeadColor>.generate(centers.length, (index) {
      final root = _find(parent, index);
      return _nearestBead(mergedLabs[root], palette);
    }, growable: false);
    final cellCounts = List<Map<int, int>>.generate(
      width * height,
      (_) => <int, int>{},
      growable: false,
    );
    final phase = alignContours
        ? _choosePhase(
            pixelRegions,
            regionLabs,
            work.width,
            work.height,
            samplesPerCell,
          )
        : (0, 0);
    final totalCounts = List<int>.filled(width * height, 0);
    final opaqueCounts = List<int>.filled(width * height, 0);
    for (var y = 0; y < work.height; y++) {
      for (var x = 0; x < work.width; x++) {
        // Edge cells absorb the partial strip; never crop off a feature.
        final row = ((y + phase.$2) ~/ samplesPerCell).clamp(0, height - 1);
        final column = ((x + phase.$1) ~/ samplesPerCell).clamp(0, width - 1);
        final cell = row * width + column;
        totalCounts[cell]++;
        final region = pixelRegions[y * work.width + x];
        if (region < 0) continue;
        final root = _find(parent, region);
        cellCounts[cell].update(root, (count) => count + 1, ifAbsent: () => 1);
        opaqueCounts[cell]++;
      }
    }
    final output = List<BeadColor?>.filled(width * height, null);
    for (var cell = 0; cell < output.length; cell++) {
      if (opaqueCounts[cell] * 2 < totalCounts[cell] ||
          opaqueCounts[cell] == 0) {
        continue;
      }
      final counts = cellCounts[cell];
      if (counts.isEmpty) continue;
      final selected = counts.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      output[cell] = regionColors[selected];
    }

    // A continuous high-contrast source region that crosses a cell boundary
    // may occupy less than half a cell. Preserve that line/detail only when a
    // neighboring cell independently supports the same segmented region.
    if (alignContours || analysis.type != SubjectImageType.photograph) {
      _preserveSupportedContours(
        output,
        cellCounts,
        opaqueCounts,
        regionColors,
        parent,
        width,
        height,
        analysis.type == SubjectImageType.lineArt ? .075 : .11,
      );
    }
    final roots = <int>{
      for (var i = 0; i < centers.length; i++) _find(parent, i),
    };
    return RegionQuantizationResult(
      cells: List<BeadColor?>.unmodifiable(output),
      segmentationRegions: roots.length,
    );
  }

  // Seed with the most frequent source bin, then prioritize colors which
  // represent real area and are poorly explained by the current palette.
  // This avoids spending median-cut boxes on subtle shades of the same fill.
  static List<_Lab> _subjectCenters(List<_Point> points, int budget) {
    final centers = [points.reduce((a, b) => a.weight >= b.weight ? a : b).lab];
    final distances = List.filled(points.length, double.infinity);
    while (centers.length < budget) {
      var best = -1.0, selected = 0;
      for (var i = 0; i < points.length; i++) {
        distances[i] = math.min(
          distances[i],
          _distanceSquared(points[i].lab, centers.last),
        );
        final score = distances[i] * math.sqrt(points[i].weight);
        if (score > best) {
          best = score;
          selected = i;
        }
      }
      if (best <= 0) break;
      centers.add(points[selected].lab);
    }
    return centers;
  }

  // Score nine phases on the same segmented samples. A thin dark stroke or
  // compact feature with lighter neighbors on opposing sides contributes most
  // when centred across its narrow axis. Silhouette boundaries also favor
  // phases that put a boundary between cells rather than through a cell.
  static (int, int) _choosePhase(
    List<int> regions,
    List<_Lab> labs,
    int width,
    int height,
    int step,
  ) {
    final xScores = List.filled(3, 0.0), yScores = List.filled(3, 0.0);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = y * width + x, region = regions[i];
        if (region < 0) continue;
        for (var axis = 0; axis < 2; axis++) {
          final p = axis == 0 ? x : y;
          final n = axis == 0 ? width : height;
          final stride = axis == 0 ? 1 : width;
          final scores = axis == 0 ? xScores : yScores;
          if (p < 2 || p >= n - 2) continue;
          final a = regions[i - 2 * stride], b = regions[i + 2 * stride];
          final l = labs[region].l;
          final contrast = math.min(
            a < 0 ? 100 - l : (labs[a].l - l).abs(),
            b < 0 ? 100 - l : (labs[b].l - l).abs(),
          );
          final boundary = regions[i + stride] < 0;
          if (contrast < 15 && !boundary) continue;
          for (var k = -1; k <= 1; k++) {
            final offset = ((p + k) % step + step) % step;
            final centerWeight = 1 - ((offset + .5) / step - .5).abs() * 2;
            if (contrast >= 15) scores[k + 1] += contrast * centerWeight;
            if (boundary && offset == step - 1) scores[k + 1] += 10;
          }
        }
      }
    }
    int best(List<double> scores) {
      var index = 1;
      for (final k in [0, 2]) {
        if (scores[k] > scores[index]) index = k;
      }
      return index - 1;
    }

    return (best(xScores), best(yScores));
  }

  static void _preserveSupportedContours(
    List<BeadColor?> output,
    List<Map<int, int>> counts,
    List<int> opaqueCounts,
    List<BeadColor> regionColors,
    List<int> parent,
    int width,
    int height,
    double minimumCoverage,
  ) {
    final dominantLab = output
        .map(
          (color) => color == null
              ? null
              : _labRgb(color.red, color.green, color.blue),
        )
        .toList(growable: false);
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        final cell = row * width + column;
        if (output[cell] == null) continue;
        var bestCode = -1;
        var bestShare = 0.0;
        for (final entry in counts[cell].entries) {
          final share = entry.value / opaqueCounts[cell];
          if (share < minimumCoverage) continue;
          final bead = regionColors[entry.key];
          final lab = _labRgb(bead.red, bead.green, bead.blue);
          if (dominantLab[cell] != null &&
              _distanceSquared(lab, dominantLab[cell]!) < 22 * 22) {
            continue;
          }
          if (bead.red + bead.green + bead.blue > 315) continue;
          var supported = false;
          for (final next in <int>[
            if (row > 0) cell - width,
            if (row + 1 < height) cell + width,
            if (column > 0) cell - 1,
            if (column + 1 < width) cell + 1,
          ]) {
            if (counts[next].containsKey(entry.key) &&
                counts[next][entry.key]! / math.max(1, opaqueCounts[next]) >=
                    minimumCoverage) {
              supported = true;
              break;
            }
          }
          if (supported && share > bestShare) {
            bestShare = share;
            bestCode = entry.key;
          }
        }
        if (bestCode >= 0) output[cell] = regionColors[bestCode];
      }
    }
  }

  static BeadColor _nearestBead(_Lab target, List<BeadColor> palette) {
    var selected = palette.first;
    var best = double.infinity;
    for (final color in palette) {
      final distance = _distanceSquared(
        target,
        _labRgb(color.red, color.green, color.blue),
      );
      if (distance < best) {
        best = distance;
        selected = color;
      }
    }
    return selected;
  }

  static List<_Lab> _medianCut(List<_Point> points, int count) {
    final boxes = <List<_Point>>[List<_Point>.from(points)];
    while (boxes.length < count) {
      var selectedBox = -1;
      var selectedScore = -1.0;
      var selectedAxis = 0;
      for (var boxIndex = 0; boxIndex < boxes.length; boxIndex++) {
        final box = boxes[boxIndex];
        if (box.length < 2) continue;
        final ranges = _ranges(box);
        final axis = ranges.$1 >= ranges.$2 && ranges.$1 >= ranges.$3
            ? 0
            : ranges.$2 >= ranges.$3
            ? 1
            : 2;
        final score =
            <double>[ranges.$1, ranges.$2, ranges.$3][axis] *
            math.sqrt(box.fold<int>(0, (sum, point) => sum + point.weight));
        if (score > selectedScore) {
          selectedScore = score;
          selectedBox = boxIndex;
          selectedAxis = axis;
        }
      }
      if (selectedBox < 0) break;
      final box = boxes.removeAt(selectedBox)
        ..sort((a, b) {
          final value = a.lab
              .axis(selectedAxis)
              .compareTo(b.lab.axis(selectedAxis));
          return value != 0 ? value : a.key.compareTo(b.key);
        });
      final total = box.fold<int>(0, (sum, point) => sum + point.weight);
      var prefix = 0;
      var split = 1;
      for (var index = 0; index < box.length - 1; index++) {
        prefix += box[index].weight;
        split = index + 1;
        if (prefix * 2 >= total) break;
      }
      boxes.add(box.sublist(0, split));
      boxes.add(box.sublist(split));
    }
    return boxes
        .map((box) {
          var sum = const _Lab(0, 0, 0);
          var weight = 0;
          for (final point in box) {
            sum = sum + point.lab * point.weight;
            weight += point.weight;
          }
          return sum / math.max(1, weight);
        })
        .toList(growable: false);
  }

  static (double, double, double) _ranges(List<_Point> points) {
    var minL = double.infinity, minA = double.infinity, minB = double.infinity;
    var maxL = -double.infinity,
        maxA = -double.infinity,
        maxB = -double.infinity;
    for (final point in points) {
      minL = math.min(minL, point.lab.l);
      maxL = math.max(maxL, point.lab.l);
      minA = math.min(minA, point.lab.a);
      maxA = math.max(maxA, point.lab.a);
      minB = math.min(minB, point.lab.b);
      maxB = math.max(maxB, point.lab.b);
    }
    return (maxL - minL, maxA - minA, maxB - minB);
  }

  static void _recordPair(Map<int, int> adjacency, int first, int second) {
    if (second < 0 || first == second) return;
    final a = math.min(first, second);
    final b = math.max(first, second);
    final key = (a << 16) | b;
    adjacency.update(key, (count) => count + 1, ifAbsent: () => 1);
  }

  static int _find(List<int> parent, int value) {
    var root = value;
    while (parent[root] != root) {
      root = parent[root];
    }
    var current = value;
    while (parent[current] != current) {
      final next = parent[current];
      parent[current] = root;
      current = next;
    }
    return root;
  }

  static (double, int?) _pixelGridScore(img.Image source) {
    if (math.min(source.width, source.height) < 20) return (0, null);
    final maxBlock = math.min(12, math.min(source.width, source.height) ~/ 10);
    var bestScore = 0.0;
    int? bestBlock;
    for (var block = 2; block <= maxBlock; block++) {
      final phaseStep = math.max(1, block ~/ 4);
      for (var offsetY = 0; offsetY < block; offsetY += phaseStep) {
        for (var offsetX = 0; offsetX < block; offsetX += phaseStep) {
          final columns = (source.width - offsetX) ~/ block;
          final rows = (source.height - offsetY) ~/ block;
          if (columns < 8 || rows < 8) continue;
          var sampled = 0;
          var matching = 0;
          var transitions = 0;
          var comparisons = 0;
          final modeRows = <List<int>>[];
          for (var row = 0; row < rows; row++) {
            final modes = <int>[];
            for (var column = 0; column < columns; column++) {
              final counts = <int, int>{};
              for (var dy = 0; dy < block; dy++) {
                for (var dx = 0; dx < block; dx++) {
                  final pixel = source.getPixel(
                    offsetX + column * block + dx,
                    offsetY + row * block + dy,
                  );
                  if (pixel.a.toInt() <= 1) continue;
                  final key =
                      ((pixel.r.toInt() >> 4) << 8) |
                      ((pixel.g.toInt() >> 4) << 4) |
                      (pixel.b.toInt() >> 4);
                  counts.update(key, (count) => count + 1, ifAbsent: () => 1);
                  sampled++;
                }
              }
              final mode = counts.entries.isEmpty
                  ? 0
                  : counts.entries
                        .reduce((a, b) => a.value >= b.value ? a : b)
                        .key;
              matching += counts[mode] ?? 0;
              modes.add(mode);
              if (column > 0) {
                comparisons++;
                if (modes[column] != modes[column - 1]) transitions++;
              }
            }
            modeRows.add(modes);
          }
          for (var row = 1; row < modeRows.length; row++) {
            for (var column = 0; column < columns; column++) {
              comparisons++;
              if (modeRows[row][column] != modeRows[row - 1][column]) {
                transitions++;
              }
            }
          }
          if (sampled == 0 || comparisons == 0) continue;
          final consistency = matching / sampled;
          final transitionRate = transitions / comparisons;
          final score = consistency * .88 + math.min(.12, transitionRate * .3);
          if (score > bestScore) {
            bestScore = score;
            bestBlock = block;
          }
        }
      }
    }
    return (bestScore, bestBlock);
  }

  static int _chroma(int r, int g, int b) =>
      math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
  static double _deltaRgb(int r1, int g1, int b1, int r2, int g2, int b2) =>
      math.sqrt(
        (r1 - r2) * (r1 - r2) + (g1 - g2) * (g1 - g2) + (b1 - b2) * (b1 - b2),
      );

  static _Lab _labRgb(int red, int green, int blue) {
    double linear(int value) {
      final channel = value / 255;
      return channel <= .04045
          ? channel / 12.92
          : math.pow((channel + .055) / 1.055, 2.4).toDouble();
    }

    final r = linear(red), g = linear(green), b = linear(blue);
    final x = (r * .4124564 + g * .3575761 + b * .1804375) / .95047;
    final y = r * .2126729 + g * .7151522 + b * .072175;
    final z = (r * .0193339 + g * .119192 + b * .9503041) / 1.08883;
    double f(double value) => value > .008856451679
        ? math.pow(value, 1 / 3).toDouble()
        : 7.787037 * value + 16 / 116;
    final fx = f(x), fy = f(y), fz = f(z);
    return _Lab(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz));
  }

  static double _distanceSquared(_Lab a, _Lab b) {
    final dl = a.l - b.l, da = a.a - b.a, db = a.b - b.b;
    return dl * dl + da * da + db * db;
  }
}

class _Mass {
  int count = 0;
  int red = 0;
  int green = 0;
  int blue = 0;
  void add(int r, int g, int b) {
    count++;
    red += r;
    green += g;
    blue += b;
  }
}

class _Point {
  const _Point(this.key, this.weight, this.lab);
  final int key;
  final int weight;
  final _Lab lab;
  factory _Point.fromMass(int key, _Mass mass) => _Point(
    key,
    mass.count,
    RegionPatternQuantizer._labRgb(
      (mass.red / mass.count).round(),
      (mass.green / mass.count).round(),
      (mass.blue / mass.count).round(),
    ),
  );
}

class _Lab {
  const _Lab(this.l, this.a, this.b);
  final double l, a, b;
  double axis(int index) => index == 0
      ? l
      : index == 1
      ? a
      : b;
  _Lab operator +(_Lab other) => _Lab(l + other.l, a + other.a, b + other.b);
  _Lab operator *(int weight) => _Lab(l * weight, a * weight, b * weight);
  _Lab operator /(int weight) => _Lab(l / weight, a / weight, b / weight);
}
