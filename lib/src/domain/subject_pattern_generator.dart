import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'bead_color.dart';
import 'color_merge_strength.dart';
import 'pattern_sheet.dart';
import 'region_pattern_quantizer.dart';

enum SubjectComplexity { simple, medium, complex }

class SubjectPatternResult {
  const SubjectPatternResult({
    required this.sheet,
    required this.complexity,
    required this.referenceLongEdge,
    required this.backgroundChoiceAvailable,
    required this.preserveBackground,
    required this.backgroundRemoved,
    required this.imageType,
    required this.diagnostics,
  });

  final PatternSheet sheet;
  final SubjectComplexity complexity;
  final int referenceLongEdge;
  final bool backgroundChoiceAvailable;
  final bool preserveBackground;
  final bool backgroundRemoved;
  final SubjectImageType imageType;
  final Map<String, Object?> diagnostics;
}

/// Local subject-first layout and complexity estimate. The existing Lab/MARD
/// quantizer remains responsible for bead selection after the subject is
/// fitted to a rectangular cell window.
class SubjectPatternGenerator {
  const SubjectPatternGenerator._();

  static SubjectPatternResult generate({
    required Uint8List imageBytes,
    required List<BeadColor> colors,
    bool pixelArt = false,
    int detailAdjustment = 0,
    bool? preserveBackground,
    ColorMergeStrength mergeStrength = ColorMergeStrength.balanced,
    bool includeStageDiagnostics = false,
  }) {
    if (colors.isEmpty) throw ArgumentError('色卡不能为空');
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null || decoded.width < 1 || decoded.height < 1) {
      throw const FormatException('无法识别这张图片');
    }
    final source = img.bakeOrientation(decoded);
    final analysis = RegionPatternQuantizer.analyze(source, pixelArt: pixelArt);

    final hasTransparency = _hasTransparentPixel(source);
    // Opaque images are always mapped as a complete rectangular raster. A
    // background classifier must never crop a subject or turn a near-white
    // body region into empty cells. Only source alpha represents empty space.
    // Keep the legacy argument for callers compiled against the old API, but
    // do not let it alter opaque image content.
    final backgroundChoiceAvailable = false;
    final keepBackground = !hasTransparency;
    const actualBackgroundRemoved = false;
    final subjectMask = hasTransparency ? _opaqueMask(source) : null;
    // Transparent files may contain several intentional disconnected parts;
    // retain every visible pixel rather than guessing a single largest part.
    final retainedSubjectMask = subjectMask;
    // Optional, read-only diagnostics retain the old background evidence for
    // developers. None of these masks are applied to the generated sheet.
    final _BorderBackground? background =
        includeStageDiagnostics && !hasTransparency
        ? _detectFlatBorder(source)
        : null;
    final _SpatialForegroundAnalysis? spatialForeground = background == null
        ? null
        : _analyzeSpatialForeground(source, background.color);
    final _DistributedPatternCheck? distributedPatternCheck =
        spatialForeground?.distributedPatternCheck;
    final _BackgroundFloodResult? borderFlood =
        includeStageDiagnostics && background?.candidate == true
        ? _floodBorderBackground(
            source,
            background!.color,
            background.confident,
          )
        : null;
    if (borderFlood != null && analysis.type == SubjectImageType.pixelArt) {
      final rescuedPixels = _rescueNeutralSubjectComponents(
        source,
        Uint8List.fromList(borderFlood.mask),
        background!.color,
      );
      borderFlood.diagnostics['neutralSubjectRescuedPixels'] = rescuedPixels;
    }
    final diagnosticSubjectMask = borderFlood == null
        ? null
        : _invertBackgroundMask(borderFlood.mask);
    final diagnosticRetainedMask = diagnosticSubjectMask == null
        ? null
        : _largestSubjectWithEnclosedRegions(
            diagnosticSubjectMask,
            source.width,
            source.height,
          );
    const removeBackground = false;

    final rawSubjectStats = includeStageDiagnostics && subjectMask != null
        ? _maskStats(subjectMask, source.width, source.height)
        : null;
    final retainedSubjectStats =
        includeStageDiagnostics && retainedSubjectMask != null
        ? _maskStats(retainedSubjectMask, source.width, source.height)
        : null;

    final bounds = _foregroundBounds(
      source,
      foregroundMask: retainedSubjectMask,
    );
    if (bounds == null) {
      final diagnostics = <String, Object?>{...analysis.toJson()};
      if (includeStageDiagnostics) {
        diagnostics.addAll(<String, Object?>{
          'backgroundDecision': <String, Object?>{
            'hasTransparency': hasTransparency,
            'candidate': background?.candidate ?? hasTransparency,
            'confident': background?.confident ?? hasTransparency,
            'backgroundChoiceAvailable': backgroundChoiceAvailable,
            'preserveBackground': keepBackground,
            'removeBackgroundRequested': removeBackground,
            'backgroundRemoved': actualBackgroundRemoved,
          },
          'borderDistribution': background?.diagnostics,
          'borderFlood': borderFlood?.diagnostics,
          'spatialForeground': spatialForeground?.diagnostics,
          'distributedPatternCheck': distributedPatternCheck?.toJson(),
          'legacyCandidateRetainedMask': diagnosticRetainedMask == null
              ? null
              : _maskStats(diagnosticRetainedMask, source.width, source.height),
          'rawSubjectMask': subjectMask == null
              ? null
              : _maskStats(subjectMask, source.width, source.height),
          'retainedSubjectMask': retainedSubjectMask == null
              ? null
              : _maskStats(retainedSubjectMask, source.width, source.height),
        });
      }
      final empty = PatternSheet(
        width: 1,
        height: 1,
        cells: const <BeadColor?>[null],
        palette: const <BeadColor>[],
      );
      return SubjectPatternResult(
        sheet: empty,
        complexity: SubjectComplexity.simple,
        referenceLongEdge: 52,
        backgroundChoiceAvailable: backgroundChoiceAvailable,
        preserveBackground: keepBackground,
        backgroundRemoved: actualBackgroundRemoved,
        imageType: analysis.type,
        diagnostics: diagnostics,
      );
    }

    var cropped = img.copyCrop(
      source,
      x: bounds.$1,
      y: bounds.$2,
      width: bounds.$3 - bounds.$1 + 1,
      height: bounds.$4 - bounds.$2 + 1,
    );
    if (retainedSubjectMask != null) {
      // Ensure the final quantizer receives a real alpha channel for holes.
      cropped = cropped.convert(
        format: img.Format.uint8,
        numChannels: 4,
        withPalette: false,
      );
      for (var y = bounds.$2; y <= bounds.$4; y++) {
        for (var x = bounds.$1; x <= bounds.$3; x++) {
          if (retainedSubjectMask[y * source.width + x] != 0) continue;
          cropped.setPixelRgba(x - bounds.$1, y - bounds.$2, 255, 255, 255, 0);
        }
      }
    }

    // Estimate complexity from the retained subject, not from the removed
    // border/background. Otherwise a large flat background can make a simple
    // illustration look like a complex photo and inflate the grid.
    img.Image complexitySource = cropped;
    if (retainedSubjectMask != null) {
      complexitySource = cropped.convert(
        format: img.Format.uint8,
        numChannels: 4,
        withPalette: false,
      );
      for (var y = bounds.$2; y <= bounds.$4; y++) {
        for (var x = bounds.$1; x <= bounds.$3; x++) {
          if (retainedSubjectMask[y * source.width + x] != 0) continue;
          complexitySource.setPixelRgba(
            x - bounds.$1,
            y - bounds.$2,
            255,
            255,
            255,
            0,
          );
        }
      }
    }
    final complexity = _estimateComplexity(complexitySource);
    final visibleOccupancy = _visibleOccupancy(complexitySource);
    final separatedRegions = _spatiallySeparatedColorRegions(complexitySource);
    var sizingComplexity = complexity;
    var sizingReason = 'content-complexity-score';
    if (visibleOccupancy < .45 &&
        sizingComplexity == SubjectComplexity.simple) {
      sizingComplexity = SubjectComplexity.medium;
      sizingReason = 'sparse-visible-subject';
    }
    // Select resolution continuously from independent content evidence rather
    // than promoting every image over a single color-bin cutoff to 78 cells.
    // Durable palette variety, real edge density and the structural estimate
    // each contribute; file dimensions do not. Simple flat art consequently
    // stays near 52, while genuinely detailed/multi-region artwork can use the
    // full 104-cell ceiling.
    final colorSignal = ((analysis.effectiveColorBins - 5) / 50).clamp(
      0.0,
      1.0,
    );
    final edgeSignal = ((analysis.edgeDensity - .04) / .42).clamp(0.0, 1.0);
    final occupancySignal = (1 - visibleOccupancy).clamp(0.0, 1.0);
    final multiplicitySignal = (separatedRegions / 4).clamp(0.0, 1.0);
    final structureSignal = switch (complexity) {
      SubjectComplexity.simple => 0.0,
      SubjectComplexity.medium => .5,
      SubjectComplexity.complex => 1.0,
    };
    final contentScore =
        .37 * colorSignal +
        .28 * edgeSignal +
        .15 * structureSignal +
        .05 * occupancySignal +
        .15 * multiplicitySignal;
    final referenceLongEdge = (52 + (52 * contentScore).round()).clamp(52, 104);
    final limits = (52, 104);
    final longEdge = (referenceLongEdge + detailAdjustment)
        .clamp(limits.$1, limits.$2)
        .toInt();
    final aspect = cropped.width / cropped.height;
    final width = aspect >= 1
        ? longEdge
        : math.max(1, (longEdge * aspect).round());
    final height = aspect >= 1
        ? math.max(1, (longEdge / aspect).round())
        : longEdge;

    final isolated = retainedSubjectMask != null;
    final colorBudget = isolated && complexity != SubjectComplexity.complex
        ? math.min(14, _maxColors(analysis.type, complexity))
        : _maxColors(analysis.type, complexity);
    final nativePixelGrid =
        analysis.type == SubjectImageType.pixelArt &&
            math.max(source.width, source.height) > 256 &&
            analysis.pixelGridScore >= .6 &&
            detailAdjustment == 0
        ? _nativePixelGridSize(source, cropped, analysis)
        : null;
    final quantizerWidth = nativePixelGrid?.$1 ?? width;
    final quantizerHeight = nativePixelGrid?.$2 ?? height;
    final quantized = RegionPatternQuantizer.generate(
      source: cropped,
      width: quantizerWidth,
      height: quantizerHeight,
      palette: colors,
      maxColors: colorBudget,
      alignContours: analysis.type != SubjectImageType.pixelArt,
      analysis: analysis,
      preserveRepeatedPixelTexture: !actualBackgroundRemoved,
    );
    final cells = nativePixelGrid == null
        ? quantized.cells
        : _padPixelGrid(quantized.cells, quantizerWidth, quantizerHeight);
    final outputWidth = nativePixelGrid == null ? width : quantizerWidth + 2;
    final outputHeight = nativePixelGrid == null ? height : quantizerHeight + 2;
    final reportedLongEdge = math.max(outputWidth, outputHeight);
    final usedCodes = <String>{
      for (final color in cells)
        if (color != null) color.code,
    };
    final palette = colors
        .where((color) => usedCodes.contains(color.code))
        .toList(growable: false);
    final sheet = PatternSheet(
      width: outputWidth,
      height: outputHeight,
      cells: List.unmodifiable(cells),
      palette: List.unmodifiable(palette),
    );
    final diagnostics = <String, Object?>{
      ...analysis.toJson(),
      'croppedWidth': cropped.width,
      'croppedHeight': cropped.height,
      'outputWidth': outputWidth,
      'outputHeight': outputHeight,
      'nativePixelGrid': nativePixelGrid == null
          ? null
          : <int>[quantizerWidth, quantizerHeight],
      'referenceLongEdge': reportedLongEdge,
      'maxColors': colorBudget,
      'segmentationRegions': quantized.segmentationRegions,
      'preservedFeatureCells': quantized.preservedFeatureCells,
      'sizeDecision': <String, Object?>{
        'subjectBoundsCoverage':
            (bounds.$3 - bounds.$1 + 1) *
            (bounds.$4 - bounds.$2 + 1) /
            (source.width * source.height),
        'visibleOccupancyWithinBounds': visibleOccupancy,
        'separatedProminentColorRegions': separatedRegions,
        'effectiveColorBins95Percent': analysis.effectiveColorBins,
        'edgeDensity': analysis.edgeDensity,
        'contentComplexityScore': contentScore,
        'complexity': complexity.name,
        'sizingComplexity': sizingComplexity.name,
        'sizingReason': sizingReason,
        'referenceLongEdge': referenceLongEdge,
        'selectedLongEdge': longEdge,
        'detailAdjustment': detailAdjustment,
      },
      'backgroundRemoved': actualBackgroundRemoved,
    };
    if (includeStageDiagnostics) {
      diagnostics.addAll(<String, Object?>{
        'backgroundDecision': <String, Object?>{
          'hasTransparency': hasTransparency,
          'candidate': background?.candidate ?? hasTransparency,
          'confident': background?.confident ?? hasTransparency,
          'backgroundChoiceAvailable': backgroundChoiceAvailable,
          'preserveBackground': keepBackground,
          'removeBackgroundRequested': removeBackground,
        },
        'borderDistribution': background?.diagnostics,
        'borderFlood': borderFlood?.diagnostics,
        'spatialForeground': spatialForeground?.diagnostics,
        'distributedPatternCheck': distributedPatternCheck?.toJson(),
        'legacyCandidateRetainedMask': diagnosticRetainedMask == null
            ? null
            : _maskStats(diagnosticRetainedMask, source.width, source.height),
        'rawSubjectMask': rawSubjectStats,
        'retainedSubjectMask': retainedSubjectStats,
        'cropBounds': <int>[bounds.$1, bounds.$2, bounds.$3, bounds.$4],
      });
    }
    return SubjectPatternResult(
      sheet: sheet,
      complexity: complexity,
      referenceLongEdge: reportedLongEdge,
      backgroundChoiceAvailable: backgroundChoiceAvailable,
      preserveBackground: keepBackground,
      backgroundRemoved: actualBackgroundRemoved,
      imageType: analysis.type,
      diagnostics: diagnostics,
    );
  }

  static (int, int)? _nativePixelGridSize(
    img.Image source,
    img.Image cropped,
    SubjectImageAnalysis analysis,
  ) {
    final detectedBlock = analysis.pixelBlockSize;
    if (detectedBlock == null || detectedBlock < 2) return null;
    const probeEdge = 256;
    final scale = math.max(source.width, source.height) > probeEdge
        ? math.max(source.width, source.height) / probeEdge
        : 1.0;
    final sourceBlock = detectedBlock * scale;
    final width = (cropped.width / sourceBlock).round();
    final height = (cropped.height / sourceBlock).round();
    // Native-grid recovery is only used when it yields a plausible compact
    // pixel-art sheet. One transparent cell is added around it by the caller,
    // matching the subject margin rule without stretching the source.
    // The caller adds one transparent margin cell on every side, so validate
    // the resulting sheet dimensions rather than the unpadded native grid.
    final outputLongEdge = math.max(width, height) + 2;
    if (outputLongEdge < 52 || outputLongEdge > 104) {
      return null;
    }
    final ratioError = (width / height - cropped.width / cropped.height).abs();
    if (ratioError > 1 / math.max(width, height)) return null;
    return (width, height);
  }

  static List<BeadColor?> _padPixelGrid(
    List<BeadColor?> cells,
    int width,
    int height,
  ) {
    final padded = List<BeadColor?>.filled((width + 2) * (height + 2), null);
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        padded[(row + 1) * (width + 2) + column + 1] =
            cells[row * width + column];
      }
    }
    return List<BeadColor?>.unmodifiable(padded);
  }

  static double _visibleOccupancy(img.Image source) {
    var visible = 0;
    final reusable = source.getPixel(0, 0);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        if (source.getPixel(x, y, reusable).a.toInt() > 8) visible++;
      }
    }
    return visible / (source.width * source.height);
  }

  static int _maxColors(SubjectImageType type, SubjectComplexity complexity) {
    return switch (type) {
      SubjectImageType.flatIllustration => switch (complexity) {
        SubjectComplexity.simple => 12,
        SubjectComplexity.medium => 16,
        SubjectComplexity.complex => 18,
      },
      SubjectImageType.lineArt => 12,
      SubjectImageType.pixelArt => switch (complexity) {
        SubjectComplexity.simple => 12,
        SubjectComplexity.medium => 18,
        SubjectComplexity.complex => 24,
      },
      SubjectImageType.photograph => switch (complexity) {
        SubjectComplexity.simple => 12,
        SubjectComplexity.medium => 18,
        SubjectComplexity.complex => 24,
      },
    };
  }

  static _SpatialForegroundAnalysis _analyzeSpatialForeground(
    img.Image source,
    (int, int, int) borderColor,
  ) {
    const evidenceDeltaE = 12.0;
    final width = source.width;
    final height = source.height;
    final mask = Uint8List(width * height);
    final reusable = source.getPixel(0, 0);
    final borderLab = _toLab(borderColor);
    var foregroundPixels = 0;
    var left = width;
    var top = height;
    var right = -1;
    var bottom = -1;
    var boundaryPixels = 0;
    var topHits = 0;
    var bottomHits = 0;
    var leftHits = 0;
    var rightHits = 0;
    final tileColumns = 4;
    final tileRows = 4;
    final occupiedTiles = <int>{};

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = y * width + x;
        final pixel = source.getPixel(x, y, reusable);
        if (pixel.a.toInt() <= 1 ||
            _deltaE(
                  borderLab,
                  _toLab((pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt())),
                ) <=
                evidenceDeltaE) {
          continue;
        }
        mask[index] = 1;
        foregroundPixels++;
        left = math.min(left, x);
        top = math.min(top, y);
        right = math.max(right, x);
        bottom = math.max(bottom, y);
        final tileX = math.min(tileColumns - 1, x * tileColumns ~/ width);
        final tileY = math.min(tileRows - 1, y * tileRows ~/ height);
        occupiedTiles.add(tileY * tileColumns + tileX);
        if (y == 0) topHits++;
        if (y == height - 1) bottomHits++;
        if (x == 0) leftHits++;
        if (x == width - 1) rightHits++;
        if (x == 0 || x == width - 1 || y == 0 || y == height - 1) {
          boundaryPixels++;
        }
      }
    }

    var largestPixels = 0;
    var largestLeft = width;
    var largestTop = height;
    var largestRight = -1;
    var largestBottom = -1;
    final visited = Uint8List(mask.length);
    final queue = Int32List(mask.length);
    for (var start = 0; start < mask.length; start++) {
      if (mask[start] == 0 || visited[start] != 0) continue;
      var read = 0;
      var write = 0;
      var componentLeft = width;
      var componentTop = height;
      var componentRight = -1;
      var componentBottom = -1;
      queue[write++] = start;
      visited[start] = 1;
      while (read < write) {
        final index = queue[read++];
        final x = index % width;
        final y = index ~/ width;
        componentLeft = math.min(componentLeft, x);
        componentTop = math.min(componentTop, y);
        componentRight = math.max(componentRight, x);
        componentBottom = math.max(componentBottom, y);
        for (var dy = -1; dy <= 1; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= height) continue;
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            final nx = x + dx;
            if (nx < 0 || nx >= width) continue;
            final next = ny * width + nx;
            if (mask[next] == 0 || visited[next] != 0) continue;
            visited[next] = 1;
            queue[write++] = next;
          }
        }
      }
      if (write > largestPixels) {
        largestPixels = write;
        largestLeft = componentLeft;
        largestTop = componentTop;
        largestRight = componentRight;
        largestBottom = componentBottom;
      }
    }

    final perimeter = height <= 1 || width <= 1
        ? width * height
        : 2 * width + 2 * height - 4;
    final boundingBoxAreaRatio = right < left || bottom < top
        ? 0.0
        : ((right - left + 1) * (bottom - top + 1)) / (width * height);
    final largestShare = foregroundPixels == 0
        ? 0.0
        : largestPixels / foregroundPixels;
    final foregroundTouchRatio = perimeter == 0
        ? 0.0
        : boundaryPixels / perimeter;
    final touchedSides = <String>[
      if (topHits > 0) 'top',
      if (rightHits > 0) 'right',
      if (bottomHits > 0) 'bottom',
      if (leftHits > 0) 'left',
    ];
    final distributed =
        boundingBoxAreaRatio >= .70 &&
        occupiedTiles.length >= 12 &&
        touchedSides.length == 4 &&
        largestShare < .45;
    final check = _DistributedPatternCheck(
      matches: distributed,
      diagnostics: <String, Object?>{
        'matches': distributed,
        'foregroundEvidenceDeltaE76': evidenceDeltaE,
        'foregroundPixels': foregroundPixels,
        'foregroundTouchRatio': foregroundTouchRatio,
        'touchedSides': touchedSides,
        'sideTouchPixels': <String, int>{
          'top': topHits,
          'right': rightHits,
          'bottom': bottomHits,
          'left': leftHits,
        },
        'largestConnectedComponentPixels': largestPixels,
        'largestConnectedComponentShare': largestShare,
        'largestConnectedComponentBbox': largestRight < largestLeft
            ? null
            : <int>[largestLeft, largestTop, largestRight, largestBottom],
        'foregroundBbox': right < left ? null : <int>[left, top, right, bottom],
        'foregroundBboxAreaRatio': boundingBoxAreaRatio,
        'occupiedSpatialTiles': occupiedTiles.length,
        'spatialTileCount': tileColumns * tileRows,
        'conditions': <String, bool>{
          'bboxAreaAtLeast070': boundingBoxAreaRatio >= .70,
          'atLeast12Of16Tiles': occupiedTiles.length >= 12,
          'touchesAll4Sides': touchedSides.length == 4,
          'largestComponentBelow045': largestShare < .45,
        },
      },
    );
    return _SpatialForegroundAnalysis(
      foregroundMask: mask,
      distributedPatternCheck: check,
      diagnostics: <String, Object?>{
        'evidenceDeltaE76': evidenceDeltaE,
        'foregroundPixels': foregroundPixels,
        'foregroundTouchRatio': foregroundTouchRatio,
        'sideTouchPixels': <String, int>{
          'top': topHits,
          'right': rightHits,
          'bottom': bottomHits,
          'left': leftHits,
        },
        'largestConnectedComponentShare': largestShare,
        'foregroundBboxAreaRatio': boundingBoxAreaRatio,
        'occupiedSpatialTiles': occupiedTiles.length,
        'distributedPattern': distributed,
      },
    );
  }

  static bool _hasTransparentPixel(img.Image source) {
    final reusable = source.getPixel(0, 0);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        if (source.getPixel(x, y, reusable).a.toInt() <= 1) return true;
      }
    }
    return false;
  }

  static _BorderBackground? _detectFlatBorder(img.Image source) {
    final bins = <int, List<(int, int, int)>>{};
    final sideBins = <String, Map<int, List<(int, int, int)>>>{
      'top': <int, List<(int, int, int)>>{},
      'bottom': <int, List<(int, int, int)>>{},
      'left': <int, List<(int, int, int)>>{},
      'right': <int, List<(int, int, int)>>{},
    };
    void add(int x, int y, {required String side}) {
      final pixel = source.getPixel(x, y);
      if (pixel.a.toInt() <= 1) return;
      final r = pixel.r.toInt();
      final g = pixel.g.toInt();
      final b = pixel.b.toInt();
      final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
      final rgb = (r, g, b);
      bins.putIfAbsent(key, () => <(int, int, int)>[]).add(rgb);
      sideBins[side]!.putIfAbsent(key, () => <(int, int, int)>[]).add(rgb);
    }

    for (var x = 0; x < source.width; x++) {
      add(x, 0, side: 'top');
      if (source.height > 1) add(x, source.height - 1, side: 'bottom');
    }
    for (var y = 1; y < source.height - 1; y++) {
      add(0, y, side: 'left');
      if (source.width > 1) add(source.width - 1, y, side: 'right');
    }
    if (bins.isEmpty) return null;
    final dominant = bins.values.reduce((a, b) => a.length >= b.length ? a : b);
    final color = (
      _median(dominant.map((value) => value.$1).toList()),
      _median(dominant.map((value) => value.$2).toList()),
      _median(dominant.map((value) => value.$3).toList()),
    );
    final distances = <double>[];
    for (final group in bins.values) {
      for (final value in group) {
        distances.add(_deltaE(_toLab(color), _toLab(value)));
      }
    }
    distances.sort();
    final p85 =
        distances[(distances.length * .85).floor().clamp(
          0,
          distances.length - 1,
        )];
    final nearFraction =
        distances.where((distance) => distance <= 20).length / distances.length;
    final dominantFraction = dominant.length / distances.length;
    final sortedBins = bins.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    return _BorderBackground(
      color,
      nearFraction,
      p85,
      // Even an uncertain border has a usable perimeter mode when the user
      // explicitly asks to remove it; automatic removal still requires the
      // stricter confidence test above.
      candidate: true,
      confident: nearFraction >= .66 && p85 <= 19 && dominantFraction >= .20,
      diagnostics: <String, Object?>{
        'perimeterOpaquePixels': distances.length,
        'binCount': bins.length,
        'dominantRgb': <int>[color.$1, color.$2, color.$3],
        'dominantBinPixels': dominant.length,
        'dominantBinFraction': dominantFraction,
        'withinDeltaE20Fraction': nearFraction,
        'deltaE85Percentile': p85,
        'minimumDominantBinFractionForConfidence': .20,
        'confidenceConditions': <String, Object?>{
          'withinDeltaE20AtLeast066': nearFraction >= .66,
          'deltaE85AtMost19': p85 <= 19,
          'dominantBinAtLeast020': dominantFraction >= .20,
        },
        'sideBackgroundCoverageWithinDeltaE20': <String, double>{
          for (final entry in sideBins.entries)
            entry.key: _withinColorFraction(entry.value.values, color, 20),
        },
        'topPerimeterBins': sortedBins
            .take(8)
            .map((entry) {
              final values = entry.value;
              return <String, Object?>{
                'rgbMedian': <int>[
                  _median(values.map((value) => value.$1).toList()),
                  _median(values.map((value) => value.$2).toList()),
                  _median(values.map((value) => value.$3).toList()),
                ],
                'pixels': values.length,
                'fraction': values.length / distances.length,
              };
            })
            .toList(growable: false),
        'sideDominantBins': <String, Object?>{
          for (final entry in sideBins.entries)
            entry.key: _dominantBinSummary(entry.value),
        },
      },
    );
  }

  static Map<String, Object?> _dominantBinSummary(
    Map<int, List<(int, int, int)>> bins,
  ) {
    if (bins.isEmpty) return <String, Object?>{'opaquePixels': 0};
    final total = bins.values.fold<int>(
      0,
      (sum, values) => sum + values.length,
    );
    final dominant = bins.values.reduce((a, b) => a.length >= b.length ? a : b);
    return <String, Object?>{
      'opaquePixels': total,
      'dominantBinPixels': dominant.length,
      'dominantBinFraction': dominant.length / total,
      'dominantRgbMedian': <int>[
        _median(dominant.map((value) => value.$1).toList()),
        _median(dominant.map((value) => value.$2).toList()),
        _median(dominant.map((value) => value.$3).toList()),
      ],
    };
  }

  static double _withinColorFraction(
    Iterable<List<(int, int, int)>> groups,
    (int, int, int) color,
    double threshold,
  ) {
    var total = 0;
    var near = 0;
    final referenceLab = _toLab(color);
    for (final group in groups) {
      for (final value in group) {
        total++;
        if (_deltaE(referenceLab, _toLab(value)) <= threshold) near++;
      }
    }
    return total == 0 ? 0 : near / total;
  }

  static _BackgroundFloodResult _floodBorderBackground(
    img.Image source,
    (int, int, int) color,
    bool confident,
  ) {
    final mask = Uint8List(source.width * source.height);
    final queue = Int32List(source.width * source.height);
    var read = 0;
    var write = 0;
    final threshold = confident ? 30.0 : 25.0;
    final localStep = confident ? 13.0 : 9.0;
    final candidateLab = _toLab(color);
    final reusable = source.getPixel(0, 0);
    bool seed(int x, int y, {(int, int, int)? from}) {
      final index = y * source.width + x;
      if (mask[index] != 0) return true;
      final pixel = source.getPixel(x, y, reusable);
      if (pixel.a.toInt() <= 1) return false;
      final rgb = (pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());
      if (_deltaE(candidateLab, _toLab(rgb)) > threshold) return false;
      if (from != null && _deltaE(_toLab(from), _toLab(rgb)) > localStep) {
        return false;
      }
      mask[index] = 1;
      queue[write++] = index;
      return true;
    }

    for (var x = 0; x < source.width; x++) {
      seed(x, 0);
      if (source.height > 1) seed(x, source.height - 1);
    }
    for (var y = 1; y < source.height - 1; y++) {
      seed(0, y);
      if (source.width > 1) seed(source.width - 1, y);
    }
    while (read < write) {
      final index = queue[read++];
      final x = index % source.width;
      final y = index ~/ source.width;
      final pixel = source.getPixel(x, y, reusable);
      final from = (pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());
      if (x > 0) seed(x - 1, y, from: from);
      if (x + 1 < source.width) seed(x + 1, y, from: from);
      if (y > 0) seed(x, y - 1, from: from);
      if (y + 1 < source.height) seed(x, y + 1, from: from);
    }
    var globalFrontierStops = 0;
    var localFrontierStops = 0;
    var otherFrontierStops = 0;
    final visitedFrontier = Uint8List(mask.length);
    for (var index = 0; index < mask.length; index++) {
      if (mask[index] != 0) continue;
      final x = index % source.width;
      final y = index ~/ source.width;
      final neighbors = <int>[
        if (x > 0) index - 1,
        if (x + 1 < source.width) index + 1,
        if (y > 0) index - source.width,
        if (y + 1 < source.height) index + source.width,
      ];
      if (!neighbors.any((neighbor) => mask[neighbor] != 0) ||
          visitedFrontier[index] != 0) {
        continue;
      }
      visitedFrontier[index] = 1;
      final pixel = source.getPixel(x, y, reusable);
      if (pixel.a.toInt() <= 1) {
        otherFrontierStops++;
        continue;
      }
      final rgb = (pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());
      if (_deltaE(candidateLab, _toLab(rgb)) > threshold) {
        globalFrontierStops++;
        continue;
      }
      var nearestStep = double.infinity;
      for (final neighbor in neighbors) {
        if (mask[neighbor] == 0) continue;
        final adjacent = source.getPixel(
          neighbor % source.width,
          neighbor ~/ source.width,
          reusable,
        );
        nearestStep = math.min(
          nearestStep,
          _deltaE(
            _toLab((
              adjacent.r.toInt(),
              adjacent.g.toInt(),
              adjacent.b.toInt(),
            )),
            _toLab(rgb),
          ),
        );
      }
      if (nearestStep > localStep) {
        localFrontierStops++;
      } else {
        otherFrontierStops++;
      }
    }
    return _BackgroundFloodResult(mask, <String, Object?>{
      'thresholdDeltaE76': threshold,
      'neighborStepDeltaE76': localStep,
      'acceptedPixels': write,
      'acceptedFraction': write / mask.length,
      'frontierStops': <String, int>{
        'globalCandidateColorThreshold': globalFrontierStops,
        'localNeighborContinuity': localFrontierStops,
        'otherOrTransparent': otherFrontierStops,
      },
    });
  }

  /// JPEG pixel art can contain a white subject whose anti-aliased boundary
  /// creates a gradual path from a warm background into the white fill. A
  /// purely local flood then mistakes the fill for background. Rescue only
  /// sizeable, near-neutral light components with a dark structural boundary;
  /// small decorative dots and diffuse background highlights do not qualify.
  static int _rescueNeutralSubjectComponents(
    img.Image source,
    Uint8List backgroundMask,
    (int, int, int) borderColor,
  ) {
    final borderLab = _toLab(borderColor);
    final borderChroma = math.sqrt(
      borderLab.$2 * borderLab.$2 + borderLab.$3 * borderLab.$3,
    );
    if (borderChroma < 10) return 0;
    final width = source.width;
    final height = source.height;
    final size = width * height;
    final candidate = Uint8List(size);
    final reusable = source.getPixel(0, 0);
    for (var index = 0; index < size; index++) {
      if (backgroundMask[index] == 0) continue;
      final x = index % width;
      final y = index ~/ width;
      final pixel = source.getPixel(x, y, reusable);
      final r = pixel.r.toInt();
      final g = pixel.g.toInt();
      final b = pixel.b.toInt();
      final spread = math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
      final lab = _toLab((r, g, b));
      final chroma = math.sqrt(lab.$2 * lab.$2 + lab.$3 * lab.$3);
      if (pixel.a.toInt() > 1 &&
          lab.$1 >= 78 &&
          chroma <= 16 &&
          spread <= 30 &&
          _deltaE(borderLab, lab) >= 15) {
        candidate[index] = 1;
      }
    }

    final visited = Uint8List(size);
    final queue = Int32List(size);
    final minPixels = math.max(64, (size * .0008).round());
    var rescued = 0;
    for (var start = 0; start < size; start++) {
      if (candidate[start] == 0 || visited[start] != 0) continue;
      var read = 0;
      var write = 0;
      var boundaryDark = 0;
      var left = width;
      var top = height;
      var right = -1;
      var bottom = -1;
      queue[write++] = start;
      visited[start] = 1;
      while (read < write) {
        final index = queue[read++];
        final x = index % width;
        final y = index ~/ width;
        left = math.min(left, x);
        top = math.min(top, y);
        right = math.max(right, x);
        bottom = math.max(bottom, y);
        for (var dy = -1; dy <= 1; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= height) continue;
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx;
            if (nx < 0 || nx >= width || (dx == 0 && dy == 0)) continue;
            final next = ny * width + nx;
            if (candidate[next] != 0) {
              if (visited[next] == 0) {
                visited[next] = 1;
                queue[write++] = next;
              }
              continue;
            }
            final neighbor = source.getPixel(nx, ny, reusable);
            if (neighbor.a.toInt() <= 1) continue;
            final nr = neighbor.r.toInt();
            final ng = neighbor.g.toInt();
            final nb = neighbor.b.toInt();
            final luminance = .2126 * nr + .7152 * ng + .0722 * nb;
            if (luminance < 155 &&
                _deltaE(_toLab((nr, ng, nb)), _toLab((255, 255, 255))) >= 28) {
              boundaryDark++;
            }
          }
        }
      }
      final componentPixels = write;
      final componentWidth = right - left + 1;
      final componentHeight = bottom - top + 1;
      final sizeable =
          componentPixels >= minPixels &&
          (componentWidth >= width * .04 || componentHeight >= height * .04);
      if (!sizeable || boundaryDark < math.max(8, componentPixels ~/ 300)) {
        continue;
      }
      for (var i = 0; i < write; i++) {
        backgroundMask[queue[i]] = 0;
      }
      rescued += write;
    }
    return rescued;
  }

  static Map<String, Object?> _maskStats(
    Uint8List mask,
    int width,
    int height,
  ) {
    final visited = Uint8List(mask.length);
    final queue = Int32List(mask.length);
    final componentSizes = <Map<String, Object?>>[];
    var total = 0;
    var left = width;
    var top = height;
    var right = -1;
    var bottom = -1;
    for (var start = 0; start < mask.length; start++) {
      if (mask[start] == 0) continue;
      total++;
      final x = start % width;
      final y = start ~/ width;
      left = math.min(left, x);
      top = math.min(top, y);
      right = math.max(right, x);
      bottom = math.max(bottom, y);
      if (visited[start] != 0) continue;
      var read = 0;
      var write = 0;
      var componentLeft = width;
      var componentTop = height;
      var componentRight = -1;
      var componentBottom = -1;
      queue[write++] = start;
      visited[start] = 1;
      while (read < write) {
        final index = queue[read++];
        final cx = index % width;
        final cy = index ~/ width;
        componentLeft = math.min(componentLeft, cx);
        componentTop = math.min(componentTop, cy);
        componentRight = math.max(componentRight, cx);
        componentBottom = math.max(componentBottom, cy);
        for (var dy = -1; dy <= 1; dy++) {
          final ny = cy + dy;
          if (ny < 0 || ny >= height) continue;
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            final nx = cx + dx;
            if (nx < 0 || nx >= width) continue;
            final next = ny * width + nx;
            if (mask[next] == 0 || visited[next] != 0) continue;
            visited[next] = 1;
            queue[write++] = next;
          }
        }
      }
      componentSizes.add(<String, Object?>{
        'pixels': write,
        'bbox': <int>[
          componentLeft,
          componentTop,
          componentRight,
          componentBottom,
        ],
      });
    }
    componentSizes.sort(
      (a, b) => (b['pixels'] as int).compareTo(a['pixels'] as int),
    );
    return <String, Object?>{
      'pixels': total,
      'fraction': total / mask.length,
      'bbox': right < left ? null : <int>[left, top, right, bottom],
      'componentCount': componentSizes.length,
      'largestComponents': componentSizes.take(8).toList(growable: false),
    };
  }

  static Uint8List _opaqueMask(img.Image source) {
    final mask = Uint8List(source.width * source.height);
    final reusable = source.getPixel(0, 0);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        if (source.getPixel(x, y, reusable).a.toInt() > 1) {
          mask[y * source.width + x] = 1;
        }
      }
    }
    return mask;
  }

  static Uint8List _invertBackgroundMask(Uint8List backgroundMask) {
    final result = Uint8List(backgroundMask.length);
    for (var index = 0; index < backgroundMask.length; index++) {
      if (backgroundMask[index] == 0) result[index] = 1;
    }
    return result;
  }

  /// Keeps the largest eight-connected foreground component and smaller
  /// foreground islands not adjacent to border-connected background (for
  /// example, enclosed details). Detached ornaments touch exterior background
  /// and are removed before bounds and aspect ratio are computed.
  static Uint8List _largestSubjectWithEnclosedRegions(
    Uint8List foreground,
    int width,
    int height,
  ) {
    final visited = Uint8List(foreground.length);
    final queue = Int32List(foreground.length);
    var bestSeed = -1;
    var bestCount = 0;
    var write = 0;

    for (var start = 0; start < foreground.length; start++) {
      if (foreground[start] == 0 || visited[start] != 0) continue;
      final seed = start;
      final intervalStart = write;
      var read = intervalStart;
      visited[start] = 1;
      queue[write++] = start;
      while (read < write) {
        final index = queue[read++];
        final x = index % width;
        final y = index ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= height) continue;
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            final nx = x + dx;
            if (nx < 0 || nx >= width) continue;
            final next = ny * width + nx;
            if (foreground[next] == 0 || visited[next] != 0) continue;
            visited[next] = 1;
            queue[write++] = next;
          }
        }
      }
      final exactCount = write - intervalStart;
      if (exactCount > bestCount) {
        bestSeed = seed;
        bestCount = exactCount;
      }
    }

    final result = Uint8List(foreground.length);
    if (bestSeed < 0) return result;

    // Re-label once and keep secondary components only if not exposed to
    // border-connected background (e.g. an enclosed eye island).
    final exteriorBackground = _floodExteriorBackground(
      foreground,
      width,
      height,
    );
    final secondVisited = Uint8List(foreground.length);
    final secondQueue = Int32List(foreground.length);
    var secondWrite = 0;
    for (var start = 0; start < foreground.length; start++) {
      if (foreground[start] == 0 || secondVisited[start] != 0) continue;
      final intervalStart = secondWrite;
      var read = secondWrite;
      var touchesExterior = false;
      secondVisited[start] = 1;
      secondQueue[secondWrite++] = start;
      while (read < secondWrite) {
        final index = secondQueue[read++];
        final x = index % width;
        final y = index ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= height) continue;
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            final nx = x + dx;
            if (nx < 0 || nx >= width) continue;
            final next = ny * width + nx;
            if (foreground[next] == 0) {
              if (exteriorBackground[next] != 0) touchesExterior = true;
              continue;
            }
            if (secondVisited[next] != 0) continue;
            secondVisited[next] = 1;
            secondQueue[secondWrite++] = next;
          }
        }
      }
      final isMain = start == bestSeed;
      if (isMain || !touchesExterior) {
        for (var cursor = intervalStart; cursor < secondWrite; cursor++) {
          result[secondQueue[cursor]] = 1;
        }
      }
    }
    return result;
  }

  static Uint8List _floodExteriorBackground(
    Uint8List foreground,
    int width,
    int height,
  ) {
    final exterior = Uint8List(foreground.length);
    final queue = Int32List(foreground.length);
    var read = 0;
    var write = 0;
    void seed(int x, int y) {
      final index = y * width + x;
      if (foreground[index] != 0 || exterior[index] != 0) return;
      exterior[index] = 1;
      queue[write++] = index;
    }

    for (var x = 0; x < width; x++) {
      seed(x, 0);
      if (height > 1) seed(x, height - 1);
    }
    for (var y = 1; y < height - 1; y++) {
      seed(0, y);
      if (width > 1) seed(width - 1, y);
    }
    while (read < write) {
      final index = queue[read++];
      final x = index % width;
      final y = index ~/ width;
      if (x > 0) seed(x - 1, y);
      if (x + 1 < width) seed(x + 1, y);
      if (y > 0) seed(x, y - 1);
      if (y + 1 < height) seed(x, y + 1);
    }
    return exterior;
  }

  static (int, int, int, int)? _foregroundBounds(
    img.Image source, {
    required Uint8List? foregroundMask,
  }) {
    var left = source.width;
    var top = source.height;
    var right = -1;
    var bottom = -1;
    final reusable = source.getPixel(0, 0);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        if (foregroundMask != null &&
            foregroundMask[y * source.width + x] == 0) {
          continue;
        }
        if (foregroundMask == null &&
            source.getPixel(x, y, reusable).a.toInt() <= 1) {
          continue;
        }
        left = math.min(left, x);
        top = math.min(top, y);
        right = math.max(right, x);
        bottom = math.max(bottom, y);
      }
    }
    if (right < left || bottom < top) return null;
    return (left, top, right, bottom);
  }

  static SubjectComplexity _estimateComplexity(img.Image source) {
    const maxProbe = 80;
    final longest = math.max(source.width, source.height);
    final probe = longest > maxProbe
        ? img.copyResize(
            source,
            width: math.max(1, (source.width * maxProbe / longest).round()),
            height: math.max(1, (source.height * maxProbe / longest).round()),
            interpolation: img.Interpolation.linear,
          )
        : source;
    final bins = <int, int>{};
    final pixels = List<(int, int, int, bool)>.filled(
      probe.width * probe.height,
      (0, 0, 0, false),
    );
    final reusable = probe.getPixel(0, 0);
    for (var y = 0; y < probe.height; y++) {
      for (var x = 0; x < probe.width; x++) {
        final pixel = probe.getPixel(x, y, reusable);
        final alpha = pixel.a.toInt() > 8;
        final rgb = (pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt());
        pixels[y * probe.width + x] = (rgb.$1, rgb.$2, rgb.$3, alpha);
        if (alpha) {
          final key =
              ((rgb.$1 >> 4) << 8) | ((rgb.$2 >> 4) << 4) | (rgb.$3 >> 4);
          bins.update(key, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
    final foregroundCount = pixels.where((pixel) => pixel.$4).length;
    if (foregroundCount == 0) return SubjectComplexity.simple;
    // Anti-aliased edges create many tiny bins after resizing. Complexity is
    // based on durable colors, while the fine-bin count remains diagnostic.
    final coreColors = bins.values
        .where((count) => count / foregroundCount >= .01)
        .length;
    var edgeCount = 0;
    var edgePairs = 0;
    var compactFeatureCount = 0;
    var foregroundPixels = 0;
    for (var y = 0; y < probe.height; y++) {
      for (var x = 0; x < probe.width; x++) {
        final current = pixels[y * probe.width + x];
        if (!current.$4) continue;
        foregroundPixels++;
        final currentLab = _toLab((current.$1, current.$2, current.$3));
        var highContrastNeighbours = 0;
        for (final offset in const [(1, 0), (0, 1)]) {
          final nx = x + offset.$1;
          final ny = y + offset.$2;
          if (nx >= probe.width || ny >= probe.height) continue;
          final next = pixels[ny * probe.width + nx];
          if (!next.$4) continue;
          edgePairs++;
          final delta = _deltaE(
            currentLab,
            _toLab((next.$1, next.$2, next.$3)),
          );
          if (delta >= 17) edgeCount++;
          if (delta >= 30) highContrastNeighbours++;
        }
        if (highContrastNeighbours > 0) compactFeatureCount++;
      }
    }
    final edgeDensity = edgePairs == 0 ? 0.0 : edgeCount / edgePairs;
    final featureDensity = foregroundPixels == 0
        ? 0.0
        : compactFeatureCount / foregroundPixels;
    if (coreColors <= 14 && edgeDensity <= .25 && featureDensity <= .38) {
      return SubjectComplexity.simple;
    }
    if (coreColors <= 32 && edgeDensity <= .43) {
      return SubjectComplexity.medium;
    }
    return SubjectComplexity.complex;
  }

  static int _median(List<int> values) {
    values.sort();
    return values[values.length ~/ 2];
  }

  /// Counts extra sizeable connected regions of prominent colors beyond one
  /// component per color. Repeated, spatially separated subject-color regions
  /// provide a general multi-part complexity signal without face detection or
  /// image-specific rules. Tiny anti-alias/noise components are ignored.
  static int _spatiallySeparatedColorRegions(img.Image source) {
    const probeEdge = 80;
    final longest = math.max(source.width, source.height);
    final probe = longest > probeEdge
        ? img.copyResize(
            source,
            width: math.max(1, (source.width * probeEdge / longest).round()),
            height: math.max(1, (source.height * probeEdge / longest).round()),
            interpolation: img.Interpolation.nearest,
          )
        : source;
    final labels = List<int>.filled(probe.width * probe.height, -1);
    final counts = <int, int>{};
    final reusable = probe.getPixel(0, 0);
    for (var y = 0; y < probe.height; y++) {
      for (var x = 0; x < probe.width; x++) {
        final pixel = probe.getPixel(x, y, reusable);
        if (pixel.a.toInt() <= 8) continue;
        final key =
            ((pixel.r.toInt() >> 4) << 8) |
            ((pixel.g.toInt() >> 4) << 4) |
            (pixel.b.toInt() >> 4);
        labels[y * probe.width + x] = key;
        counts.update(key, (value) => value + 1, ifAbsent: () => 1);
      }
    }
    final visible = labels.where((value) => value >= 0).length;
    if (visible == 0) return 0;
    final minimumColorMass = math.max(4, (visible * .02).ceil());
    final minimumComponent = math.max(4, (visible * .005).ceil());
    final prominent = counts.entries
        .where((entry) => entry.value >= minimumColorMass)
        .map((entry) => entry.key)
        .toList(growable: false);
    if (prominent.isEmpty) return 0;
    final prominentSet = prominent.toSet();
    final visited = List<bool>.filled(labels.length, false);
    var sizeableComponents = 0;
    for (var start = 0; start < labels.length; start++) {
      final key = labels[start];
      if (!prominentSet.contains(key) || visited[start]) continue;
      visited[start] = true;
      final queue = <int>[start];
      for (var cursor = 0; cursor < queue.length; cursor++) {
        final index = queue[cursor];
        final x = index % probe.width;
        final y = index ~/ probe.width;
        for (final next in <int>[
          if (x > 0) index - 1,
          if (x + 1 < probe.width) index + 1,
          if (y > 0) index - probe.width,
          if (y + 1 < probe.height) index + probe.width,
        ]) {
          if (!visited[next] && labels[next] == key) {
            visited[next] = true;
            queue.add(next);
          }
        }
      }
      if (queue.length >= minimumComponent) sizeableComponents++;
    }
    return (sizeableComponents - prominent.length).clamp(0, 8);
  }

  static (double, double, double) _toLab((int, int, int) rgb) {
    double linear(int value) {
      final normalized = value / 255;
      return normalized <= .04045
          ? normalized / 12.92
          : math.pow((normalized + .055) / 1.055, 2.4).toDouble();
    }

    final r = linear(rgb.$1);
    final g = linear(rgb.$2);
    final b = linear(rgb.$3);
    final x = (r * .4124564 + g * .3575761 + b * .1804375) / .95047;
    final y = r * .2126729 + g * .7151522 + b * .072175;
    final z = (r * .0193339 + g * .119192 + b * .9503041) / 1.08883;
    double f(double value) => value > .008856451679
        ? math.pow(value, 1 / 3).toDouble()
        : 7.787037 * value + 16 / 116;
    final fx = f(x);
    final fy = f(y);
    final fz = f(z);
    return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz));
  }

  static double _deltaE(
    (double, double, double) a,
    (double, double, double) b,
  ) {
    final l = a.$1 - b.$1;
    final x = a.$2 - b.$2;
    final y = a.$3 - b.$3;
    return math.sqrt(l * l + x * x + y * y);
  }
}

class _BorderBackground {
  const _BorderBackground(
    this.color,
    this.nearFraction,
    this.p85Delta, {
    required this.candidate,
    required this.confident,
    required this.diagnostics,
  });

  final (int, int, int) color;
  final double nearFraction;
  final double p85Delta;
  final bool candidate;
  final bool confident;
  final Map<String, Object?> diagnostics;
}

class _BackgroundFloodResult {
  const _BackgroundFloodResult(this.mask, this.diagnostics);

  final Uint8List mask;
  final Map<String, Object?> diagnostics;
}

class _DistributedPatternCheck {
  const _DistributedPatternCheck({
    required this.matches,
    required this.diagnostics,
  });

  final bool matches;
  final Map<String, Object?> diagnostics;

  Map<String, Object?> toJson() => <String, Object?>{
    ...diagnostics,
    'matches': matches,
  };
}

class _SpatialForegroundAnalysis {
  const _SpatialForegroundAnalysis({
    required this.foregroundMask,
    required this.distributedPatternCheck,
    required this.diagnostics,
  });

  final Uint8List foregroundMask;
  final _DistributedPatternCheck distributedPatternCheck;
  final Map<String, Object?> diagnostics;
}
