import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'bead_color.dart';
import 'color_merge_strength.dart';
import 'pattern_sheet.dart';

/// Local image-to-grid conversion using full-coverage perceptual sampling,
/// detail-aware noise cleanup, and a user-selectable palette merge strength.
class PatternGenerator {
  const PatternGenerator._();

  static const double _isolatedNoiseDeltaE = 4;
  static const double _detailContrastDeltaE = 24;

  static PatternSheet generate({
    required Uint8List imageBytes,
    required int size,
    required List<BeadColor> colors,
    required int maxColors,
    ColorMergeStrength mergeStrength = ColorMergeStrength.balanced,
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
    final protectedDetails = regions
        .map((region) => region?.protectDetail ?? false)
        .toList(growable: false);
    if (pixelArt != null) {
      cleaned = _removePixelArtNoise(
        cleaned,
        size: size,
        labs: retainedLabs,
        protectedDetails: protectedDetails,
        noiseDeltaE: mergeStrength.backgroundDeltaE,
      );
    }
    cleaned = _removeBackgroundNoise(
      cleaned,
      size: size,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: protectedDetails,
    );
    cleaned = _removeIsolatedCloseColors(
      cleaned,
      size: size,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: protectedDetails,
    );
    cleaned = _mergePaletteColors(
      cleaned,
      size: size,
      colors: retainedColors,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: protectedDetails,
    );
    final used = <int>{for (final index in cleaned) ?index};
    return PatternSheet(
      size: size,
      cells: List.unmodifiable(
        cleaned.map((index) => index == null ? null : retainedColors[index]),
      ),
      palette: List.unmodifiable(used.map((index) => retainedColors[index])),
    );
  }

  static List<_Rgb?> _sampleRegions(img.Image source, int size) {
    final regions = <_Rgb?>[];
    for (var row = 0; row < size; row++) {
      final y0 = row * source.height / size;
      final y1 = (row + 1) * source.height / size;
      for (var column = 0; column < size; column++) {
        final x0 = column * source.width / size;
        final x1 = (column + 1) * source.width / size;
        regions.add(_sampleArea(source, x0, y0, x1, y1));
      }
    }
    return regions;
  }

  /// Full-pixel weighted histogram for a grid cell. Fractional overlap weights
  /// avoid letting rounded cell boundaries bias thin edges. The dominant
  /// 4-bit RGB bin is represented by per-channel medians. A secondary bin is
  /// retained only when it is high-contrast, coherent, compact, and has at
  /// least 2 source pixels / 2.5% of cell coverage; this rejects isolated
  /// compression noise while preserving small supported details.
  static _Rgb? _sampleArea(
    img.Image source,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final startX = math.max(0, x0.floor());
    final endX = math.min(source.width, x1.ceil());
    final startY = math.max(0, y0.floor());
    final endY = math.min(source.height, y1.ceil());
    if (startX >= endX || startY >= endY) return null;

    final bins = <int, _BinStats>{};
    final previousRow = List<int?>.filled(endX - startX, null);
    var totalWeight = 0.0;
    for (var y = startY; y < endY; y++) {
      final rowKeys = List<int?>.filled(endX - startX, null);
      final overlapY = math.min(y + 1.0, y1) - math.max(y.toDouble(), y0);
      if (overlapY <= 0) continue;
      for (var x = startX; x < endX; x++) {
        final overlapX = math.min(x + 1.0, x1) - math.max(x.toDouble(), x0);
        if (overlapX <= 0) continue;
        final pixel = source.getPixel(x, y);
        final alpha = pixel.a.toInt() / 255.0;
        if (alpha <= 0) continue;
        final red = (pixel.r.toInt() * alpha + 255 * (1 - alpha)).round();
        final green = (pixel.g.toInt() * alpha + 255 * (1 - alpha)).round();
        final blue = (pixel.b.toInt() * alpha + 255 * (1 - alpha)).round();
        final key = _binKey(red, green, blue);
        final weight = overlapX * overlapY * alpha;
        final stats = bins.putIfAbsent(key, () => _BinStats(key));
        final localX = x - startX;
        final linked =
            (localX > 0 && rowKeys[localX - 1] == key ? 1 : 0) +
            (previousRow[localX] == key ? 1 : 0);
        stats.add(
          red,
          green,
          blue,
          weight,
          x,
          y,
          linked,
          touchesLeft: x == startX,
          touchesRight: x == endX - 1,
          touchesTop: y == startY,
          touchesBottom: y == endY - 1,
        );
        rowKeys[localX] = key;
        totalWeight += weight;
      }
      for (var i = 0; i < rowKeys.length; i++) {
        previousRow[i] = rowKeys[i];
      }
    }
    if (bins.isEmpty || totalWeight <= 0) return null;

    final ordered = bins.values.toList()
      ..sort((a, b) => b.weight.compareTo(a.weight));
    final dominant = ordered.first;
    final dominantColor = dominant.medianColor;
    final dominantLab = _toLab(
      dominantColor.red,
      dominantColor.green,
      dominantColor.blue,
    );
    final minimumDetail = math.max(2.0, totalWeight * .025);
    final cellArea = math.max(1.0, (x1 - x0) * (y1 - y0));
    _BinStats? detail;
    var bestDetailScore = 0.0;
    for (final candidate in ordered.skip(1).take(8)) {
      if (candidate.weight < minimumDetail ||
          candidate.weight / totalWeight > .35) {
        continue;
      }
      final color = candidate.medianColor;
      final contrast = _deltaE(
        dominantLab,
        _toLab(color.red, color.green, color.blue),
      );
      if (contrast < _detailContrastDeltaE ||
          candidate.coherence < .20 ||
          candidate.compactness < .20 ||
          candidate.touchedEdges > 2) {
        continue;
      }
      final score =
          contrast *
          candidate.coherence *
          math.sqrt(candidate.weight / cellArea);
      if (score > bestDetailScore) {
        detail = candidate;
        bestDetailScore = score;
      }
    }
    final selected = detail?.medianColor ?? dominantColor;
    return _Rgb(
      selected.red,
      selected.green,
      selected.blue,
      protectDetail: detail != null,
    );
  }

  static List<int?> _removePixelArtNoise(
    List<int?> cells, {
    required int size,
    required List<_Lab> labs,
    required List<bool> protectedDetails,
    double noiseDeltaE = _isolatedNoiseDeltaE,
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
        if (current == null ||
            current == background ||
            protectedDetails[index]) {
          continue;
        }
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
            .where((n) => _deltaE(labs[n], labs[background]) <= noiseDeltaE)
            .length;
        if (nearBackground == 4 &&
            _deltaE(labs[current], labs[background]) <= noiseDeltaE) {
          cleaned[index] = background;
          continue;
        }
        final neighbourMode = _mode(neighbours);
        if (neighbourMode == null || neighbourMode == current) continue;
        if (neighbours.every((n) => n != current) &&
            _deltaE(labs[current], labs[neighbourMode]) <= noiseDeltaE &&
            neighbours.every(
              (n) => _deltaE(labs[n], labs[neighbourMode]) <= noiseDeltaE,
            )) {
          cleaned[index] = neighbourMode;
        }
      }
    }
    return cleaned;
  }

  /// Uses a stable border majority as a background estimate. It flattens
  /// border tint and tiny, enclosed, low-contrast components only; high-contrast
  /// details and larger coherent shadows remain intact.
  static List<int?> _removeBackgroundNoise(
    List<int?> cells, {
    required int size,
    required List<_Lab> labs,
    required ColorMergeStrength strength,
    required List<bool> protectedDetails,
  }) {
    final border = <int?>[];
    for (var column = 0; column < size; column++) {
      border.add(cells[column]);
      if (size > 1) border.add(cells[(size - 1) * size + column]);
    }
    for (var row = 1; row < size - 1; row++) {
      border.add(cells[row * size]);
      if (size > 1) border.add(cells[row * size + size - 1]);
    }
    final nonNullBorder = border.whereType<int>().toList();
    final background = _mode(border);
    if (background == null ||
        nonNullBorder.isEmpty ||
        nonNullBorder.where((cell) => cell == background).length /
                nonNullBorder.length <
            .40) {
      return cells;
    }

    final result = List<int?>.from(cells);
    final source = List<int?>.from(cells);
    final nearDelta = strength.backgroundDeltaE;

    // Smooth only known-background border tint, or an interior cell fully
    // surrounded by that same background. The ΔE bound avoids erasing an
    // outline that happens to occupy a border cell.
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final index = row * size + column;
        final current = source[index];
        if (current == null ||
            current == background ||
            protectedDetails[index]) {
          continue;
        }
        final neighbours = _fourNeighbourValues(source, row, column, size);
        final isBorder =
            row == 0 || column == 0 || row == size - 1 || column == size - 1;
        final enclosed =
            neighbours.length == 4 &&
            neighbours.every((value) => value == background);
        if ((isBorder || enclosed) &&
            _deltaE(labs[current], labs[background]) <= nearDelta) {
          result[index] = background;
        }
      }
    }

    // Also remove small enclosed background marks (e.g. faint watermark dots)
    // when their entire component is close to the background in Lab. At 29×29
    // this caps automatic cleanup at 3 cells; larger shadows are retained.
    final visited = List<bool>.filled(source.length, false);
    final maxComponent = math.max(2, (size * size * .003).ceil());
    for (var start = 0; start < source.length; start++) {
      final color = source[start];
      if (color == null || color == background || visited[start]) continue;
      final component = _connectedComponent(source, start, size, visited);
      if (component.length > maxComponent) continue;
      final memberSet = component.toSet();
      var enclosed = true;
      for (final index in component) {
        final row = index ~/ size;
        final column = index % size;
        for (final neighbour in _eightNeighbours(row, column, size)) {
          if (memberSet.contains(neighbour)) continue;
          final neighbourColor = source[neighbour];
          if (neighbourColor == null || neighbourColor != background) {
            enclosed = false;
            break;
          }
        }
        if (!enclosed) break;
      }
      if (!enclosed ||
          !component.every(
            (index) =>
                !protectedDetails[index] &&
                source[index] != null &&
                _deltaE(labs[source[index]!], labs[background]) <=
                    nearDelta * 1.5,
          )) {
        continue;
      }
      for (final index in component) {
        result[index] = background;
      }
    }
    return result;
  }

  static List<int?> _removeIsolatedCloseColors(
    List<int?> cells, {
    required int size,
    required List<_Lab> labs,
    required ColorMergeStrength strength,
    required List<bool> protectedDetails,
  }) {
    final source = List<int?>.from(cells);
    final result = List<int?>.from(cells);
    final threshold = strength.backgroundDeltaE;
    for (var row = 1; row < size - 1; row++) {
      for (var column = 1; column < size - 1; column++) {
        final index = row * size + column;
        final current = source[index];
        if (current == null || protectedDetails[index]) continue;
        final neighbours = <int?>[
          source[index - size],
          source[index - 1],
          source[index + 1],
          source[index + size],
        ];
        final target = _mode(neighbours);
        if (target != null &&
            neighbours.every((value) => value == target) &&
            _deltaE(labs[current], labs[target]) <= threshold) {
          result[index] = target;
        }
      }
    }
    return result;
  }

  static List<int?> _mergePaletteColors(
    List<int?> cells, {
    required int size,
    required List<BeadColor> colors,
    required List<_Lab> labs,
    required ColorMergeStrength strength,
    required List<bool> protectedDetails,
  }) {
    final result = List<int?>.from(cells);
    final counts = List<int>.filled(colors.length, 0);
    final protected = List<bool>.filled(colors.length, false);
    for (var i = 0; i < result.length; i++) {
      final color = result[i];
      if (color == null) continue;
      counts[color]++;
      if (protectedDetails[i]) protected[color] = true;
    }
    final significant = _significantPatches(result, size, counts.length);
    final active = <int>[
      for (var index = 0; index < counts.length; index++)
        if (counts[index] > 0) index,
    ];

    bool sameHueFamily(int first, int second) {
      final chromaFirst = math.sqrt(
        labs[first].a * labs[first].a + labs[first].b * labs[first].b,
      );
      final chromaSecond = math.sqrt(
        labs[second].a * labs[second].a + labs[second].b * labs[second].b,
      );
      if (chromaFirst < 12 || chromaSecond < 12) {
        return chromaFirst < 18 && chromaSecond < 18;
      }
      final difference = (_hue(labs[first]) - _hue(labs[second])).abs();
      return math.min(difference, 360 - difference) <= 28;
    }

    for (final source in List<int>.from(
      active,
    )..sort((a, b) => counts[a].compareTo(counts[b]))) {
      if (counts[source] == 0 || protected[source]) {
        continue;
      }
      var target = -1;
      var targetDistance = double.infinity;
      for (final candidate in active) {
        if (candidate == source ||
            counts[candidate] == 0 ||
            !sameHueFamily(source, candidate)) {
          continue;
        }
        final distance = _deltaE(labs[source], labs[candidate]);
        if (distance > strength.deltaE) continue;
        if ((counts[source] > 2 || significant[source]) &&
            distance > _rareMergeThreshold(strength)) {
          continue;
        }
        if (counts[candidate] > counts[source] ||
            (counts[candidate] == counts[source] &&
                distance < targetDistance)) {
          target = candidate;
          targetDistance = distance;
        }
      }
      if (target < 0) continue;
      for (var index = 0; index < result.length; index++) {
        if (result[index] == source) result[index] = target;
      }
      counts[target] += counts[source];
      counts[source] = 0;
    }

    // Enforce the selected shade-count ceiling only when a representative is
    // also within the selected Lab threshold. Real, separated shades remain.
    final families = <List<int>>[];
    for (final color in [
      for (var index = 0; index < counts.length; index++)
        if (counts[index] > 0) index,
    ]) {
      List<int>? family;
      for (final candidate in families) {
        if (candidate.any((member) => sameHueFamily(member, color))) {
          family = candidate;
          break;
        }
      }
      family ??= <int>[];
      if (!families.contains(family)) families.add(family);
      family.add(color);
    }
    for (final family in families) {
      if (family.length <= strength.maxColorsPerHue) continue;
      family.sort((a, b) => counts[b].compareTo(counts[a]));
      final keep = family.take(strength.maxColorsPerHue).toList();
      for (final source in family.skip(strength.maxColorsPerHue)) {
        if (protected[source] || significant[source]) continue;
        var target = -1;
        var distance = double.infinity;
        for (final candidate in keep) {
          final currentDistance = _deltaE(labs[source], labs[candidate]);
          if (currentDistance <= strength.deltaE &&
              currentDistance < distance) {
            target = candidate;
            distance = currentDistance;
          }
        }
        if (target < 0) continue;
        for (var index = 0; index < result.length; index++) {
          if (result[index] == source) result[index] = target;
        }
        counts[target] += counts[source];
        counts[source] = 0;
      }
    }
    return result;
  }

  static double _rareMergeThreshold(ColorMergeStrength strength) =>
      strength.deltaE;

  static List<bool> _significantPatches(
    List<int?> cells,
    int size,
    int colorCount,
  ) {
    final visited = List<bool>.filled(cells.length, false);
    final significant = List<bool>.filled(colorCount, false);
    final minimum = math.max(3, (size * size * .0015).ceil());
    for (var start = 0; start < cells.length; start++) {
      final color = cells[start];
      if (color == null || visited[start]) continue;
      final component = _connectedComponent(cells, start, size, visited);
      if (component.length >= minimum) significant[color] = true;
    }
    return significant;
  }

  static List<int> _connectedComponent(
    List<int?> cells,
    int start,
    int size,
    List<bool> visited,
  ) {
    final color = cells[start];
    final queue = <int>[start];
    final component = <int>[];
    visited[start] = true;
    for (var head = 0; head < queue.length; head++) {
      final index = queue[head];
      component.add(index);
      final row = index ~/ size;
      final column = index % size;
      for (final next in _fourNeighbourIndexes(row, column, size)) {
        if (!visited[next] && cells[next] == color) {
          visited[next] = true;
          queue.add(next);
        }
      }
    }
    return component;
  }

  static List<int> _fourNeighbourIndexes(int row, int column, int size) => [
    if (row > 0) (row - 1) * size + column,
    if (row + 1 < size) (row + 1) * size + column,
    if (column > 0) row * size + column - 1,
    if (column + 1 < size) row * size + column + 1,
  ];

  static List<int> _eightNeighbours(int row, int column, int size) => [
    for (var r = math.max(0, row - 1); r <= math.min(size - 1, row + 1); r++)
      for (
        var c = math.max(0, column - 1);
        c <= math.min(size - 1, column + 1);
        c++
      )
        if (r != row || c != column) r * size + c,
  ];

  static List<int?> _fourNeighbourValues(
    List<int?> cells,
    int row,
    int column,
    int size,
  ) => [
    for (final index in _fourNeighbourIndexes(row, column, size)) cells[index],
  ];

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
    // Prefer a coherent candidate whose logical source grid is closest to
    // the requested output grid. This prevents a 2× block candidate from
    // swallowing a real 1× detail grid when both are otherwise consistent.
    final targetScalePenalty =
        .18 * math.log(estimatedLogicalSize / targetSize).abs();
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
  ) => _sampleArea(
    source,
    x0.toDouble(),
    y0.toDouble(),
    x1.toDouble(),
    y1.toDouble(),
  );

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

  static double _hue(_Lab lab) {
    var hue = math.atan2(lab.b, lab.a) * 180 / math.pi;
    if (hue < 0) hue += 360;
    return hue;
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
          PatternGenerator._dominantPixel(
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
    final selected = byKey[key]!;
    return _Rgb(
      selected.red,
      selected.green,
      selected.blue,
      protectDetail: values.any((value) => value.protectDetail),
    );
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
  const _Rgb(this.red, this.green, this.blue, {this.protectDetail = false});
  final int red;
  final int green;
  final int blue;
  final bool protectDetail;
}

class _BinStats {
  _BinStats(this.key)
    : _red = List<double>.filled(16, 0),
      _green = List<double>.filled(16, 0),
      _blue = List<double>.filled(16, 0);

  final int key;
  final List<double> _red;
  final List<double> _green;
  final List<double> _blue;
  double weight = 0;
  int pixels = 0;
  int adjacentPairs = 0;
  int minX = 1 << 30;
  int minY = 1 << 30;
  int maxX = -1;
  int maxY = -1;
  final Set<int> _edges = {};

  int get touchedEdges => _edges.length;
  double get coherence => adjacentPairs / math.max(1, pixels * 2);
  double get compactness =>
      pixels / math.max(1, (maxX - minX + 1) * (maxY - minY + 1));

  void add(
    int red,
    int green,
    int blue,
    double sampleWeight,
    int x,
    int y,
    int links, {
    required bool touchesLeft,
    required bool touchesRight,
    required bool touchesTop,
    required bool touchesBottom,
  }) {
    weight += sampleWeight;
    pixels++;
    adjacentPairs += links;
    _red[(red & 15)] += sampleWeight;
    _green[(green & 15)] += sampleWeight;
    _blue[(blue & 15)] += sampleWeight;
    minX = math.min(minX, x);
    minY = math.min(minY, y);
    maxX = math.max(maxX, x);
    maxY = math.max(maxY, y);
    if (touchesLeft) _edges.add(0);
    if (touchesRight) _edges.add(1);
    if (touchesTop) _edges.add(2);
    if (touchesBottom) _edges.add(3);
  }

  _Rgb get medianColor => _Rgb(
    _median(_red, ((key >> 8) & 15) * 16),
    _median(_green, ((key >> 4) & 15) * 16),
    _median(_blue, (key & 15) * 16),
  );

  int _median(List<double> bins, int base) {
    final half = weight / 2;
    var seen = 0.0;
    for (var index = 0; index < bins.length; index++) {
      seen += bins[index];
      if (seen >= half) return base + index;
    }
    return base + bins.length - 1;
  }
}

class _Lab {
  const _Lab(this.l, this.a, this.b);
  final double l;
  final double a;
  final double b;
}
