import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'bead_color.dart';
import 'color_merge_strength.dart';
import 'pattern_sheet.dart';

/// Local image-to-grid conversion using full-coverage perceptual sampling,
/// deterministic Lab palette clustering, and spatially coherent quantization.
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
    final sampleLabCache = <int, _Lab>{};
    final labs = colors
        .map(
          (color) => _labForRgbValues(
            color.red,
            color.green,
            color.blue,
            sampleLabCache,
          ),
        )
        .toList(growable: false);
    final pixelArt = _detectPixelArt(source, size);
    // Pixel art keeps the exact source-grid alignment path. Other images are
    // reduced to a small, grid-relative working raster and Lab bilateral
    // smoothed before any per-cell histogram is measured.
    final samplingSource = pixelArt == null
        ? _edgePreservingSmooth(source, size)
        : source;
    final regions = pixelArt == null
        ? _sampleSmoothedRegionsPreservingDetails(
            source,
            samplingSource,
            size,
            sampleLabCache,
          )
        : pixelArt.sample(source, size);

    final sourceLabs = regions
        .map(
          (region) =>
              region == null ? null : _labForRgb(region, sampleLabCache),
        )
        .toList(growable: false);
    final detailLabs = regions
        .map((region) {
          final median = region?.cellMedian ?? region;
          return median == null ? null : _labForRgb(median, sampleLabCache);
        })
        .toList(growable: false);
    final protectedDetails = regions
        .map((region) => region?.protectDetail ?? false)
        .toList(growable: false);
    final lockedTargets = _detectLockedDetails(
      regions,
      sourceLabs,
      labs,
      size: size,
      maxColors: maxColors,
      labCache: sampleLabCache,
    );
    final uniformCells = regions
        .map((region) => pixelArt != null || (region?.homogeneity ?? 0) >= .82)
        .toList(growable: false);
    // A coherent surround can also identify details already occupying a
    // whole cell, regardless of whether the source has a pixel-art grid.
    final spatialProtectedDetails = _protectLocalDetails(
      sourceLabs,
      detailLabs,
      size,
      List<bool>.generate(
        protectedDetails.length,
        (index) => protectedDetails[index] || lockedTargets[index] != null,
        growable: false,
      ),
      uniformCells,
    );
    final protectedDetailTargets = List<int?>.generate(
      sourceLabs.length,
      (index) => spatialProtectedDetails[index] && sourceLabs[index] != null
          ? lockedTargets[index] ??
                (protectedDetails[index]
                    ? _nearest(sourceLabs[index]!, labs)
                    : _detailPaletteTarget(
                        index,
                        sourceLabs: detailLabs,
                        paletteLabs: labs,
                        size: size,
                        strength: mergeStrength,
                      ))
          : null,
      growable: false,
    );
    final retained = _clusterPalette(
      sourceLabs,
      detailLabs: detailLabs,
      size: size,
      paletteLabs: labs,
      maxColors: maxColors,
      protectedDetails: spatialProtectedDetails,
      sampledDetails: protectedDetails,
      lockedTargets: lockedTargets,
      strength: mergeStrength,
    );
    if (retained.isEmpty) {
      return PatternSheet(
        size: size,
        cells: List.unmodifiable(List<BeadColor?>.filled(size * size, null)),
        palette: const [],
      );
    }
    final retainedColors = retained
        .map((i) => colors[i])
        .toList(growable: false);
    final retainedLabs = retained.map((i) => labs[i]).toList(growable: false);
    final retainedIndexes = <int, int>{
      for (var index = 0; index < retained.length; index++)
        retained[index]: index,
    };
    final retainedDetailTargets = protectedDetailTargets
        .map((target) => target == null ? null : retainedIndexes[target])
        .toList();
    final matched = <int?>[];
    final retainedNearestCache = <_Lab, int>{};
    for (var index = 0; index < sourceLabs.length; index++) {
      final sourceLab = sourceLabs[index];
      final protectedTarget = protectedDetailTargets[index];
      matched.add(
        sourceLab == null
            ? null
            : protectedTarget != null &&
                  retainedIndexes[protectedTarget] != null
            ? retainedIndexes[protectedTarget]
            : _nearestCached(sourceLab, retainedLabs, retainedNearestCache),
      );
    }
    for (var index = 0; index < sourceLabs.length; index++) {
      if (!spatialProtectedDetails[index] ||
          retainedDetailTargets[index] != null ||
          sourceLabs[index] == null) {
        continue;
      }
      final row = index ~/ size;
      final column = index % size;
      final surrounding = _mode(
        _fourNeighbourValues(matched, row, column, size),
      );
      if (surrounding == null) continue;
      final detailLab = detailLabs[index] ?? sourceLabs[index]!;
      var closestDistance = _deltaE(detailLab, retainedLabs[surrounding]);
      final maxDistance = closestDistance + mergeStrength.deltaE * 1.5;
      var target = surrounding;
      for (var candidate = 0; candidate < retainedLabs.length; candidate++) {
        if (candidate == surrounding) continue;
        final distance = _deltaE(detailLab, retainedLabs[candidate]);
        if (distance <= maxDistance && distance < closestDistance) {
          target = candidate;
          closestDistance = distance;
        }
      }
      if (target != surrounding) retainedDetailTargets[index] = target;
    }
    var cleaned = matched;
    if (pixelArt != null) {
      cleaned = _removePixelArtNoise(
        cleaned,
        size: size,
        labs: retainedLabs,
        protectedDetails: spatialProtectedDetails,
        noiseDeltaE: mergeStrength.backgroundDeltaE,
      );
    }
    cleaned = _removeBackgroundNoise(
      cleaned,
      size: size,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: spatialProtectedDetails,
    );
    cleaned = _removeIsolatedCloseColors(
      cleaned,
      size: size,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: spatialProtectedDetails,
    );
    cleaned = _mergePaletteColors(
      cleaned,
      size: size,
      colors: retainedColors,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: spatialProtectedDetails,
    );
    if (pixelArt == null) {
      cleaned = _spatialOptimize(
        cleaned,
        sourceLabs: sourceLabs,
        paletteLabs: retainedLabs,
        protectedDetails: spatialProtectedDetails,
        protectedTargets: retainedDetailTargets,
        size: size,
        strength: mergeStrength,
      );
    }
    cleaned = _fillSupportedSingleCellGaps(
      cleaned,
      sourceLabs: sourceLabs,
      paletteLabs: retainedLabs,
      protectedDetails: spatialProtectedDetails,
      size: size,
    );
    // Re-apply the existing conservative cleanup after the global update so
    // unary source-color costs cannot restore background/compression specks.
    if (pixelArt != null) {
      cleaned = _removePixelArtNoise(
        cleaned,
        size: size,
        labs: retainedLabs,
        protectedDetails: spatialProtectedDetails,
        noiseDeltaE: mergeStrength.backgroundDeltaE,
      );
    }
    cleaned = _removeBackgroundNoise(
      cleaned,
      size: size,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: spatialProtectedDetails,
    );
    cleaned = _removeIsolatedCloseColors(
      cleaned,
      size: size,
      labs: retainedLabs,
      strength: mergeStrength,
      protectedDetails: spatialProtectedDetails,
    );
    cleaned = _mergeRareColors(
      cleaned,
      paletteLabs: retainedLabs,
      protectedDetails: spatialProtectedDetails,
      strength: mergeStrength,
    );
    cleaned = _removeSmallComponents(
      cleaned,
      sourceLabs: sourceLabs,
      paletteLabs: retainedLabs,
      protectedDetails: spatialProtectedDetails,
      size: size,
      strength: mergeStrength,
    );
    return PatternSheet(
      size: size,
      cells: List.unmodifiable(
        cleaned.map((index) => index == null ? null : retainedColors[index]),
      ),
      palette: List.unmodifiable(
        <int>{for (final index in cleaned) ?index}
            .map((index) => retainedColors[index]),
      ),
    );
  }

  /// Edge-preserving Lab smoothing on a bounded raster. The filter footprint
  /// scales with one-half of a target cell, so high-resolution photos do not
  /// incur work proportional to the original image dimensions. Strong Lab
  /// edges receive exponentially lower weights. Alpha is retained and
  /// transparent pixels do not contribute to neighbouring samples.
  static img.Image _edgePreservingSmooth(img.Image source, int gridSize) {
    if (gridSize < 16) return source;
    final maxDimension = gridSize * 3;
    final longest = math.max(source.width, source.height);
    final working = longest > maxDimension
        ? img.copyResize(
            source,
            width: (source.width * maxDimension / longest)
                .round()
                .clamp(1, maxDimension)
                .toInt(),
            height: (source.height * maxDimension / longest)
                .round()
                .clamp(1, maxDimension)
                .toInt(),
            interpolation: img.Interpolation.linear,
          )
        : source;
    final count = working.width * working.height;
    final sourceLabs = List<_Lab?>.filled(count, null);
    final alphas = Uint8List(count);
    for (var y = 0; y < working.height; y++) {
      for (var x = 0; x < working.width; x++) {
        final index = y * working.width + x;
        final pixel = working.getPixel(x, y);
        final alpha = pixel.a.toInt().clamp(0, 255);
        alphas[index] = alpha;
        if (alpha == 0) continue;
        sourceLabs[index] = _toLab(
          pixel.r.toInt(),
          pixel.g.toInt(),
          pixel.b.toInt(),
        );
      }
    }
    final cellScale = math.min(
      working.width / gridSize,
      working.height / gridSize,
    );
    final radius = (cellScale * .55).round().clamp(1, 4).toInt();
    final sigmaSpace = math.max(1.0, radius * .75);
    // A narrower range suppresses compression variation within a region but
    // keeps close, intentional boundaries (e.g. cream foreground against a
    // warm background) from bleeding into their neighbours.
    const sigmaColor = 10.0;
    final spatialWeights = <(int, int, double)>[];
    for (var dy = -radius; dy <= radius; dy++) {
      for (var dx = -radius; dx <= radius; dx++) {
        final distanceSquared = dx * dx + dy * dy;
        if (distanceSquared > radius * radius) continue;
        spatialWeights.add((
          dx,
          dy,
          math.exp(-distanceSquared / (2 * sigmaSpace * sigmaSpace)),
        ));
      }
    }

    final smoothed = img.Image(
      width: working.width,
      height: working.height,
      numChannels: 4,
    );
    for (var y = 0; y < working.height; y++) {
      for (var x = 0; x < working.width; x++) {
        final index = y * working.width + x;
        final center = sourceLabs[index];
        final alpha = alphas[index];
        if (center == null || alpha == 0) {
          smoothed.setPixelRgba(x, y, 255, 255, 255, 0);
          continue;
        }
        var totalWeight = 0.0;
        var lightness = 0.0;
        var a = 0.0;
        var b = 0.0;
        for (final (dx, dy, spatialWeight) in spatialWeights) {
          final nx = x + dx;
          final ny = y + dy;
          if (nx < 0 || nx >= working.width || ny < 0 || ny >= working.height) {
            continue;
          }
          final neighbour = sourceLabs[ny * working.width + nx];
          if (neighbour == null) continue;
          final distanceSquared = _deltaESquared(center, neighbour);
          final colorWeight = math.exp(
            -distanceSquared / (2 * sigmaColor * sigmaColor),
          );
          final weight = spatialWeight * colorWeight;
          totalWeight += weight;
          lightness += neighbour.l * weight;
          a += neighbour.a * weight;
          b += neighbour.b * weight;
        }
        final filteredLab = totalWeight <= 0
            ? center
            : _Lab(lightness / totalWeight, a / totalWeight, b / totalWeight);
        final rgb = _fromLab(filteredLab);
        smoothed.setPixelRgba(x, y, rgb.$1, rgb.$2, rgb.$3, alpha);
      }
    }
    return smoothed;
  }

  static List<_Rgb?> _sampleSmoothedRegionsPreservingDetails(
    img.Image original,
    img.Image smoothed,
    int size,
    Map<int, _Lab> labCache,
  ) {
    final smoothRegions = _sampleRegions(smoothed, size, labCache: labCache);
    final originalRegions = _sampleRegions(original, size, labCache: labCache);
    return List<_Rgb?>.generate(smoothRegions.length, (index) {
      final originalRegion = originalRegions[index];
      if (originalRegion == null) return smoothRegions[index];
      if (originalRegion.protectDetail || _isCompactRawDetail(originalRegion)) {
        return originalRegion.copyWith(protectDetail: true);
      }
      return smoothRegions[index]?.copyWith(
            secondaryMode: originalRegion.secondaryMode,
          ) ??
          originalRegion;
    }, growable: false);
  }

  /// Locks only compact, high-contrast secondary modes supported by a
  /// coherent surrounding grid. The 10–45% minority range, existing ΔE 24
  /// detail threshold, existing coherence/compactness floors, and four-cell
  /// neighborhood agreement make the decision independent of any sample or
  /// palette code. At most 2% of cells and half the requested palette budget
  /// can be reserved, whichever limit is smaller.
  static List<int?> _detectLockedDetails(
    List<_Rgb?> regions,
    List<_Lab?> sourceLabs,
    List<_Lab> paletteLabs, {
    required int size,
    required int maxColors,
    required Map<int, _Lab> labCache,
  }) {
    final candidates = <_LockedDetailCandidate>[];
    for (var index = 0; index < regions.length; index++) {
      final secondary = regions[index]?.secondaryMode;
      if (secondary == null ||
          secondary.share < .10 ||
          secondary.share > .45 ||
          secondary.contrast < _detailContrastDeltaE ||
          secondary.coherence < .45 ||
          secondary.compactness < .35 ||
          secondary.touchedEdges != 0) {
        continue;
      }
      final row = index ~/ size;
      final column = index % size;
      final neighbours = _fourNeighbourIndexes(row, column, size)
          .map((neighbour) => sourceLabs[neighbour])
          .whereType<_Lab>()
          .toList(growable: false);
      if (neighbours.length < 3) continue;
      final surround = _medoidLab(neighbours);
      final agreeing = neighbours
          .where((neighbour) => _deltaE(neighbour, surround) <= 10)
          .length;
      final secondaryLab = _labForRgb(secondary.color, labCache);
      final edgeContrast = _deltaE(secondaryLab, surround);
      if (agreeing < 3 || edgeContrast < _detailContrastDeltaE) continue;
      final target = _nearest(secondaryLab, paletteLabs);
      if (target == _nearest(surround, paletteLabs)) continue;
      final score =
          secondary.contrast *
          secondary.coherence *
          secondary.compactness *
          (1 - (secondary.share - .25).abs());
      candidates.add(_LockedDetailCandidate(index, target, score));
    }
    candidates.sort((first, second) {
      final byScore = second.score.compareTo(first.score);
      return byScore != 0 ? byScore : first.index.compareTo(second.index);
    });

    final cellLimit = math.min(
      (regions.length * .02).ceil(),
      math.max(1, maxColors ~/ 2),
    );
    final colorLimit = math.max(1, maxColors ~/ 2);
    final locked = List<int?>.filled(regions.length, null);
    final targetColors = <int>{};
    var lockedCount = 0;
    for (final candidate in candidates) {
      if (lockedCount >= cellLimit) break;
      if (!targetColors.contains(candidate.target) &&
          targetColors.length >= colorLimit) {
        continue;
      }
      locked[candidate.index] = candidate.target;
      targetColors.add(candidate.target);
      lockedCount++;
    }
    return locked;
  }

  static bool _isCompactRawDetail(_Rgb region) {
    final median = region.cellMedian;
    if (median == null || region.supportPixels < 3) return false;
    final contrast = _deltaE(
      _toLab(region.red, region.green, region.blue),
      _toLab(median.red, median.green, median.blue),
    );
    return contrast >= _detailContrastDeltaE &&
        region.homogeneity >= .12 &&
        region.homogeneity <= .32 &&
        region.compactness >= .45 &&
        region.coherence >= .50 &&
        region.touchedEdges <= 2;
  }

  static List<bool> _protectLocalDetails(
    List<_Lab?> sourceLabs,
    List<_Lab?> medianLabs,
    int size,
    List<bool> sampledDetails,
    List<bool> uniformCells,
  ) {
    final protected = List<bool>.from(sampledDetails);
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final index = row * size + column;
        final source = sourceLabs[index];
        final median = medianLabs[index];
        if (source == null || protected[index] || !uniformCells[index]) {
          continue;
        }
        final neighbours = _fourNeighbourIndexes(row, column, size)
            .map((neighbour) => sourceLabs[neighbour])
            .whereType<_Lab>()
            .toList(growable: false);
        if (neighbours.length < 3) continue;

        // Use the neighbouring Lab medoid, not a mean, so an adjacent feature
        // cannot pull the local surround toward itself.
        var medoid = neighbours.first;
        var bestTotal = double.infinity;
        for (final candidate in neighbours) {
          final total = neighbours.fold<double>(
            0,
            (sum, neighbour) => sum + _deltaE(candidate, neighbour),
          );
          if (total < bestTotal) {
            medoid = candidate;
            bestTotal = total;
          }
        }
        final agreeingNeighbours = neighbours
            .where((neighbour) => _deltaE(neighbour, medoid) <= 10)
            .length;
        final selectedContrast = _deltaE(source, medoid);
        final medianContrast = median == null ? 0.0 : _deltaE(median, medoid);
        if (agreeingNeighbours >= 3 &&
            (selectedContrast >= _detailContrastDeltaE ||
                medianContrast >= _detailContrastDeltaE)) {
          protected[index] = true;
        }
      }
    }
    return protected;
  }

  /// Deterministic farthest-first initialization followed by Lloyd iterations
  /// in CIE76 Lab. Cluster centers select the MARD representatives; usage
  /// frequency alone never decides which palette colors survive.
  static List<int> _clusterPalette(
    List<_Lab?> sourceLabs, {
    required List<_Lab?> detailLabs,
    required int size,
    required List<_Lab> paletteLabs,
    required int maxColors,
    required List<bool> protectedDetails,
    required List<bool> sampledDetails,
    required List<int?> lockedTargets,
    required ColorMergeStrength strength,
  }) {
    final points = sourceLabs.whereType<_Lab>().toList(growable: false);
    if (points.isEmpty) return const [];
    final clusterCount = math.min(
      math.min(maxColors, paletteLabs.length),
      points.length,
    );
    var meanL = 0.0;
    var meanA = 0.0;
    var meanB = 0.0;
    for (final point in points) {
      meanL += point.l;
      meanA += point.a;
      meanB += point.b;
    }
    final mean = _Lab(
      meanL / points.length,
      meanA / points.length,
      meanB / points.length,
    );
    final centers = <_Lab>[];
    final nearestSeedDistance = List<double>.filled(
      points.length,
      double.infinity,
    );
    final selectedSeeds = List<bool>.filled(points.length, false);
    while (centers.length < clusterCount) {
      var bestIndex = -1;
      var bestDistance = -1.0;
      for (var index = 0; index < points.length; index++) {
        if (selectedSeeds[index]) continue;
        final distance = centers.isEmpty
            ? _deltaESquared(points[index], mean)
            : nearestSeedDistance[index];
        if (distance > bestDistance) {
          bestDistance = distance;
          bestIndex = index;
        }
      }
      if (bestIndex < 0 || (centers.isNotEmpty && bestDistance < 1e-9)) break;
      selectedSeeds[bestIndex] = true;
      centers.add(points[bestIndex]);
      final seed = points[bestIndex];
      for (var index = 0; index < points.length; index++) {
        final distance = _deltaESquared(points[index], seed);
        if (distance < nearestSeedDistance[index]) {
          nearestSeedDistance[index] = distance;
        }
      }
    }

    List<int> assignments = List<int>.filled(points.length, -1);
    for (var iteration = 0; iteration < 16; iteration++) {
      final nextAssignments = List<int>.filled(points.length, 0);
      final sumL = List<double>.filled(centers.length, 0);
      final sumA = List<double>.filled(centers.length, 0);
      final sumB = List<double>.filled(centers.length, 0);
      final counts = List<int>.filled(centers.length, 0);
      for (var pointIndex = 0; pointIndex < points.length; pointIndex++) {
        final cluster = _nearest(points[pointIndex], centers);
        nextAssignments[pointIndex] = cluster;
        final point = points[pointIndex];
        sumL[cluster] += point.l;
        sumA[cluster] += point.a;
        sumB[cluster] += point.b;
        counts[cluster]++;
      }
      var changed = false;
      for (var point = 0; point < assignments.length; point++) {
        if (assignments[point] != nextAssignments[point]) {
          changed = true;
          break;
        }
      }
      assignments = nextAssignments;
      for (var cluster = 0; cluster < centers.length; cluster++) {
        if (counts[cluster] == 0) continue;
        centers[cluster] = _Lab(
          sumL[cluster] / counts[cluster],
          sumA[cluster] / counts[cluster],
          sumB[cluster] / counts[cluster],
        );
      }
      if (!changed) break;
    }

    final representatives = <int>{};
    for (final center in centers) {
      representatives.add(_nearest(center, paletteLabs));
    }

    // A small high-contrast feature must not disappear merely because its
    // MARD representative was absent from the first cluster representatives.
    // Keep the deterministic cluster result as the base, then replace the
    // least-covered non-detail representative only when the budget is full.
    final lockedPaletteTargets = lockedTargets.whereType<int>().toSet();
    final detailCounts = <int, int>{};
    final detailScores = <int, double>{};
    for (var index = 0; index < sourceLabs.length; index++) {
      final lockedTarget = lockedTargets[index];
      if (lockedTarget != null) {
        detailCounts.update(
          lockedTarget,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        detailScores.update(
          lockedTarget,
          (score) => score + 1e12,
          ifAbsent: () => 1e12,
        );
        continue;
      }
      final point = sampledDetails[index]
          ? sourceLabs[index]
          : detailLabs[index] ?? sourceLabs[index];
      if (point == null || !protectedDetails[index]) continue;
      final representative = sampledDetails[index]
          ? _nearest(point, paletteLabs)
          : _detailPaletteTarget(
              index,
              sourceLabs: detailLabs,
              paletteLabs: paletteLabs,
              size: size,
              strength: strength,
            );
      detailCounts.update(
        representative,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      final row = index ~/ size;
      final column = index % size;
      final neighbours = _fourNeighbourIndexes(
        row,
        column,
        size,
      ).map((neighbour) => sourceLabs[neighbour]).whereType<_Lab>().toList();
      final contrast = neighbours.isEmpty
          ? _detailContrastDeltaE
          : _deltaE(point, _medoidLab(neighbours));
      detailScores.update(
        representative,
        (score) => score + contrast * contrast,
        ifAbsent: () => contrast * contrast,
      );
    }
    final detailTargets = detailCounts.keys.toList()
      ..sort((a, b) {
        final byContrast = detailScores[b]!.compareTo(detailScores[a]!);
        if (byContrast != 0) return byContrast;
        final byCount = detailCounts[b]!.compareTo(detailCounts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    final coverage = <int, int>{for (final index in representatives) index: 0};
    for (final point in sourceLabs.whereType<_Lab>()) {
      final nearest = representatives
          .map(
            (candidate) =>
                (candidate, _deltaESquared(point, paletteLabs[candidate])),
          )
          .reduce((a, b) => a.$2 <= b.$2 ? a : b)
          .$1;
      coverage.update(nearest, (count) => count + 1, ifAbsent: () => 1);
    }
    // Reserve locked minority-mode representatives first. They may replace a
    // regular cluster representative, but never another locked color.
    for (final target in lockedPaletteTargets.toList()..sort()) {
      if (representatives.contains(target)) continue;
      if (representatives.length >= maxColors) {
        final removable = representatives
            .where((candidate) => !lockedPaletteTargets.contains(candidate))
            .toList();
        if (removable.isEmpty) continue;
        removable.sort((a, b) {
          final byCoverage = (coverage[a] ?? 0).compareTo(coverage[b] ?? 0);
          return byCoverage != 0 ? byCoverage : b.compareTo(a);
        });
        final removed = removable.first;
        representatives.remove(removed);
        coverage.remove(removed);
      }
      representatives.add(target);
      coverage[target] = 0;
    }
    for (final target in detailTargets) {
      if (representatives.contains(target)) continue;
      if (representatives.length < maxColors) {
        representatives.add(target);
        coverage[target] = 0;
        continue;
      }
      final removable = representatives
          .where((candidate) => !detailTargets.contains(candidate))
          .toList();
      if (removable.isEmpty) break;
      removable.sort((a, b) {
        final byCoverage = (coverage[a] ?? 0).compareTo(coverage[b] ?? 0);
        return byCoverage != 0 ? byCoverage : b.compareTo(a);
      });
      final removed = removable.first;
      representatives.remove(removed);
      coverage.remove(removed);
      representatives.add(target);
      coverage[target] = 0;
    }
    return representatives.toList(growable: false);
  }

  static int _detailPaletteTarget(
    int index, {
    required List<_Lab?> sourceLabs,
    required List<_Lab> paletteLabs,
    required int size,
    required ColorMergeStrength strength,
  }) {
    final source = sourceLabs[index]!;
    final nearest = _nearest(source, paletteLabs);
    final neighbours = _fourNeighbourIndexes(index ~/ size, index % size, size)
        .map((neighbour) => sourceLabs[neighbour])
        .whereType<_Lab>()
        .toList(growable: false);
    if (neighbours.length < 3) return nearest;

    final medoid = _medoidLab(neighbours);
    final agreeing = neighbours
        .where((neighbour) => _deltaE(neighbour, medoid) <= 10)
        .length;
    if (agreeing < 3 || _deltaE(source, medoid) < _detailContrastDeltaE) {
      return nearest;
    }

    final surrounding = _nearest(medoid, paletteLabs);
    if (nearest != surrounding) return nearest;

    var target = nearest;
    final maxDistance =
        _deltaE(source, paletteLabs[nearest]) + strength.deltaE * 1.5;
    var bestDistance = maxDistance;
    for (var candidate = 0; candidate < paletteLabs.length; candidate++) {
      if (_deltaE(paletteLabs[candidate], paletteLabs[surrounding]) <
          strength.deltaE * .75) {
        continue;
      }
      final distance = _deltaE(source, paletteLabs[candidate]);
      if (distance <= maxDistance && distance < bestDistance) {
        target = candidate;
        bestDistance = distance;
      }
    }
    return target;
  }

  /// Iterated conditional modes over a Potts energy: a CIE76 unary term plus
  /// a strength-scaled four-neighbour label disagreement penalty. Edges with
  /// strong source-image Lab contrast receive less penalty; detail cells and
  /// their incident edges are exempt so true small features remain untouched.
  static List<int?> _spatialOptimize(
    List<int?> cells, {
    required List<_Lab?> sourceLabs,
    required List<_Lab> paletteLabs,
    required List<bool> protectedDetails,
    required List<int?> protectedTargets,
    required int size,
    required ColorMergeStrength strength,
  }) {
    final result = List<int?>.from(cells);
    final penalty = strength.spatialPenalty;
    final candidateLimit = math.min(6, paletteLabs.length);
    final unaryCosts = List<Float64List?>.filled(result.length, null);
    final unaryCandidates = Int16List(result.length * candidateLimit)
      ..fillRange(0, result.length * candidateLimit, -1);
    for (var index = 0; index < result.length; index++) {
      final original = sourceLabs[index];
      if (original == null) continue;
      final costs = Float64List(paletteLabs.length);
      for (var candidate = 0; candidate < paletteLabs.length; candidate++) {
        costs[candidate] = _deltaE(original, paletteLabs[candidate]);
      }
      unaryCosts[index] = costs;
      final offset = index * candidateLimit;
      for (var candidate = 0; candidate < paletteLabs.length; candidate++) {
        var position = candidateLimit;
        for (var slot = 0; slot < candidateLimit; slot++) {
          final previous = unaryCandidates[offset + slot];
          if (previous < 0 ||
              costs[candidate] < costs[previous] ||
              (costs[candidate] == costs[previous] && candidate < previous)) {
            position = slot;
            break;
          }
        }
        if (position == candidateLimit) continue;
        for (var slot = candidateLimit - 1; slot > position; slot--) {
          unaryCandidates[offset + slot] = unaryCandidates[offset + slot - 1];
        }
        unaryCandidates[offset + position] = candidate;
      }
    }
    final horizontalScale = Float64List(result.length)
      ..fillRange(0, result.length, 1.0);
    final verticalScale = Float64List(result.length)
      ..fillRange(0, result.length, 1.0);
    final downRightScale = Float64List(result.length)
      ..fillRange(0, result.length, 1.0);
    final downLeftScale = Float64List(result.length)
      ..fillRange(0, result.length, 1.0);

    double edgeScale(int first, int second) {
      final firstLab = sourceLabs[first];
      final secondLab = sourceLabs[second];
      if (firstLab == null || secondLab == null) return 1;
      // Very sharp source edges retain their segmentation. Gentle gradients
      // are smoothed more, so the remaining transition tends to fall near the
      // midpoint rather than alternate from cell to cell.
      final contrast = _deltaE(firstLab, secondLab);
      // Keep the full coherence cost for flat and gently varying regions;
      // attenuate it only once the source pair is a clear boundary.
      return math.max(.08, 1 - math.max(0, contrast - 8) / 24);
    }

    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final index = row * size + column;
        if (column + 1 < size) {
          horizontalScale[index] = edgeScale(index, index + 1);
        }
        if (row + 1 < size) {
          verticalScale[index] = edgeScale(index, index + size);
        }
        if (row + 1 < size && column + 1 < size) {
          downRightScale[index] = edgeScale(index, index + size + 1);
        }
        if (row + 1 < size && column > 0) {
          downLeftScale[index] = edgeScale(index, index + size - 1);
        }
      }
    }
    const diagonalWeight = .45;
    final weightedNeighbourIndexes = Int32List(result.length * 8)
      ..fillRange(0, result.length * 8, -1);
    final weightedNeighbourPenalties = Float64List(result.length * 8);
    final weightedNeighbourCounts = Uint8List(result.length);
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final index = row * size + column;
        void connect(int other, double scale) {
          final weight = penalty * scale;
          final firstSlot = index * 8 + weightedNeighbourCounts[index]++;
          weightedNeighbourIndexes[firstSlot] = other;
          weightedNeighbourPenalties[firstSlot] = weight;
          final secondSlot = other * 8 + weightedNeighbourCounts[other]++;
          weightedNeighbourIndexes[secondSlot] = index;
          weightedNeighbourPenalties[secondSlot] = weight;
        }

        if (column + 1 < size) connect(index + 1, horizontalScale[index]);
        if (row + 1 < size) connect(index + size, verticalScale[index]);
        if (row + 1 < size && column + 1 < size) {
          connect(index + size + 1, diagonalWeight * downRightScale[index]);
        }
        if (row + 1 < size && column > 0) {
          connect(index + size - 1, diagonalWeight * downLeftScale[index]);
        }
      }
    }
    final candidateFlags = Int32List(paletteLabs.length);
    final candidateIndexes = Int16List(candidateLimit + 9);
    var candidateToken = 0;
    for (var sweep = 0; sweep < 16; sweep++) {
      var changed = false;
      for (var step = 0; step < result.length; step++) {
        final index = sweep.isEven ? step : result.length - 1 - step;
        final original = sourceLabs[index];
        final current = result[index];
        if (original == null || current == null) continue;
        final protectedTarget = protectedTargets[index];
        if (protectedDetails[index] && protectedTarget != null) {
          if (current != protectedTarget) {
            result[index] = protectedTarget;
            changed = true;
          }
          continue;
        }
        final neighbourOffset = index * 8;
        final neighbourCount = weightedNeighbourCounts[index];
        final unary = unaryCosts[index]!;
        double energy(int candidate) {
          var total = unary[candidate];
          for (var slot = 0; slot < neighbourCount; slot++) {
            final edgeIndex = neighbourOffset + slot;
            final neighbour = weightedNeighbourIndexes[edgeIndex];
            final neighbourColor = result[neighbour];
            if (neighbourColor == null ||
                neighbourColor == candidate ||
                protectedDetails[neighbour]) {
              continue;
            }
            total += weightedNeighbourPenalties[edgeIndex];
          }
          return total;
        }

        var best = current;
        var bestEnergy = energy(current);
        final cellToken = ++candidateToken;
        var candidateCount = 0;
        void addCandidate(int candidate) {
          if (candidateFlags[candidate] == cellToken) return;
          candidateFlags[candidate] = cellToken;
          candidateIndexes[candidateCount++] = candidate;
        }

        final candidateOffset = index * candidateLimit;
        for (var slot = 0; slot < candidateLimit; slot++) {
          final candidate = unaryCandidates[candidateOffset + slot];
          if (candidate >= 0) addCandidate(candidate);
        }
        addCandidate(current);
        for (var slot = 0; slot < neighbourCount; slot++) {
          final neighbourColor =
              result[weightedNeighbourIndexes[neighbourOffset + slot]];
          if (neighbourColor != null) addCandidate(neighbourColor);
        }
        for (
          var candidateIndex = 0;
          candidateIndex < candidateCount;
          candidateIndex++
        ) {
          final candidate = candidateIndexes[candidateIndex];
          if (candidate == current) continue;
          final candidateEnergy = energy(candidate);
          if (candidateEnergy < bestEnergy - 1e-9) {
            best = candidate;
            bestEnergy = candidateEnergy;
          }
        }
        if (best != current) {
          result[index] = best;
          changed = true;
        }
      }
      if (!changed) break;
    }
    return result;
  }

  /// Merge only non-detail cells that use a palette color at most twice into
  /// the closest currently-used main color. Inventory remains cell-count exact.
  static List<int?> _mergeRareColors(
    List<int?> cells, {
    required List<_Lab> paletteLabs,
    required List<bool> protectedDetails,
    required ColorMergeStrength strength,
  }) {
    final result = List<int?>.from(cells);
    final counts = List<int>.filled(paletteLabs.length, 0);
    for (final index in result) {
      if (index != null) counts[index]++;
    }
    final rare = List<int>.generate(paletteLabs.length, (index) => index)
      ..sort((a, b) {
        final byCount = counts[a].compareTo(counts[b]);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    for (final source in rare) {
      if (counts[source] == 0 || counts[source] > 2) continue;
      final movable = <int>[
        for (var index = 0; index < result.length; index++)
          if (result[index] == source && !protectedDetails[index]) index,
      ];
      if (movable.isEmpty) continue;
      var target = -1;
      var bestDistance = double.infinity;
      for (var candidate = 0; candidate < counts.length; candidate++) {
        if (candidate == source || counts[candidate] < 3) continue;
        final distance = _deltaE(paletteLabs[source], paletteLabs[candidate]);
        if (distance > strength.deltaE) continue;
        if (distance < bestDistance ||
            (distance == bestDistance &&
                (target < 0 || counts[candidate] > counts[target]))) {
          target = candidate;
          bestDistance = distance;
        }
      }
      if (target < 0) continue;
      for (final index in movable) {
        result[index] = target;
      }
      counts[source] -= movable.length;
      counts[target] += movable.length;
    }
    return result;
  }

  /// Repairs a one-cell break or enclosed color hole only when the local
  /// neighborhood is strongly coherent and the sampled source Lab is a
  /// materially better match for the surrounding color. This never forces a
  /// dark outline and does not override salient feature cells.
  static List<int?> _fillSupportedSingleCellGaps(
    List<int?> cells, {
    required List<_Lab?> sourceLabs,
    required List<_Lab> paletteLabs,
    required List<bool> protectedDetails,
    required int size,
  }) {
    final snapshot = List<int?>.from(cells);
    final result = List<int?>.from(cells);
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final index = row * size + column;
        final current = snapshot[index];
        final source = sourceLabs[index];
        if (current == null || source == null || protectedDetails[index]) {
          continue;
        }
        final surrounding = _eightNeighbours(row, column, size)
            .map((neighbour) => snapshot[neighbour])
            .whereType<int>()
            .toList(growable: false);
        if (surrounding.length < 5) continue;
        final counts = <int, int>{};
        for (final value in surrounding) {
          counts.update(value, (count) => count + 1, ifAbsent: () => 1);
        }
        final target = counts.entries.reduce((first, second) {
          if (second.value > first.value ||
              (second.value == first.value && second.key < first.key)) {
            return second;
          }
          return first;
        });
        if (target.key == current || target.value < 5) continue;
        final currentError = _deltaE(source, paletteLabs[current]);
        final targetError = _deltaE(source, paletteLabs[target.key]);
        if (currentError - targetError >= 4) result[index] = target.key;
      }
    }
    return result;
  }

  /// Remove only tiny, low-contrast non-background components. Protected cells
  /// and source edges with strong CIE76 contrast are never removed.
  static List<int?> _removeSmallComponents(
    List<int?> cells, {
    required List<_Lab?> sourceLabs,
    required List<_Lab> paletteLabs,
    required List<bool> protectedDetails,
    required int size,
    required ColorMergeStrength strength,
  }) {
    final background = _mode(_borderCells(cells, size));
    if (background == null) return cells;
    final source = List<int?>.from(cells);
    final result = List<int?>.from(cells);
    final visited = List<bool>.filled(cells.length, false);
    final maximum = size == 29 ? 2 : 3;
    for (var start = 0; start < source.length; start++) {
      final color = source[start];
      if (color == null || color == background || visited[start]) continue;
      final component = _connectedComponent(source, start, size, visited);
      if (component.length > maximum ||
          component.any((index) => protectedDetails[index])) {
        continue;
      }
      final members = component.toSet();
      final boundaryCounts = <int, int>{};
      for (final index in component) {
        for (final neighbour in _fourNeighbourIndexes(
          index ~/ size,
          index % size,
          size,
        )) {
          final target = source[neighbour];
          if (target != null && !members.contains(neighbour)) {
            boundaryCounts.update(
              target,
              (count) => count + 1,
              ifAbsent: () => 1,
            );
          }
        }
      }
      if (boundaryCounts.isEmpty) continue;
      final target = boundaryCounts.entries.reduce((first, second) {
        if (second.value > first.value ||
            (second.value == first.value && second.key < first.key)) {
          return second;
        }
        return first;
      }).key;
      if (component.length == 1 && !protectedDetails[component.single]) {
        final index = component.single;
        final row = index ~/ size;
        final column = index % size;
        final isBorder =
            row == 0 || column == 0 || row == size - 1 || column == size - 1;
        // A lone border fleck with the same color on both available
        // neighbours is a broken boundary artifact, not an outline segment.
        if (isBorder && boundaryCounts[target]! >= 2) {
          result[index] = target;
          continue;
        }
        final sourceLab = sourceLabs[index];
        if (sourceLab != null) {
          final currentError = _deltaE(sourceLab, paletteLabs[color]);
          final targetError = _deltaE(sourceLab, paletteLabs[target]);
          if (targetError + 2 < currentError) {
            result[index] = target;
            continue;
          }
        }
      }
      if (target == color ||
          _deltaE(paletteLabs[color], paletteLabs[target]) >
              strength.deltaE * 1.5) {
        continue;
      }
      var crossesStrongSourceEdge = false;
      for (final index in component) {
        for (final neighbour in _fourNeighbourIndexes(
          index ~/ size,
          index % size,
          size,
        )) {
          if (members.contains(neighbour) || source[neighbour] != target) {
            continue;
          }
          final first = sourceLabs[index];
          final second = sourceLabs[neighbour];
          if (first != null &&
              second != null &&
              _deltaE(first, second) >= _detailContrastDeltaE) {
            crossesStrongSourceEdge = true;
            break;
          }
        }
        if (crossesStrongSourceEdge) break;
      }
      if (crossesStrongSourceEdge) continue;
      for (final index in component) {
        result[index] = target;
      }
    }
    return result;
  }

  static List<int?> _borderCells(List<int?> cells, int size) => [
    for (var column = 0; column < size; column++) ...[
      cells[column],
      if (size > 1) cells[(size - 1) * size + column],
    ],
    for (var row = 1; row < size - 1; row++) ...[
      cells[row * size],
      if (size > 1) cells[row * size + size - 1],
    ],
  ];

  static List<_Rgb?> _sampleRegions(
    img.Image source,
    int size, {
    Map<int, _Lab>? labCache,
  }) {
    final regions = <_Rgb?>[];
    final workspace = _SamplingWorkspace((source.width / size).ceil() + 1);
    final reusablePixel = source.getPixel(0, 0);
    for (var row = 0; row < size; row++) {
      final y0 = row * source.height / size;
      final y1 = (row + 1) * source.height / size;
      for (var column = 0; column < size; column++) {
        final x0 = column * source.width / size;
        final x1 = (column + 1) * source.width / size;
        regions.add(
          _sampleArea(
            source,
            x0,
            y0,
            x1,
            y1,
            workspace: workspace,
            reusablePixel: reusablePixel,
            labCache: labCache,
          ),
        );
      }
    }
    return regions;
  }

  /// Full-pixel weighted histogram for a grid cell. Fractional overlap weights
  /// avoid letting rounded cell boundaries bias thin edges. The dominant
  /// 4-bit RGB bin is represented by per-channel medians. A secondary bin is
  /// retained only when it is high-contrast, coherent, compact, and has at
  /// at least 4 source pixels / 3.5% of cell coverage; this rejects isolated
  /// compression noise while preserving small supported details.
  static _Rgb? _sampleArea(
    img.Image source,
    double x0,
    double y0,
    double x1,
    double y1, {
    _SamplingWorkspace? workspace,
    img.Pixel? reusablePixel,
    Map<int, _Lab>? labCache,
  }) {
    final startX = math.max(0, x0.floor());
    final endX = math.min(source.width, x1.ceil());
    final startY = math.max(0, y0.floor());
    final endY = math.min(source.height, y1.ceil());
    if (startX >= endX || startY >= endY) return null;

    final scratch = workspace ?? _SamplingWorkspace(endX - startX);
    scratch.prepare(endX - startX);
    final bins = scratch.bins..clear();
    final channelWeights = scratch.channelWeights..fillRange(0, 768, 0.0);
    final previousRow = scratch.previousRow;
    final rowKeys = scratch.rowKeys;
    previousRow.fillRange(0, previousRow.length, -1);
    final samplePixel =
        reusablePixel ?? (scratch.pixel ??= source.getPixel(startX, startY));
    var totalWeight = 0.0;
    for (var y = startY; y < endY; y++) {
      rowKeys.fillRange(0, rowKeys.length, -1);
      final overlapY = math.min(y + 1.0, y1) - math.max(y.toDouble(), y0);
      if (overlapY <= 0) continue;
      for (var x = startX; x < endX; x++) {
        final overlapX = math.min(x + 1.0, x1) - math.max(x.toDouble(), x0);
        if (overlapX <= 0) continue;
        final pixel = source.getPixel(x, y, samplePixel);
        final alpha = pixel.a.toInt() / 255.0;
        if (alpha <= 0) continue;
        final red = (pixel.r.toInt() * alpha + 255 * (1 - alpha)).round();
        final green = (pixel.g.toInt() * alpha + 255 * (1 - alpha)).round();
        final blue = (pixel.b.toInt() * alpha + 255 * (1 - alpha)).round();
        final key = _binKey(red, green, blue);
        final weight = overlapX * overlapY * alpha;
        final stats = bins.putIfAbsent(key, () => _BinStats(key));
        channelWeights[red] += weight;
        channelWeights[256 + green] += weight;
        channelWeights[512 + blue] += weight;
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
      previousRow.setRange(0, rowKeys.length, rowKeys);
    }
    if (bins.isEmpty || totalWeight <= 0) return null;

    final cellMedian = _Rgb(
      _weightedMedian(channelWeights, 0, totalWeight),
      _weightedMedian(channelWeights, 256, totalWeight),
      _weightedMedian(channelWeights, 512, totalWeight),
    );

    final ordered = bins.values.toList()
      ..sort((a, b) => b.weight.compareTo(a.weight));
    final dominant = ordered.first;
    final dominantColor = dominant.medianColor;
    final dominantLab = _labForRgb(dominantColor, labCache);
    final minimumDetail = math.max(2.0, totalWeight * .035);
    final cellArea = math.max(1.0, (x1 - x0) * (y1 - y0));
    _BinStats? detail;
    _SecondaryMode? secondaryMode;
    var bestDetailScore = 0.0;
    var bestSecondaryScore = 0.0;
    for (final candidate in ordered.skip(1).take(8)) {
      final share = candidate.weight / totalWeight;
      if (candidate.weight >= math.max(4.0, totalWeight * .10) &&
          share <= .45 &&
          candidate.coherence >= .45 &&
          candidate.compactness >= .35 &&
          candidate.touchedEdges == 0) {
        final color = candidate.medianColor;
        final contrast = _deltaE(dominantLab, _labForRgb(color, labCache));
        if (contrast >= _detailContrastDeltaE) {
          final score =
              contrast *
              candidate.coherence *
              candidate.compactness *
              (1 - (share - .25).abs());
          if (score > bestSecondaryScore) {
            secondaryMode = _SecondaryMode(
              color: color,
              share: share,
              contrast: contrast,
              coherence: candidate.coherence,
              compactness: candidate.compactness,
              touchedEdges: candidate.touchedEdges,
            );
            bestSecondaryScore = score;
          }
        }
      }
      if (candidate.weight < minimumDetail ||
          candidate.weight / totalWeight > .15) {
        continue;
      }
      final color = candidate.medianColor;
      final contrast = _deltaE(dominantLab, _labForRgb(color, labCache));
      if (contrast < _detailContrastDeltaE + 3 ||
          candidate.coherence < .45 ||
          candidate.compactness < .35 ||
          candidate.touchedEdges > 0) {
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
      cellMedian: cellMedian,
      homogeneity: detail == null ? dominant.weight / totalWeight : 0,
      supportPixels: detail?.pixels ?? dominant.pixels,
      coherence: (detail ?? dominant).coherence,
      compactness: (detail ?? dominant).compactness,
      touchedEdges: (detail ?? dominant).touchedEdges,
      secondaryMode: secondaryMode,
    );
  }

  static int _weightedMedian(
    Float64List weights,
    int offset,
    double totalWeight,
  ) {
    final midpoint = totalWeight / 2;
    var cumulative = 0.0;
    for (var value = 0; value < 256; value++) {
      cumulative += weights[offset + value];
      if (cumulative < midpoint) continue;
      if ((cumulative - midpoint).abs() > 1e-9) return value;
      for (var next = value + 1; next < 256; next++) {
        if (weights[offset + next] > 0) return ((value + next) / 2).round();
      }
      return value;
    }
    return 255;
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
    if (targetSize < 16) return null;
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
      final distance = _deltaESquared(target, candidates[index]);
      if (distance < bestDistance) {
        bestDistance = distance;
        bestIndex = index;
      }
    }
    return bestIndex;
  }

  static int _nearestCached(
    _Lab target,
    List<_Lab> candidates,
    Map<_Lab, int> cache,
  ) => cache.putIfAbsent(target, () => _nearest(target, candidates));

  static _Lab _labForRgb(_Rgb color, Map<int, _Lab>? cache) =>
      _labForRgbValues(color.red, color.green, color.blue, cache);

  static _Lab _labForRgbValues(
    int red,
    int green,
    int blue,
    Map<int, _Lab>? cache,
  ) {
    if (cache == null) return _toLab(red, green, blue);
    final key = _rgbKey(red, green, blue);
    return cache.putIfAbsent(key, () => _toLab(red, green, blue));
  }

  static int _rgbKey(int red, int green, int blue) =>
      (red << 16) | (green << 8) | blue;

  static _Lab _medoidLab(List<_Lab> values) {
    var medoid = values.first;
    var bestDistance = double.infinity;
    for (final candidate in values) {
      var distance = 0.0;
      for (final value in values) {
        distance += _deltaE(candidate, value);
      }
      if (distance < bestDistance) {
        medoid = candidate;
        bestDistance = distance;
      }
    }
    return medoid;
  }

  static double _deltaE(_Lab first, _Lab second) {
    return math.sqrt(_deltaESquared(first, second));
  }

  static double _deltaESquared(_Lab first, _Lab second) {
    final dl = first.l - second.l;
    final da = first.a - second.a;
    final db = first.b - second.b;
    return dl * dl + da * da + db * db;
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

  static (int, int, int) _fromLab(_Lab lab) {
    final fy = (lab.l + 16) / 116;
    final fx = fy + lab.a / 500;
    final fz = fy - lab.b / 200;
    double inversePivot(double value) {
      final cube = value * value * value;
      return cube > .008856451679 ? cube : (116 * value - 16) / 903.2962963;
    }

    final x = .95047 * inversePivot(fx);
    final y = inversePivot(fy);
    final z = 1.08883 * inversePivot(fz);
    int encode(double value) {
      final bounded = value.clamp(0.0, 1.0);
      final encoded = bounded <= .0031308
          ? bounded * 12.92
          : 1.055 * math.pow(bounded, 1 / 2.4).toDouble() - .055;
      return (encoded * 255).round().clamp(0, 255).toInt();
    }

    return (
      encode(3.2404542 * x - 1.5371385 * y - .4985314 * z),
      encode(-.9692660 * x + 1.8760108 * y + .0415560 * z),
      encode(.0556434 * x - .2040259 * y + 1.0572252 * z),
    );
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
      homogeneity: selected.homogeneity,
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
  const _Rgb(
    this.red,
    this.green,
    this.blue, {
    this.protectDetail = false,
    this.cellMedian,
    this.homogeneity = 0,
    this.supportPixels = 0,
    this.coherence = 0,
    this.compactness = 0,
    this.touchedEdges = 0,
    this.secondaryMode,
  });

  _Rgb copyWith({bool? protectDetail, _SecondaryMode? secondaryMode}) => _Rgb(
    red,
    green,
    blue,
    protectDetail: protectDetail ?? this.protectDetail,
    cellMedian: cellMedian,
    homogeneity: homogeneity,
    supportPixels: supportPixels,
    coherence: coherence,
    compactness: compactness,
    touchedEdges: touchedEdges,
    secondaryMode: secondaryMode ?? this.secondaryMode,
  );
  final int red;
  final int green;
  final int blue;
  final bool protectDetail;
  final _Rgb? cellMedian;
  final double homogeneity;
  final int supportPixels;
  final double coherence;
  final double compactness;
  final int touchedEdges;
  final _SecondaryMode? secondaryMode;
}

class _SecondaryMode {
  const _SecondaryMode({
    required this.color,
    required this.share,
    required this.contrast,
    required this.coherence,
    required this.compactness,
    required this.touchedEdges,
  });

  final _Rgb color;
  final double share;
  final double contrast;
  final double coherence;
  final double compactness;
  final int touchedEdges;
}

class _LockedDetailCandidate {
  const _LockedDetailCandidate(this.index, this.target, this.score);

  final int index;
  final int target;
  final double score;
}

class _SamplingWorkspace {
  _SamplingWorkspace(int initialWidth)
    : previousRow = List<int>.filled(initialWidth, -1),
      rowKeys = List<int>.filled(initialWidth, -1);

  final Float64List channelWeights = Float64List(768);
  final Map<int, _BinStats> bins = <int, _BinStats>{};
  List<int> previousRow;
  List<int> rowKeys;
  img.Pixel? pixel;

  void prepare(int width) {
    if (previousRow.length >= width) return;
    previousRow = List<int>.filled(width, -1);
    rowKeys = List<int>.filled(width, -1);
  }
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
