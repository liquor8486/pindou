import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'bead_color.dart';

/// Image families receive different bounded working rasters and segmentation
/// rules. Classification is content based and is also exported in diagnostics.
enum SubjectImageType { flatIllustration, lineArt, pixelArt, photograph }

class SubjectImageAnalysis {
  const SubjectImageAnalysis({
    required this.type,
    required this.uniqueColorBins,
    required this.effectiveColorBins,
    required this.grayscaleFraction,
    required this.edgeDensity,
    required this.pixelGridScore,
    required this.pixelBlockSize,
  });

  final SubjectImageType type;
  final int uniqueColorBins;

  /// Coarse color bins needed to cover 95% of visible samples.
  final int effectiveColorBins;
  final double grayscaleFraction;
  final double edgeDensity;
  final double pixelGridScore;
  final int? pixelBlockSize;

  Map<String, Object?> toJson() => <String, Object?>{
    'type': type.name,
    'uniqueColorBins': uniqueColorBins,
    'effectiveColorBins95Percent': effectiveColorBins,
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
    this.preservedFeatureCells = 0,
  });

  final List<BeadColor?> cells;
  final int segmentationRegions;
  final int preservedFeatureCells;
}

/// Deterministic global color-region segmentation followed by area-coverage
/// assignment to output cells. Unlike independent per-cell nearest-color
/// matching, the source is first quantized into a shared region map; a cell is
/// then assigned from the regions covering it.
class RegionPatternQuantizer {
  const RegionPatternQuantizer._();

  static SubjectImageAnalysis analyze(
    img.Image source, {
    bool pixelArt = false,
  }) {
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
    // Keep a larger probe for block regularity. A 144px probe is sufficient
    // for color/edge statistics but can collapse an actual pixel block to one
    // sample, especially for horizontal pixel-art banners.
    const gridProbeEdge = 256;
    final gridProbe = longest > gridProbeEdge
        ? img.copyResize(
            source,
            width: math.max(
              1,
              (source.width * gridProbeEdge / longest).round(),
            ),
            height: math.max(
              1,
              (source.height * gridProbeEdge / longest).round(),
            ),
            interpolation: img.Interpolation.nearest,
          )
        : source;
    final bins = <int>{};
    final robustBins = <int, int>{};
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
        final robustKey = ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5);
        robustBins.update(robustKey, (count) => count + 1, ifAbsent: () => 1);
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
    final grid = _pixelGridScore(gridProbe);
    final effectiveColorBins = _effectiveBinCount(robustBins, visible);
    final SubjectImageType type;
    // JPEG compression and overlaid watermarks create many rare colors and
    // prevent exact block purity. Use regularity plus robust color coverage.
    if ((grid.$1 >= .38 && effectiveColorBins <= 72 && edgeDensity >= .045) ||
        (grid.$1 >= .30 && effectiveColorBins <= 8 && bins.length <= 120)) {
      type = SubjectImageType.pixelArt;
    } else if (grayscaleFraction >= .78 &&
        bins.length <= 52 &&
        edgeDensity >= .12) {
      type = SubjectImageType.lineArt;
    } else if (edgeDensity < .015 && effectiveColorBins > 8) {
      // A smooth, broad color ramp is a common photographic signal. The
      // raw-bin fallback below is reserved for edge-bearing compressed art.
      type = SubjectImageType.photograph;
    } else if (bins.length <= 72 && edgeDensity <= .48) {
      type = SubjectImageType.flatIllustration;
    } else if (effectiveColorBins <= 32 &&
        edgeDensity >= .015 &&
        edgeDensity <= .48 &&
        grid.$1 < .45) {
      // JPEG/re-encoded flat art can contain hundreds of rare 4-bit RGB
      // bins around antialiased edges even when a few colors cover nearly all
      // pixels. Use the robust 95%-coverage count here so these images still
      // receive the illustration contour/coherent-region pipeline instead
      // of the photo path. Natural photos retain a much broader color mass.
      type = SubjectImageType.flatIllustration;
    } else {
      type = SubjectImageType.photograph;
    }
    return SubjectImageAnalysis(
      type: pixelArt ? SubjectImageType.pixelArt : type,
      uniqueColorBins: bins.length,
      effectiveColorBins: effectiveColorBins,
      grayscaleFraction: grayscaleFraction,
      edgeDensity: edgeDensity,
      pixelGridScore: grid.$1,
      pixelBlockSize: grid.$2,
    );
  }

  static int _effectiveBinCount(Map<int, int> histogram, int total) {
    if (histogram.isEmpty || total <= 0) return 0;
    final counts = histogram.values.toList()..sort((a, b) => b.compareTo(a));
    final target = total * .95;
    var covered = 0;
    var bins = 0;
    for (final count in counts) {
      covered += count;
      bins++;
      if (covered >= target) break;
    }
    return bins;
  }

  static RegionQuantizationResult generate({
    required img.Image source,
    required int width,
    required int height,
    required List<BeadColor> palette,
    required int maxColors,
    required SubjectImageAnalysis analysis,
    bool alignContours = false,
    bool preserveRepeatedPixelTexture = true,
  }) {
    if (palette.isEmpty || width <= 0 || height <= 0) {
      throw ArgumentError('图纸尺寸和色卡必须有效');
    }

    // Pixel art already carries a spatial grouping signal: one source block is
    // one logical pixel.  Running it through the general resize -> global
    // segmentation path first can move a one-cell eye/nose across a boundary,
    // then turn a continuous cheek or outline into unrelated cell decisions.
    // Keep the region pipeline for illustrations/photos, but use a direct
    // block-aligned sampler for pixel art.  The sampler still performs one
    // deterministic global Lab palette reduction, so this is not a
    // single-image or single-colour special case.
    if (analysis.type == SubjectImageType.pixelArt &&
        source.width >= width * 2 &&
        source.height >= height * 2) {
      return _generatePixelAligned(
        source: source,
        width: width,
        height: height,
        palette: palette,
        maxColors: maxColors,
        preserveRepeatedPixelTexture: preserveRepeatedPixelTexture,
      );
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
        ? _subjectCenters(
            points,
            regionBudget,
            protectedSeeds: _compactSourceModeSeeds(
              points: points,
              source: work,
              width: width,
              height: height,
              samplesPerCell: samplesPerCell,
              budget: regionBudget,
            ),
          )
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
    final repeatedMinorityRegions = analysis.effectiveColorBins <= 8
        ? _repeatedCompactRegionRoots(
            pixelRegions: pixelRegions,
            regionWeights: regionWeights,
            regionLabs: regionLabs,
            cellArea: samplesPerCell * samplesPerCell,
            width: work.width,
            height: work.height,
          )
        : const <int>{};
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
      // JPEG pixel art often produces several nearby variants of one fill.
      // Merge only a small Lab neighborhood; strong outline/detail colors
      // remain separated by the much larger perceptual distance.
      SubjectImageType.pixelArt => 10.0,
      SubjectImageType.photograph => 2.8,
    };
    for (final link in links) {
      var first = _find(parent, link >> 16);
      var second = _find(parent, link & 0xffff);
      if (first == second) continue;
      // Do not absorb a recurring compact minority mode into a broad fill.
      // This prevents later grid voting from losing sparse but repeated marks.
      if (repeatedMinorityRegions.contains(first) ||
          repeatedMinorityRegions.contains(second)) {
        continue;
      }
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
    final phase = alignContours || analysis.type == SubjectImageType.pixelArt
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
    final selectedRoots = List<int>.filled(width * height, -1);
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
      selectedRoots[cell] = selected;
      output[cell] = regionColors[selected];
    }

    final protectedFeatureCells = List<bool>.filled(width * height, false);
    // A continuous high-contrast source region that crosses a cell boundary
    // may occupy less than half a cell. Preserve that line/detail only when a
    // neighboring cell independently supports the same segmented region.
    // Spatial contour locking is for illustration/line semantics. In photos,
    // dark fur, hair and foliage are texture rather than outlines; the compact
    // high-contrast feature pass below remains available without locking those
    // broad natural-image edges into peppered cells.
    if (analysis.type == SubjectImageType.flatIllustration ||
        analysis.type == SubjectImageType.lineArt) {
      _preserveSupportedContours(
        output,
        selectedRoots,
        cellCounts,
        opaqueCounts,
        regionColors,
        parent,
        protectedFeatureCells,
        pixelRegions,
        work.width,
        work.height,
        phase.$1,
        phase.$2,
        samplesPerCell,
        width,
        height,
        analysis.type == SubjectImageType.lineArt ? .075 : .11,
      );
    }
    if (analysis.type == SubjectImageType.pixelArt) {
      _preserveCompactHighContrastDetails(
        output: output,
        selectedRoots: selectedRoots,
        protectedCells: protectedFeatureCells,
        counts: cellCounts,
        opaqueCounts: opaqueCounts,
        pixelRegions: pixelRegions,
        regionColors: regionColors,
        mergedLabs: mergedLabs,
        parent: parent,
        width: width,
        height: height,
        sourceWidth: work.width,
        sourceHeight: work.height,
        phaseX: phase.$1,
        phaseY: phase.$2,
        samplesPerCell: samplesPerCell,
      );
    }
    if (analysis.type != SubjectImageType.pixelArt) {
      _preserveHighContrastMinorityModes(
        output: output,
        selectedRoots: selectedRoots,
        protectedCells: protectedFeatureCells,
        counts: cellCounts,
        opaqueCounts: opaqueCounts,
        pixelRegions: pixelRegions,
        regionColors: regionColors,
        mergedLabs: mergedLabs,
        parent: parent,
        width: width,
        height: height,
        sourceWidth: work.width,
        sourceHeight: work.height,
        phaseX: phase.$1,
        phaseY: phase.$2,
        samplesPerCell: samplesPerCell,
      );
      _preserveRepeatedHighContrastModes(
        output: output,
        selectedRoots: selectedRoots,
        protectedCells: protectedFeatureCells,
        counts: cellCounts,
        opaqueCounts: opaqueCounts,
        regionColors: regionColors,
        mergedLabs: mergedLabs,
        parent: parent,
        width: width,
        height: height,
        effectiveColorBins: analysis.effectiveColorBins,
      );
    }
    final sourceRoots = List<int>.of(selectedRoots);
    _regularizeGridRegions(
      output: output,
      selectedRoots: selectedRoots,
      sourceRoots: sourceRoots,
      cellCounts: cellCounts,
      opaqueCounts: opaqueCounts,
      regionColors: regionColors,
      regionLabs: mergedLabs,
      protectedCells: protectedFeatureCells,
      width: width,
      height: height,
    );
    final sourceLabs = List<_Lab?>.generate(
      output.length,
      (cell) => selectedRoots[cell] < 0
          ? null
          : mergedLabs[_find(parent, selectedRoots[cell])],
      growable: false,
    );
    _mergeUnsupportedNearColorIslands(
      output: output,
      sourceLabs: sourceLabs,
      protectedCells: protectedFeatureCells,
      width: width,
      height: height,
    );
    final roots = <int>{
      for (var i = 0; i < centers.length; i++) _find(parent, i),
    };
    return RegionQuantizationResult(
      cells: List<BeadColor?>.unmodifiable(output),
      segmentationRegions: roots.length,
      preservedFeatureCells: protectedFeatureCells
          .where((value) => value)
          .length,
    );
  }

  /// Samples a pixel-art source by logical output cells instead of first
  /// resizing it to a segmentation raster.  A small phase search chooses the
  /// partition with the highest within-cell color coherence; this keeps a
  /// one-cell feature together without assuming where the source was cropped.
  static RegionQuantizationResult _generatePixelAligned({
    required img.Image source,
    required int width,
    required int height,
    required List<BeadColor> palette,
    required int maxColors,
    required bool preserveRepeatedPixelTexture,
  }) {
    final cellWidth = source.width / width;
    final cellHeight = source.height / height;
    final phaseX = _pixelPhaseCandidates(cellWidth);
    final phaseY = _pixelPhaseCandidates(cellHeight);
    _PixelGridSample? best;
    var bestScore = -double.infinity;
    for (final offsetY in phaseY) {
      for (final offsetX in phaseX) {
        final candidate = _samplePixelGrid(
          source,
          width,
          height,
          cellWidth,
          cellHeight,
          offsetX,
          offsetY,
        );
        if (candidate.score > bestScore) {
          bestScore = candidate.score;
          best = candidate;
        }
      }
    }
    final selected = preserveRepeatedPixelTexture
        ? _promoteRepeatedMinorityModes(best!, width, height)
        : best!;
    final points = <_Point>[];
    for (var index = 0; index < selected.cells.length; index++) {
      final cell = selected.cells[index];
      if (cell == null) continue;
      points.add(_Point(index, cell.opaqueCount, cell.lab));
    }
    if (points.isEmpty) {
      return RegionQuantizationResult(
        cells: List<BeadColor?>.filled(width * height, null),
        segmentationRegions: 0,
      );
    }

    // Merge JPEG variants only at the shared cell-color level.  A real eye,
    // nose, outline, or cheek color remains a separate cluster when its Lab
    // distance is materially larger than compression noise.
    final clusters = _clusterPixelCells(points, 8.0);
    final centers = clusters.length <= maxColors
        ? clusters.map((cluster) => cluster.lab).toList(growable: false)
        : _subjectCenters(
            clusters
                .asMap()
                .entries
                .map(
                  (entry) =>
                      _Point(entry.key, entry.value.weight, entry.value.lab),
                )
                .toList(growable: false),
            math.min(maxColors, clusters.length),
          );
    final output = List<BeadColor?>.filled(width * height, null);
    final sourceLabs = List<_Lab?>.filled(width * height, null);
    for (var index = 0; index < output.length; index++) {
      final cell = selected.cells[index];
      if (cell == null) continue;
      sourceLabs[index] = cell.lab;
      var nearest = 0;
      var distance = double.infinity;
      for (var center = 0; center < centers.length; center++) {
        final candidate = _distanceSquared(cell.lab, centers[center]);
        if (candidate < distance) {
          distance = candidate;
          nearest = center;
        }
      }
      output[index] = _nearestBead(centers[nearest], palette);
    }
    _mergeUnsupportedNearColorIslands(
      output: output,
      sourceLabs: sourceLabs,
      width: width,
      height: height,
    );
    return RegionQuantizationResult(
      cells: List<BeadColor?>.unmodifiable(output),
      segmentationRegions: centers.length,
    );
  }

  static List<double> _pixelPhaseCandidates(double cellSize) {
    final quarter = cellSize * .25;
    return <double>[-quarter, -quarter * .5, 0, quarter * .5, quarter];
  }

  static _PixelGridSample _samplePixelGrid(
    img.Image source,
    int width,
    int height,
    double cellWidth,
    double cellHeight,
    double offsetX,
    double offsetY,
  ) {
    final cells = List<_PixelCellSample?>.filled(width * height, null);
    var score = 0.0;
    final reusable = source.getPixel(0, 0);
    for (var row = 0; row < height; row++) {
      final y0 = math.max(0, (row * cellHeight + offsetY).round());
      final y1 = math.min(
        source.height - 1,
        ((row + 1) * cellHeight + offsetY).round() - 1,
      );
      for (var column = 0; column < width; column++) {
        final x0 = math.max(0, (column * cellWidth + offsetX).round());
        final x1 = math.min(
          source.width - 1,
          ((column + 1) * cellWidth + offsetX).round() - 1,
        );
        if (x1 < x0 || y1 < y0) continue;
        final bins = <int, _Mass>{};
        var opaque = 0;
        for (var y = y0; y <= y1; y++) {
          for (var x = x0; x <= x1; x++) {
            final pixel = source.getPixel(x, y, reusable);
            if (pixel.a.toInt() <= 1) continue;
            final red = pixel.r.toInt();
            final green = pixel.g.toInt();
            final blue = pixel.b.toInt();
            final key = ((red >> 4) << 8) | ((green >> 4) << 4) | blue >> 4;
            bins.putIfAbsent(key, _Mass.new).add(red, green, blue);
            opaque++;
          }
        }
        if (opaque == 0 || bins.isEmpty) continue;
        final modes = _pixelModeClusters(bins);
        final dominant = modes.first;
        final share = dominant.weight / opaque;
        // A transparent corner or a clipped edge may contain only a small
        // sliver of a source block.  Keep it only when the block has enough
        // support to be a real bead, not a one-pixel halo.
        if (share < .42 ||
            opaque < math.max(2, (x1 - x0 + 1) * (y1 - y0 + 1) ~/ 8)) {
          continue;
        }
        cells[row * width + column] = _PixelCellSample(
          dominant.lab,
          opaque,
          share,
          minorityLab: modes.length < 2 ? null : modes[1].lab,
          minorityShare: modes.length < 2 ? 0 : modes[1].weight / opaque,
        );
        score += opaque * share * share * share;
      }
    }

    // Purity alone can choose a phase that happens to preserve large flat
    // fills while moving a one-cell eye.  Add the repeated pixel-art edge
    // signal: the correct phase places block boundaries on high-energy edges,
    // not through the quiet interior of a block.  This remains content based
    // and is evaluated from all visible source pairs, not from fixed features.
    final verticalBoundaries = <int>{
      for (var column = 1; column < width; column++)
        (column * cellWidth + offsetX).round(),
    };
    final horizontalBoundaries = <int>{
      for (var row = 1; row < height; row++)
        (row * cellHeight + offsetY).round(),
    };
    var boundaryEnergy = 0.0;
    var boundaryPairs = 0;
    var interiorEnergy = 0.0;
    var interiorPairs = 0;
    for (var y = 0; y < source.height; y += 2) {
      for (var x = 0; x + 1 < source.width; x += 2) {
        final first = source.getPixel(x, y, reusable);
        final second = source.getPixel(x + 1, y, reusable);
        if (first.a.toInt() <= 1 || second.a.toInt() <= 1) continue;
        final energy = _deltaRgb(
          first.r.toInt(),
          first.g.toInt(),
          first.b.toInt(),
          second.r.toInt(),
          second.g.toInt(),
          second.b.toInt(),
        );
        if (verticalBoundaries.contains(x + 1)) {
          boundaryEnergy += energy;
          boundaryPairs++;
        } else {
          interiorEnergy += energy;
          interiorPairs++;
        }
      }
    }
    for (var y = 0; y + 1 < source.height; y += 2) {
      for (var x = 0; x < source.width; x += 2) {
        final first = source.getPixel(x, y, reusable);
        final second = source.getPixel(x, y + 1, reusable);
        if (first.a.toInt() <= 1 || second.a.toInt() <= 1) continue;
        final energy = _deltaRgb(
          first.r.toInt(),
          first.g.toInt(),
          first.b.toInt(),
          second.r.toInt(),
          second.g.toInt(),
          second.b.toInt(),
        );
        if (horizontalBoundaries.contains(y + 1)) {
          boundaryEnergy += energy;
          boundaryPairs++;
        } else {
          interiorEnergy += energy;
          interiorPairs++;
        }
      }
    }
    if (boundaryPairs > 0 && interiorPairs > 0) {
      final boundaryMean = boundaryEnergy / boundaryPairs;
      final interiorMean = interiorEnergy / interiorPairs;
      score +=
          (boundaryMean - interiorMean) * source.width * source.height * .02;
    }
    return _PixelGridSample(cells, score);
  }

  /// Low-area pixel-art modes are retained only when the same perceptual
  /// color recurs across a meaningful part of the grid. This keeps repeated
  /// texture/pattern marks without turning one-off compression specks into
  /// beads. Compact high-contrast details remain handled by dominant-cell
  /// coverage and the shared contour/detail safeguards.
  static _PixelGridSample _promoteRepeatedMinorityModes(
    _PixelGridSample sample,
    int width,
    int height,
  ) {
    final clusters = <_PixelCluster>[];
    final assignments = List<int>.filled(sample.cells.length, -1);
    final occupiedQuadrants = <int>[];
    for (var index = 0; index < sample.cells.length; index++) {
      final cell = sample.cells[index];
      final minority = cell?.minorityLab;
      if (cell == null || minority == null) continue;
      if (cell.minorityShare < .01 || cell.minorityShare > .45) continue;
      if (math.sqrt(_distanceSquared(cell.lab, minority)) < 12) continue;

      var selected = -1;
      var bestDistance = double.infinity;
      for (var cluster = 0; cluster < clusters.length; cluster++) {
        final distance = _distanceSquared(minority, clusters[cluster].lab);
        if (distance < bestDistance) {
          bestDistance = distance;
          selected = cluster;
        }
      }
      if (selected < 0 || bestDistance > 8 * 8) {
        selected = clusters.length;
        clusters.add(_PixelCluster(minority, 0));
        occupiedQuadrants.add(0);
      }
      clusters[selected].add(minority, 1);
      assignments[index] = selected;
      final row = index ~/ width;
      final column = index % width;
      final quadrant =
          (row >= height ~/ 2 ? 2 : 0) + (column >= width ~/ 2 ? 1 : 0);
      occupiedQuadrants[selected] |= 1 << quadrant;
    }

    final minimumSupport = math.max(8, (width * height * .015).ceil());
    final supported = List<bool>.generate(clusters.length, (index) {
      final quadrantCount = _bitCount(occupiedQuadrants[index]);
      return clusters[index].weight >= minimumSupport && quadrantCount >= 3;
    }, growable: false);
    if (!supported.contains(true)) return sample;

    final cells = List<_PixelCellSample?>.generate(sample.cells.length, (
      index,
    ) {
      final cluster = assignments[index];
      final cell = sample.cells[index];
      if (cell == null || cluster < 0 || !supported[cluster]) return cell;
      return _PixelCellSample(
        cell.minorityLab!,
        cell.opaqueCount,
        cell.minorityShare,
        minorityLab: cell.lab,
        minorityShare: cell.dominantShare,
      );
    }, growable: false);
    return _PixelGridSample(cells, sample.score);
  }

  static int _bitCount(int value) {
    var count = 0;
    while (value != 0) {
      count += value & 1;
      value >>= 1;
    }
    return count;
  }

  static List<_PixelCluster> _pixelModeClusters(Map<int, _Mass> bins) {
    final points =
        bins.entries
            .map((entry) => _Point.fromMass(entry.key, entry.value))
            .toList(growable: false)
          ..sort((a, b) {
            final byWeight = b.weight.compareTo(a.weight);
            return byWeight != 0 ? byWeight : a.key.compareTo(b.key);
          });
    final clusters = <_PixelCluster>[];
    for (final point in points) {
      var selected = -1;
      var best = double.infinity;
      for (var index = 0; index < clusters.length; index++) {
        final distance = _distanceSquared(point.lab, clusters[index].lab);
        if (distance < best) {
          best = distance;
          selected = index;
        }
      }
      if (selected < 0 || best > 10 * 10) {
        clusters.add(_PixelCluster(point.lab, point.weight));
      } else {
        clusters[selected].add(point.lab, point.weight);
      }
    }
    clusters.sort((a, b) => b.weight.compareTo(a.weight));
    return clusters;
  }

  static List<_PixelCluster> _clusterPixelCells(
    List<_Point> points,
    double threshold,
  ) {
    final clusters = <_PixelCluster>[];
    final ordered = List<_Point>.from(points)
      ..sort((a, b) {
        final byWeight = b.weight.compareTo(a.weight);
        return byWeight != 0 ? byWeight : a.key.compareTo(b.key);
      });
    for (final point in ordered) {
      var selected = -1;
      var best = double.infinity;
      for (var index = 0; index < clusters.length; index++) {
        final distance = _distanceSquared(point.lab, clusters[index].lab);
        if (distance < best) {
          best = distance;
          selected = index;
        }
      }
      if (selected < 0 || best > threshold * threshold) {
        clusters.add(_PixelCluster(point.lab, point.weight));
      } else {
        clusters[selected].add(point.lab, point.weight);
      }
    }
    return clusters;
  }

  /// Applies the same structure safeguard to every image family. A single
  /// bead which differs from all four cardinal neighbors is not automatically
  /// noise: its source-cell Lab evidence must also be close to each neighbor.
  /// This removes a palette/quantization flip on a flat surface while keeping
  /// real eyes, outline turns, lettering strokes and highlights whose source
  /// pixels establish a strong edge.
  static void _mergeUnsupportedNearColorIslands({
    required List<BeadColor?> output,
    required List<_Lab?> sourceLabs,
    List<bool>? protectedCells,
    required int width,
    required int height,
  }) {
    const maximumSourceDeltaE = 11.0;
    final replacements = <int, BeadColor>{};
    for (var row = 1; row + 1 < height; row++) {
      for (var column = 1; column + 1 < width; column++) {
        final index = row * width + column;
        final current = output[index];
        final currentLab = sourceLabs[index];
        if (current == null ||
            currentLab == null ||
            (protectedCells?[index] ?? false)) {
          continue;
        }
        final neighbors = <int>[
          index - width,
          index + width,
          index - 1,
          index + 1,
        ];
        final surrounding = output[neighbors.first];
        if (surrounding == null || surrounding.code == current.code) continue;
        if (!neighbors.every((neighbor) {
          final neighborColor = output[neighbor];
          final neighborLab = sourceLabs[neighbor];
          if (neighborColor == null ||
              neighborLab == null ||
              neighborColor.code != surrounding.code) {
            return false;
          }
          return math.sqrt(_distanceSquared(currentLab, neighborLab)) <=
              maximumSourceDeltaE;
        })) {
          continue;
        }
        replacements[index] = surrounding;
      }
    }
    for (final entry in replacements.entries) {
      output[entry.key] = entry.value;
    }
  }

  /// Restores a compact, high-contrast minority mode which would otherwise
  /// lose a cell-level majority vote. This is color-agnostic: it uses Lab
  /// separation, source support, and a small global lock budget rather than
  /// a named bead color or image-specific feature location.
  static void _preserveHighContrastMinorityModes({
    required List<BeadColor?> output,
    required List<int> selectedRoots,
    required List<bool> protectedCells,
    required List<Map<int, int>> counts,
    required List<int> opaqueCounts,
    required List<int> pixelRegions,
    required List<BeadColor> regionColors,
    required List<_Lab> mergedLabs,
    required List<int> parent,
    required int width,
    required int height,
    required int sourceWidth,
    required int sourceHeight,
    required int phaseX,
    required int phaseY,
    required int samplesPerCell,
  }) {
    final candidates = <(int, int, double)>[];
    for (var cell = 0; cell < output.length; cell++) {
      if (protectedCells[cell]) continue;
      final currentRoot = selectedRoots[cell];
      final opaque = opaqueCounts[cell];
      if (currentRoot < 0 || opaque == 0 || output[cell] == null) continue;
      final dominantRoot = _find(parent, currentRoot);
      for (final evidence in counts[cell].entries) {
        final root = _find(parent, evidence.key);
        if (root == dominantRoot || evidence.value < 3) continue;
        final share = evidence.value / opaque;
        if (share < .10 || share > .45) continue;
        final contrast = math.sqrt(
          _distanceSquared(mergedLabs[dominantRoot], mergedLabs[root]),
        );
        if (contrast < 20 ||
            regionColors[root].code == output[cell]!.code ||
            !_hasStrongNeighborContrast(
              cell: cell,
              candidateRoot: root,
              dominantRoot: dominantRoot,
              counts: counts,
              mergedLabs: mergedLabs,
              parent: parent,
              width: width,
              height: height,
            ) ||
            !_hasCompactCellMode(
              cell: cell,
              root: root,
              pixelRegions: pixelRegions,
              parent: parent,
              width: width,
              height: height,
              sourceWidth: sourceWidth,
              sourceHeight: sourceHeight,
              phaseX: phaseX,
              phaseY: phaseY,
              samplesPerCell: samplesPerCell,
            )) {
          continue;
        }
        candidates.add((cell, root, contrast * share));
      }
    }
    candidates.sort((first, second) {
      final byScore = second.$3.compareTo(first.$3);
      if (byScore != 0) return byScore;
      final byCell = first.$1.compareTo(second.$1);
      return byCell != 0 ? byCell : first.$2.compareTo(second.$2);
    });
    final budget = math.max(1, (output.length * .005).floor());
    final selectedCells = <int>{};
    for (final candidate in candidates) {
      final cell = candidate.$1;
      if (!selectedCells.add(cell)) continue;
      final root = candidate.$2;
      selectedRoots[cell] = root;
      output[cell] = regionColors[root];
      protectedCells[cell] = true;
      if (selectedCells.length >= budget) break;
    }
  }

  static bool _hasStrongNeighborContrast({
    required int cell,
    required int candidateRoot,
    required int dominantRoot,
    required List<Map<int, int>> counts,
    required List<_Lab> mergedLabs,
    required List<int> parent,
    required int width,
    required int height,
  }) {
    final row = cell ~/ width;
    final column = cell % width;
    final candidate = _find(parent, candidateRoot);
    final dominant = _find(parent, dominantRoot);
    var supportedEdges = 0;
    for (final neighbor in <int>[
      if (row > 0) cell - width,
      if (row + 1 < height) cell + width,
      if (column > 0) cell - 1,
      if (column + 1 < width) cell + 1,
    ]) {
      final neighborEvidence = counts[neighbor];
      final neighborTotal = neighborEvidence.values.fold<int>(
        0,
        (a, b) => a + b,
      );
      final neighborDominant = neighborEvidence.entries
          .fold<MapEntry<int, int>?>(
            null,
            (best, entry) =>
                best == null || entry.value > best.value ? entry : best,
          );
      if (neighborDominant == null ||
          neighborTotal == 0 ||
          _find(parent, neighborDominant.key) != dominant ||
          neighborDominant.value / neighborTotal < .45) {
        continue;
      }
      if (math.sqrt(
            _distanceSquared(mergedLabs[candidate], mergedLabs[dominant]),
          ) >=
          20) {
        supportedEdges++;
      }
    }
    return supportedEdges >= 2;
  }

  /// Keeps a repeated high-contrast minority mode in low-palette artwork.
  /// Unlike the tiny one-off feature lock, this preserves a recurring source
  /// mark across cells (for example a sparse pixel motif) and is bounded to a
  /// modest fraction of the grid. No image coordinates or color names are
  /// involved.
  static void _preserveRepeatedHighContrastModes({
    required List<BeadColor?> output,
    required List<int> selectedRoots,
    required List<bool> protectedCells,
    required List<Map<int, int>> counts,
    required List<int> opaqueCounts,
    required List<BeadColor> regionColors,
    required List<_Lab> mergedLabs,
    required List<int> parent,
    required int width,
    required int height,
    required int effectiveColorBins,
  }) {
    if (effectiveColorBins > 8) return;
    final support = <int, int>{};
    final candidates = <(int, int, double)>[];
    for (var cell = 0; cell < output.length; cell++) {
      final dominantRoot = selectedRoots[cell];
      final opaque = opaqueCounts[cell];
      if (dominantRoot < 0 || opaque == 0 || output[cell] == null) continue;
      final dominant = _find(parent, dominantRoot);
      for (final evidence in counts[cell].entries) {
        final root = _find(parent, evidence.key);
        if (root == dominant) continue;
        final share = evidence.value / opaque;
        if (share < .05 || share > .45) continue;
        final contrast = math.sqrt(
          _distanceSquared(mergedLabs[dominant], mergedLabs[root]),
        );
        if (contrast < 20 || regionColors[root].code == output[cell]!.code) {
          continue;
        }
        support.update(root, (count) => count + 1, ifAbsent: () => 1);
        candidates.add((cell, root, contrast * share));
      }
    }
    final repeatedRoots = support.entries
        .where((entry) => entry.value >= 4)
        .map((entry) => entry.key)
        .toSet();
    if (repeatedRoots.isEmpty) return;
    candidates.removeWhere(
      (candidate) => !repeatedRoots.contains(candidate.$2),
    );
    candidates.sort((first, second) {
      final byScore = second.$3.compareTo(first.$3);
      return byScore != 0 ? byScore : first.$1.compareTo(second.$1);
    });
    final budget = math.max(1, (output.length * .10).ceil());
    var preserved = 0;
    for (final candidate in candidates) {
      final cell = candidate.$1;
      if (protectedCells[cell]) continue;
      final root = candidate.$2;
      selectedRoots[cell] = root;
      output[cell] = regionColors[root];
      protectedCells[cell] = true;
      preserved++;
      if (preserved >= budget) break;
    }
  }

  static bool _hasCompactCellMode({
    required int cell,
    required int root,
    required List<int> pixelRegions,
    required List<int> parent,
    required int width,
    required int height,
    required int sourceWidth,
    required int sourceHeight,
    required int phaseX,
    required int phaseY,
    required int samplesPerCell,
  }) {
    final row = cell ~/ width;
    final column = cell % width;
    final startX = (column * samplesPerCell - phaseX).clamp(0, sourceWidth);
    final endX = ((column + 1) * samplesPerCell - phaseX).clamp(0, sourceWidth);
    final startY = (row * samplesPerCell - phaseY).clamp(0, sourceHeight);
    final endY = ((row + 1) * samplesPerCell - phaseY).clamp(0, sourceHeight);
    final pixels = <int>{};
    for (var y = startY; y < endY; y++) {
      for (var x = startX; x < endX; x++) {
        final sourceRoot = pixelRegions[y * sourceWidth + x];
        if (sourceRoot >= 0 && _find(parent, sourceRoot) == root) {
          pixels.add(y * sourceWidth + x);
        }
      }
    }
    if (pixels.length < 3) return false;
    var largest = 0;
    final remaining = Set<int>.of(pixels);
    while (remaining.isNotEmpty) {
      final start = remaining.first;
      remaining.remove(start);
      final queue = <int>[start];
      var size = 0;
      for (var cursor = 0; cursor < queue.length; cursor++) {
        final index = queue[cursor];
        size++;
        final x = index % sourceWidth;
        final y = index ~/ sourceWidth;
        for (final next in <int>[
          if (x > 0) index - 1,
          if (x + 1 < sourceWidth) index + 1,
          if (y > 0) index - sourceWidth,
          if (y + 1 < sourceHeight) index + sourceWidth,
        ]) {
          if (remaining.remove(next)) queue.add(next);
        }
      }
      largest = math.max(largest, size);
    }
    return largest / pixels.length >= .65;
  }

  /// A deterministic cell-graph pass for illustrations, line art and photos.
  /// Per-cell majority sampling alone can alternate between two near-equivalent
  /// regions. This bounded ICM pass considers the source-area cost and a small
  /// four-neighbor disagreement cost; the pairwise weight falls to zero at a
  /// strong source edge. High-contrast eyes, outlines and other real details
  /// therefore stay sharp while flat/low-gradient areas settle into coherent
  /// color regions. It only chooses region labels already supported by the
  /// local cells; it does not invent colors or add a user-facing mode.
  static void _regularizeGridRegions({
    required List<BeadColor?> output,
    required List<int> selectedRoots,
    required List<int> sourceRoots,
    required List<Map<int, int>> cellCounts,
    required List<int> opaqueCounts,
    required List<BeadColor> regionColors,
    required List<_Lab> regionLabs,
    required List<bool> protectedCells,
    required int width,
    required int height,
  }) {
    const pairwiseStrength = 4.0;
    const edgeFalloffDeltaE = 24.0;
    const maxSweeps = 4;
    if (width < 3 || height < 3) return;

    final regionCount = regionLabs.length;
    final distances = List<List<double>>.generate(regionCount, (first) {
      return List<double>.generate(regionCount, (second) {
        return math.sqrt(
          _distanceSquared(regionLabs[first], regionLabs[second]),
        );
      }, growable: false);
    }, growable: false);
    final sourceMeans = List<_Lab?>.generate(width * height, (cell) {
      final total = opaqueCounts[cell];
      if (total == 0 || cellCounts[cell].isEmpty) return null;
      var sum = const _Lab(0, 0, 0);
      for (final entry in cellCounts[cell].entries) {
        sum = sum + regionLabs[entry.key] * entry.value;
      }
      return sum / total;
    }, growable: false);
    double edgeWeight(int first, int second) {
      final a = sourceMeans[first];
      final b = sourceMeans[second];
      if (a == null || b == null) return 0;
      return (1 - math.sqrt(_distanceSquared(a, b)) / edgeFalloffDeltaE).clamp(
        0.0,
        1.0,
      );
    }

    final horizontalWeights = List<double>.filled(height * (width - 1), 0);
    final verticalWeights = List<double>.filled((height - 1) * width, 0);
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        final cell = row * width + column;
        if (column + 1 < width) {
          horizontalWeights[row * (width - 1) + column] = edgeWeight(
            cell,
            cell + 1,
          );
        }
        if (row + 1 < height) {
          verticalWeights[row * width + column] = edgeWeight(
            cell,
            cell + width,
          );
        }
      }
    }

    final currentRoots = List<int>.of(selectedRoots);
    for (var sweep = 0; sweep < maxSweeps; sweep++) {
      var changed = false;
      for (var row = 0; row < height; row++) {
        for (var column = 0; column < width; column++) {
          final cell = row * width + column;
          final opaque = opaqueCounts[cell];
          if (protectedCells[cell] ||
              currentRoots[cell] < 0 ||
              selectedRoots[cell] != sourceRoots[cell]) {
            continue;
          }
          final neighbors = <(int, double)>[
            if (row > 0)
              (cell - width, verticalWeights[(row - 1) * width + column]),
            if (row + 1 < height)
              (cell + width, verticalWeights[row * width + column]),
            if (column > 0)
              (cell - 1, horizontalWeights[row * (width - 1) + column - 1]),
            if (column + 1 < width)
              (cell + 1, horizontalWeights[row * (width - 1) + column]),
          ];
          final candidates = <int>{
            currentRoots[cell],
            ...cellCounts[cell].keys,
          };
          for (final neighbor in neighbors) {
            final root = currentRoots[neighbor.$1];
            if (root >= 0) candidates.add(root);
          }
          var best = currentRoots[cell];
          var bestCost = double.infinity;
          for (final candidate in candidates) {
            var dataCost = 0.0;
            for (final evidence in cellCounts[cell].entries) {
              dataCost +=
                  evidence.value * distances[evidence.key][candidate] / opaque;
            }
            var boundaryCost = 0.0;
            for (final neighbor in neighbors) {
              final neighborRoot = currentRoots[neighbor.$1];
              if (neighborRoot < 0 ||
                  regionColors[candidate].code ==
                      regionColors[neighborRoot].code) {
                continue;
              }
              boundaryCost += pairwiseStrength * neighbor.$2;
            }
            final cost = dataCost + boundaryCost;
            if (cost < bestCost - 1e-9) {
              bestCost = cost;
              best = candidate;
            }
          }
          if (best != currentRoots[cell]) {
            currentRoots[cell] = best;
            changed = true;
          }
        }
      }
      if (!changed) break;
    }
    for (var cell = 0; cell < output.length; cell++) {
      final root = currentRoots[cell];
      if (root < 0 || output[cell] == null) continue;
      // Keep selectedRoots as pre-regularization evidence for island cleanup.
      output[cell] = regionColors[root];
    }
  }

  // Seed with the most frequent source bin, then prioritize colors which
  // represent real area and are poorly explained by the current palette.
  // This avoids spending median-cut boxes on subtle shades of the same fill.
  static List<_Lab> _subjectCenters(
    List<_Point> points,
    int budget, {
    List<_Point> protectedSeeds = const <_Point>[],
  }) {
    final centers = [points.reduce((a, b) => a.weight >= b.weight ? a : b).lab];
    for (final seed in protectedSeeds) {
      if (centers.length >= budget) break;
      if (centers.every((center) => _distanceSquared(center, seed.lab) > .01)) {
        centers.add(seed.lab);
      }
    }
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

  /// Reserves a few palette centers for compact, high-contrast minority modes
  /// demonstrated inside real grid cells. This happens before palette
  /// reduction, so a small nose/cheek/inner-ear color is not irreversibly
  /// swallowed by the global color budget. Connectedness, coverage and Lab
  /// contrast are generic; no color name or image location is privileged.
  static List<_Point> _compactSourceModeSeeds({
    required List<_Point> points,
    required img.Image source,
    required int width,
    required int height,
    required int samplesPerCell,
    required int budget,
  }) {
    if (budget < 2) return const <_Point>[];
    final byKey = <int, _Point>{for (final point in points) point.key: point};
    final candidates = <int, double>{};
    final reusable = source.getPixel(0, 0);
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        final counts = <int, int>{};
        final cellKeys = List<int>.filled(samplesPerCell * samplesPerCell, -1);
        var opaque = 0;
        for (var dy = 0; dy < samplesPerCell; dy++) {
          for (var dx = 0; dx < samplesPerCell; dx++) {
            final x = column * samplesPerCell + dx;
            final y = row * samplesPerCell + dy;
            final pixel = source.getPixel(x, y, reusable);
            if (pixel.a.toInt() <= 1) continue;
            final key =
                ((pixel.r.toInt() >> 3) << 10) |
                ((pixel.g.toInt() >> 3) << 5) |
                (pixel.b.toInt() >> 3);
            cellKeys[dy * samplesPerCell + dx] = key;
            counts.update(key, (value) => value + 1, ifAbsent: () => 1);
            opaque++;
          }
        }
        if (opaque < 4 || counts.length < 2) continue;
        final dominant = counts.entries.reduce(
          (first, second) => first.value >= second.value ? first : second,
        );
        final dominantPoint = byKey[dominant.key];
        if (dominantPoint == null) continue;
        for (final entry in counts.entries) {
          if (entry.key == dominant.key) continue;
          final share = entry.value / opaque;
          if (share < .10 || share > .45) continue;
          final point = byKey[entry.key];
          if (point == null) continue;
          final contrast = math.sqrt(
            _distanceSquared(point.lab, dominantPoint.lab),
          );
          if (contrast < 20) continue;

          final remaining = <int>{
            for (var index = 0; index < cellKeys.length; index++)
              if (cellKeys[index] == entry.key) index,
          };
          if (remaining.length < 2) continue;
          var largest = 0;
          while (remaining.isNotEmpty) {
            final start = remaining.first;
            remaining.remove(start);
            final queue = <int>[start];
            for (var cursor = 0; cursor < queue.length; cursor++) {
              final index = queue[cursor];
              final x = index % samplesPerCell;
              final y = index ~/ samplesPerCell;
              for (final next in <int>[
                if (x > 0) index - 1,
                if (x + 1 < samplesPerCell) index + 1,
                if (y > 0) index - samplesPerCell,
                if (y + 1 < samplesPerCell) index + samplesPerCell,
              ]) {
                if (remaining.remove(next)) queue.add(next);
              }
            }
            largest = math.max(largest, queue.length);
          }
          if (largest < math.max(2, (entry.value * .65).ceil())) continue;
          final score = contrast * share;
          candidates.update(
            entry.key,
            (existing) => math.max(existing, score),
            ifAbsent: () => score,
          );
        }
      }
    }
    final ordered = candidates.entries.toList()
      ..sort((first, second) {
        final score = second.value.compareTo(first.value);
        return score != 0 ? score : first.key.compareTo(second.key);
      });
    final seedLimit = math.max(1, math.min(8, budget ~/ 4));
    return ordered
        .take(seedLimit)
        .map((entry) => byKey[entry.key]!)
        .toList(growable: false);
  }

  static Set<int> _repeatedCompactRegionRoots({
    required List<int> pixelRegions,
    required List<int> regionWeights,
    required List<_Lab> regionLabs,
    required int cellArea,
    required int width,
    required int height,
  }) {
    if (pixelRegions.isEmpty || regionWeights.length < 2) return const <int>{};
    final total = pixelRegions.where((region) => region >= 0).length;
    if (total == 0) return const <int>{};
    if (width * height != pixelRegions.length) return const <int>{};
    final visited = Uint8List(pixelRegions.length);
    final queue = Int32List(pixelRegions.length);
    final compactComponents = List<int>.filled(regionWeights.length, 0);
    final compactMaximum = math.max(2, (cellArea * .45).floor());
    for (var start = 0; start < pixelRegions.length; start++) {
      final region = pixelRegions[start];
      if (region < 0 || visited[start] != 0) continue;
      var read = 0;
      var write = 0;
      queue[write++] = start;
      visited[start] = 1;
      while (read < write) {
        final index = queue[read++];
        final x = index % width;
        final y = index ~/ width;
        for (final next in <int>[
          if (x > 0) index - 1,
          if (x + 1 < width) index + 1,
          if (y > 0) index - width,
          if (y + 1 < height) index + width,
        ]) {
          if (visited[next] != 0 || pixelRegions[next] != region) continue;
          visited[next] = 1;
          queue[write++] = next;
        }
      }
      if (write >= 2 && write <= compactMaximum) {
        compactComponents[region]++;
      }
    }
    final dominant = List<int>.generate(regionWeights.length, (index) => index)
      ..sort(
        (first, second) =>
            regionWeights[second].compareTo(regionWeights[first]),
      );
    final dominantRegion = dominant.first;
    return <int>{
      for (var region = 0; region < regionWeights.length; region++)
        if (region != dominantRegion &&
            compactComponents[region] >= 4 &&
            regionWeights[region] <= total * .35 &&
            math.sqrt(
                  _distanceSquared(
                    regionLabs[region],
                    regionLabs[dominantRegion],
                  ),
                ) >=
                20)
          region,
    };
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

  /// Retains compact, high-contrast minority clusters inside a cell. Unlike
  /// broad detail masks, this requires a contiguous source cluster occupying
  /// 10–45% of one cell and a clear CIE76 contrast. Diffuse texture and
  /// compression noise therefore remain governed by the dominant region.
  static void _preserveCompactHighContrastDetails({
    required List<BeadColor?> output,
    required List<int> selectedRoots,
    required List<bool> protectedCells,
    required List<Map<int, int>> counts,
    required List<int> opaqueCounts,
    required List<int> pixelRegions,
    required List<BeadColor> regionColors,
    required List<_Lab> mergedLabs,
    required List<int> parent,
    required int width,
    required int height,
    required int sourceWidth,
    required int sourceHeight,
    required int phaseX,
    required int phaseY,
    required int samplesPerCell,
  }) {
    const minShare = .10;
    const maxShare = .45;
    const minContrast = 19.0;
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        final cell = row * width + column;
        final total = opaqueCounts[cell];
        if (total == 0 || counts[cell].length < 2) continue;
        final dominant = counts[cell].entries.reduce(
          (a, b) => a.value >= b.value ? a : b,
        );
        final x0 = math.max(0, column * samplesPerCell - phaseX);
        final x1 = math.min(
          sourceWidth - 1,
          (column + 1) * samplesPerCell - phaseX - 1,
        );
        final y0 = math.max(0, row * samplesPerCell - phaseY);
        final y1 = math.min(
          sourceHeight - 1,
          (row + 1) * samplesPerCell - phaseY - 1,
        );
        final localWidth = x1 - x0 + 1;
        final localHeight = y1 - y0 + 1;
        if (localWidth <= 0 || localHeight <= 0) continue;
        var selectedRoot = -1;
        var selectedShare = 0.0;
        for (final candidate in counts[cell].entries) {
          if (candidate.key == dominant.key) continue;
          final share = candidate.value / total;
          if (share < minShare || share > maxShare) continue;
          final contrast = math.sqrt(
            _distanceSquared(
              mergedLabs[candidate.key],
              mergedLabs[dominant.key],
            ),
          );
          if (contrast < minContrast) continue;
          final local = Uint8List(localWidth * localHeight);
          var localCount = 0;
          for (var y = 0; y < localHeight; y++) {
            for (var x = 0; x < localWidth; x++) {
              final sourceIndex = (y0 + y) * sourceWidth + x0 + x;
              final rawRegion = pixelRegions[sourceIndex];
              if (rawRegion < 0 || _find(parent, rawRegion) != candidate.key) {
                continue;
              }
              local[y * localWidth + x] = 1;
              localCount++;
            }
          }
          final largestComponent = _largestLocalComponent(
            local,
            localWidth,
            localHeight,
          );
          if (largestComponent < math.max(2, (localCount * .65).ceil())) {
            continue;
          }
          if (share > selectedShare) {
            selectedShare = share;
            selectedRoot = candidate.key;
          }
        }
        if (selectedRoot >= 0 && output[cell] != null) {
          selectedRoots[cell] = selectedRoot;
          output[cell] = regionColors[selectedRoot];
          protectedCells[cell] = true;
        }
      }
    }
  }

  static int _largestLocalComponent(List<int> mask, int width, int height) {
    final visited = Uint8List(mask.length);
    final queue = Int32List(mask.length);
    var largest = 0;
    for (var start = 0; start < mask.length; start++) {
      if (mask[start] == 0 || visited[start] != 0) continue;
      var read = 0;
      var write = 0;
      queue[write++] = start;
      visited[start] = 1;
      while (read < write) {
        final index = queue[read++];
        final x = index % width;
        final y = index ~/ width;
        for (final next in <int>[
          if (x > 0) index - 1,
          if (x + 1 < width) index + 1,
          if (y > 0) index - width,
          if (y + 1 < height) index + width,
        ]) {
          if (mask[next] == 0 || visited[next] != 0) continue;
          visited[next] = 1;
          queue[write++] = next;
        }
      }
      largest = math.max(largest, write);
    }
    return largest;
  }

  static void _preserveSupportedContours(
    List<BeadColor?> output,
    List<int> selectedRoots,
    List<Map<int, int>> counts,
    List<int> opaqueCounts,
    List<BeadColor> regionColors,
    List<int> parent,
    List<bool> protectedCells,
    List<int> pixelRegions,
    int sourceWidth,
    int sourceHeight,
    int phaseX,
    int phaseY,
    int samplesPerCell,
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
        final dominant = dominantLab[cell]!;
        var bestCode = -1;
        var bestShare = 0.0;
        for (final entry in counts[cell].entries) {
          final share = entry.value / opaqueCounts[cell];
          // The pass is for a narrow supported stroke, not for repainting a
          // whole dark patch (hair, shadow, or a large feature) as an outline.
          if (share < minimumCoverage || share > .40) continue;
          final bead = regionColors[entry.key];
          final lab = _labRgb(bead.red, bead.green, bead.blue);
          final contrast = math.sqrt(_distanceSquared(lab, dominant));
          // A contour is a supported local mode that is perceptually distinct
          // and darker than the cell fill. Relative Lab lightness handles
          // antialiased charcoal/brown outlines without hard-coding an RGB
          // threshold or forcing the outline to pure black.
          if (contrast < 14 || dominant.l - lab.l < 9) continue;
          if (!_isNarrowSupportedMode(
            cell: cell,
            root: entry.key,
            pixelRegions: pixelRegions,
            parent: parent,
            width: width,
            sourceWidth: sourceWidth,
            sourceHeight: sourceHeight,
            phaseX: phaseX,
            phaseY: phaseY,
            samplesPerCell: samplesPerCell,
          )) {
            continue;
          }
          var supported = false;
          for (final next in <int>[
            if (row > 0) cell - width,
            if (row + 1 < height) cell + width,
            if (column > 0) cell - 1,
            if (column + 1 < width) cell + 1,
            if (row > 0 && column > 0) cell - width - 1,
            if (row > 0 && column + 1 < width) cell - width + 1,
            if (row + 1 < height && column > 0) cell + width - 1,
            if (row + 1 < height && column + 1 < width) cell + width + 1,
          ]) {
            if (counts[next].containsKey(entry.key) &&
                counts[next][entry.key]! / math.max(1, opaqueCounts[next]) >=
                    minimumCoverage * .65) {
              supported = true;
              break;
            }
          }
          if (supported && share > bestShare) {
            bestShare = share;
            bestCode = entry.key;
          }
        }
        if (bestCode >= 0) {
          selectedRoots[cell] = bestCode;
          output[cell] = regionColors[bestCode];
          // Lock source-supported contour cells through spatial voting and
          // the final isolated-color cleanup. No locks are inferred from an
          // image name, fixed color, or screen coordinate.
          protectedCells[cell] = true;
        }
      }
    }
  }

  /// Rejects broad shadow/color patches: a protected contour mode must be a
  /// narrow connected source trace inside its cell, in addition to being
  /// darker and supported across a neighboring cell.
  static bool _isNarrowSupportedMode({
    required int cell,
    required int root,
    required List<int> pixelRegions,
    required List<int> parent,
    required int width,
    required int sourceWidth,
    required int sourceHeight,
    required int phaseX,
    required int phaseY,
    required int samplesPerCell,
  }) {
    final row = cell ~/ width;
    final column = cell % width;
    final x0 = (column * samplesPerCell - phaseX).clamp(0, sourceWidth);
    final x1 = ((column + 1) * samplesPerCell - phaseX).clamp(0, sourceWidth);
    final y0 = (row * samplesPerCell - phaseY).clamp(0, sourceHeight);
    final y1 = ((row + 1) * samplesPerCell - phaseY).clamp(0, sourceHeight);
    var minX = sourceWidth;
    var maxX = -1;
    var minY = sourceHeight;
    var maxY = -1;
    // Test both diagonal projections too. A one-sample diagonal has a
    // square axis-aligned box but a thin span perpendicular to the stroke.
    var minSum = sourceWidth + sourceHeight, maxSum = -1;
    var minDiff = sourceWidth, maxDiff = -sourceHeight;
    var hits = 0;
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        final region = pixelRegions[y * sourceWidth + x];
        if (region < 0 || _find(parent, region) != root) continue;
        minX = math.min(minX, x);
        maxX = math.max(maxX, x);
        minY = math.min(minY, y);
        maxY = math.max(maxY, y);
        minSum = math.min(minSum, x + y);
        maxSum = math.max(maxSum, x + y);
        minDiff = math.min(minDiff, x - y);
        maxDiff = math.max(maxDiff, x - y);
        hits++;
      }
    }
    if (maxX < minX || maxY < minY) return false;
    final spanX = maxX - minX + 1;
    final spanY = maxY - minY + 1;
    if (math.max(spanX, spanY) >= 2 * math.min(spanX, spanY)) return true;
    final along = maxSum - minSum + 1, across = maxDiff - minDiff + 1;
    return hits >= math.max(spanX, spanY) &&
        math.max(along, across) >= 2 * math.min(along, across);
  }

  static BeadColor nearestMard(int r, int g, int b, List<BeadColor> palette) =>
      _nearestBead(_labRgb(r, g, b), palette);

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
    final maxBlock = math.min(24, math.min(source.width, source.height) ~/ 6);
    var bestScore = 0.0;
    int? bestBlock;
    final horizontal = List<double>.filled(
      math.max(0, (source.width - 1) * source.height),
      0,
    );
    final vertical = List<double>.filled(
      math.max(0, source.width * (source.height - 1)),
      0,
    );
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        final pixel = source.getPixel(x, y);
        if (x + 1 < source.width) {
          final next = source.getPixel(x + 1, y);
          horizontal[y * (source.width - 1) + x] = _deltaRgb(
            pixel.r.toInt(),
            pixel.g.toInt(),
            pixel.b.toInt(),
            next.r.toInt(),
            next.g.toInt(),
            next.b.toInt(),
          );
        }
        if (y + 1 < source.height) {
          final next = source.getPixel(x, y + 1);
          vertical[y * source.width + x] = _deltaRgb(
            pixel.r.toInt(),
            pixel.g.toInt(),
            pixel.b.toInt(),
            next.r.toInt(),
            next.g.toInt(),
            next.b.toInt(),
          );
        }
      }
    }
    for (var block = 2; block <= maxBlock; block++) {
      final phaseStep = math.max(1, block ~/ 6);
      for (var offsetY = 0; offsetY < block; offsetY += phaseStep) {
        for (var offsetX = 0; offsetX < block; offsetX += phaseStep) {
          var boundaryEnergy = 0.0;
          var boundaryPairs = 0;
          var interiorEnergy = 0.0;
          var interiorPairs = 0;
          for (var y = 0; y < source.height; y++) {
            for (var x = 0; x + 1 < source.width; x++) {
              final value = horizontal[y * (source.width - 1) + x];
              if ((x + 1 - offsetX) % block == 0) {
                boundaryEnergy += value;
                boundaryPairs++;
              } else {
                interiorEnergy += value;
                interiorPairs++;
              }
            }
          }
          for (var y = 0; y + 1 < source.height; y++) {
            for (var x = 0; x < source.width; x++) {
              final value = vertical[y * source.width + x];
              if ((y + 1 - offsetY) % block == 0) {
                boundaryEnergy += value;
                boundaryPairs++;
              } else {
                interiorEnergy += value;
                interiorPairs++;
              }
            }
          }
          if (boundaryPairs == 0 || interiorPairs == 0) {
            continue;
          }
          final boundaryMean = boundaryEnergy / boundaryPairs;
          final interiorMean = interiorEnergy / interiorPairs;
          final edgeAlignment =
              ((boundaryMean - interiorMean) / math.max(18.0, boundaryMean))
                  .clamp(0.0, 1.0);
          // The aligned edge signal is intentionally independent of palette
          // cardinality: JPEG noise may add colors, but it does not move the
          // repeated block boundaries.
          final score = edgeAlignment;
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

class _PixelCellSample {
  const _PixelCellSample(
    this.lab,
    this.opaqueCount,
    this.dominantShare, {
    this.minorityLab,
    this.minorityShare = 0,
  });

  final _Lab lab;
  final int opaqueCount;
  final double dominantShare;
  final _Lab? minorityLab;
  final double minorityShare;
}

class _PixelGridSample {
  const _PixelGridSample(this.cells, this.score);

  final List<_PixelCellSample?> cells;
  final double score;
}

class _PixelCluster {
  _PixelCluster(this.lab, this.weight);

  _Lab lab;
  int weight;

  void add(_Lab value, int count) {
    final total = weight + count;
    lab = (lab * weight + value * count) / total;
    weight = total;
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
