import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image/src/font/arial_14.dart' show arial14;
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/pattern_generator.dart';
import 'package:pindou/src/domain/pattern_sheet.dart';

import 'support/legacy_pattern_generator.dart';

const _types = <String>[
  '像素画',
  '扁平插画',
  '真人头像（合成）',
  '宠物',
  '风景',
  '食物',
  '动漫',
  '文字图',
  '夜景',
  '纯色产品图',
];

const _typeLabels = <String>[
  '01 pixel art',
  '02 flat art',
  '03 portrait',
  '04 pet',
  '05 landscape',
  '06 food',
  '07 anime',
  '08 text',
  '09 night',
  '10 product',
];

const _basePalette = <BeadColor>[
  BeadColor(
    code: 'BG',
    series: 'benchmark',
    hex: '#F1E2C5',
    red: 241,
    green: 226,
    blue: 197,
  ),
  BeadColor(
    code: 'SKY',
    series: 'benchmark',
    hex: '#78AEDD',
    red: 120,
    green: 174,
    blue: 221,
  ),
  BeadColor(
    code: 'GREEN',
    series: 'benchmark',
    hex: '#52854A',
    red: 82,
    green: 133,
    blue: 74,
  ),
  BeadColor(
    code: 'BROWN',
    series: 'benchmark',
    hex: '#8A5B3B',
    red: 138,
    green: 91,
    blue: 59,
  ),
  BeadColor(
    code: 'DARK',
    series: 'benchmark',
    hex: '#211F2B',
    red: 33,
    green: 31,
    blue: 43,
  ),
  BeadColor(
    code: 'WHITE',
    series: 'benchmark',
    hex: '#FFFBEF',
    red: 255,
    green: 251,
    blue: 239,
  ),
  BeadColor(
    code: 'RED',
    series: 'benchmark',
    hex: '#CE4944',
    red: 206,
    green: 73,
    blue: 68,
  ),
  BeadColor(
    code: 'PINK',
    series: 'benchmark',
    hex: '#E994A5',
    red: 233,
    green: 148,
    blue: 165,
  ),
  BeadColor(
    code: 'GOLD',
    series: 'benchmark',
    hex: '#E5B642',
    red: 229,
    green: 182,
    blue: 66,
  ),
  BeadColor(
    code: 'SKIN',
    series: 'benchmark',
    hex: '#D69A70',
    red: 214,
    green: 154,
    blue: 112,
  ),
  BeadColor(
    code: 'NAVY',
    series: 'benchmark',
    hex: '#354B73',
    red: 53,
    green: 75,
    blue: 115,
  ),
  BeadColor(
    code: 'GRAY',
    series: 'benchmark',
    hex: '#858C98',
    red: 133,
    green: 140,
    blue: 152,
  ),
];

void main() {
  test('10 synthetic scene classes improve aggregate grid metrics', () async {
    final rows = <Map<String, Object?>>[];
    final captures = <(String, int, PatternSheet, PatternSheet)>[];

    for (final size in [29, 52]) {
      for (var typeIndex = 0; typeIndex < _types.length; typeIndex++) {
        final fixture = _makeFixture(typeIndex, size);
        final legacy = LegacyPatternGenerator.generate(
          imageBytes: fixture.bytes,
          size: size,
          colors: fixture.colors,
          maxColors: fixture.colors.length,
        );
        final current = PatternGenerator.generate(
          imageBytes: fixture.bytes,
          size: size,
          colors: fixture.colors,
          maxColors: fixture.colors.length,
        );
        final before = _measure(legacy, fixture.reference, size);
        final after = _measure(current, fixture.reference, size);
        expect(
          (after['accuracyPercent']! as num).toDouble(),
          greaterThanOrEqualTo((before['accuracyPercent']! as num).toDouble()),
          reason:
              '${_types[typeIndex]} ${size}x$size regressed in grid accuracy',
        );
        expect(
          after['isolatedErrors']! as int,
          lessThanOrEqualTo(before['isolatedErrors']! as int),
          reason:
              '${_types[typeIndex]} ${size}x$size regressed in isolated noise',
        );
        expect(
          after['paletteColors']! as int,
          lessThanOrEqualTo(before['paletteColors']! as int),
          reason: '${_types[typeIndex]} ${size}x$size increased palette size',
        );
        rows.add({
          'type': _types[typeIndex],
          'grid': '${size}x$size',
          'legacy': before,
          'optimized': after,
        });
        if (size == 29) {
          captures.add((_types[typeIndex], size, legacy, current));
        }
      }
    }

    final oldSpecks = rows.fold<int>(
      0,
      (sum, row) => sum + ((row['legacy']! as Map)['isolatedErrors']! as int),
    );
    final newSpecks = rows.fold<int>(
      0,
      (sum, row) =>
          sum + ((row['optimized']! as Map)['isolatedErrors']! as int),
    );
    final oldAccuracy = _meanAccuracy(rows, 'legacy');
    final newAccuracy = _meanAccuracy(rows, 'optimized');
    final oldColors = _meanColors(rows, 'legacy');
    final newColors = _meanColors(rows, 'optimized');

    expect(oldSpecks, greaterThan(0));
    expect(newSpecks, lessThan(oldSpecks));
    expect(newAccuracy, greaterThanOrEqualTo(oldAccuracy));
    expect(newColors, lessThanOrEqualTo(oldColors));

    final outputDirectory = Platform.environment['PINDOU_BENCHMARK_OUTPUT'];
    if (outputDirectory != null && outputDirectory.isNotEmpty) {
      final directory = Directory(outputDirectory)..createSync(recursive: true);
      File('${directory.path}/synthetic-grid-metrics.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'scope': 'synthetic only; reference labels are generated by construction, not human annotations',
          'rows': rows,
          'aggregate': {
            'meanAccuracyBeforePercent': oldAccuracy,
            'meanAccuracyAfterPercent': newAccuracy,
            'isolatedReferenceMismatchBefore': oldSpecks,
            'isolatedReferenceMismatchAfter': newSpecks,
            'meanPaletteColorsBefore': oldColors,
            'meanPaletteColorsAfter': newColors,
          },
        }),
      );
      _writeContactSheet(directory, captures);
    }
  });

  test('104x104 synthetic generation timing is measured against v0.2.6', () {
    final fixture = _makeFixture(1, 104);
    final durations = <String, List<int>>{'v0.2.6': [], 'v0.2.7': []};
    for (var repeat = 0; repeat < 4; repeat++) {
      final oldClock = Stopwatch()..start();
      LegacyPatternGenerator.generate(
        imageBytes: fixture.bytes,
        size: 104,
        colors: fixture.colors,
        maxColors: fixture.colors.length,
      );
      oldClock.stop();
      final newClock = Stopwatch()..start();
      PatternGenerator.generate(
        imageBytes: fixture.bytes,
        size: 104,
        colors: fixture.colors,
        maxColors: fixture.colors.length,
      );
      newClock.stop();
      if (repeat > 0) {
        durations['v0.2.6']!.add(oldClock.elapsedMilliseconds);
        durations['v0.2.7']!.add(newClock.elapsedMilliseconds);
      }
    }
    final oldMedian = _medianDuration(durations['v0.2.6']!);
    final newMedian = _medianDuration(durations['v0.2.7']!);
    final outputDirectory = Platform.environment['PINDOU_BENCHMARK_OUTPUT'];
    if (outputDirectory != null && outputDirectory.isNotEmpty) {
      final file = File('$outputDirectory/synthetic-grid-metrics.json');
      final report =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      report['generationTiming104x104Ms'] = {
        'runs': 3,
        'v0.2.6Median': oldMedian,
        'v0.2.7Median': newMedian,
        'ratio': oldMedian == 0 ? null : newMedian / oldMedian,
        'fixture': 'synthetic flat illustration, 312x312 source',
      };
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(report),
      );
    }
    expect(
      newMedian,
      lessThanOrEqualTo((oldMedian * 1.5).ceil()),
      reason:
          '104×104 median time $newMedian ms exceeded 1.5× legacy $oldMedian ms',
    );
  });
}

int _medianDuration(List<int> values) {
  final sorted = List<int>.from(values)..sort();
  return sorted[sorted.length ~/ 2];
}

double _meanAccuracy(List<Map<String, Object?>> rows, String key) =>
    rows.fold<double>(
      0,
      (sum, row) =>
          sum + ((row[key]! as Map)['accuracyPercent']! as num).toDouble(),
    ) /
    rows.length;

double _meanColors(List<Map<String, Object?>> rows, String key) =>
    rows.fold<double>(
      0,
      (sum, row) => sum + ((row[key]! as Map)['paletteColors']! as int),
    ) /
    rows.length;

Map<String, Object?> _measure(
  PatternSheet sheet,
  List<String> reference,
  int size,
) {
  var correct = 0;
  var isolated = 0;
  for (var row = 0; row < size; row++) {
    for (var column = 0; column < size; column++) {
      final index = row * size + column;
      final actual = sheet.cells[index]?.code ?? '-';
      final expected = reference[index];
      if (actual == expected) {
        correct++;
        continue;
      }
      if (expected == 'BG' &&
          row > 0 &&
          column > 0 &&
          row + 1 < size &&
          column + 1 < size) {
        final neighbors = [
          reference[index - size],
          reference[index - 1],
          reference[index + 1],
          reference[index + size],
        ];
        if (neighbors.every((code) => code == expected)) isolated++;
      }
    }
  }
  return {
    'isolatedErrors': isolated,
    'paletteColors': sheet.inventory.length,
    'accuracyPercent': correct * 100.0 / reference.length,
  };
}

class _Fixture {
  const _Fixture(this.bytes, this.reference, this.colors);
  final Uint8List bytes;
  final List<String> reference;
  final List<BeadColor> colors;
}

_Fixture _makeFixture(int typeIndex, int size) {
  final labels = List<int>.filled(size * size, 0);
  bool ellipse(
    double x,
    double y,
    double cx,
    double cy,
    double rx,
    double ry,
  ) => math.pow((x - cx) / rx, 2) + math.pow((y - cy) / ry, 2) <= 1;
  bool rect(
    double x,
    double y,
    double left,
    double top,
    double right,
    double bottom,
  ) => x >= left && x <= right && y >= top && y <= bottom;
  bool triangle(
    double x,
    double y,
    double cx,
    double top,
    double halfWidth,
    double bottom,
  ) {
    if (y < top || y > bottom) return false;
    final half = halfWidth * (y - top) / (bottom - top);
    return x >= cx - half && x <= cx + half;
  }

  for (var row = 0; row < size; row++) {
    for (var column = 0; column < size; column++) {
      final x = (column + .5) / size;
      final y = (row + .5) / size;
      var color = 0;
      switch (typeIndex) {
        case 0: // Original, low-colour pixel-art characters.
          if (ellipse(x, y, .30, .55, .19, .24) ||
              rect(x, y, .23, .17, .27, .42) ||
              rect(x, y, .32, .15, .36, .42)) {
            color = 5;
          }
          if (ellipse(x, y, .70, .59, .22, .25) ||
              ellipse(x, y, .56, .38, .07, .08) ||
              ellipse(x, y, .84, .38, .07, .08)) {
            color = 3;
          }
          if (ellipse(x, y, .26, .52, .025, .025) ||
              ellipse(x, y, .68, .55, .025, .025)) {
            color = 4;
          }
          if (ellipse(x, y, .34, .62, .035, .025) ||
              ellipse(x, y, .76, .67, .035, .025)) {
            color = 7;
          }
          break;
        case 1: // Flat vector-like landscape illustration.
          color = y > .73 ? 2 : 1;
          if (ellipse(x, y, .77, .22, .10, .10)) color = 8;
          if (triangle(x, y, .33, .32, .30, .78)) color = 3;
          if (triangle(x, y, .62, .40, .29, .78)) color = 10;
          break;
        case 2: // Synthetic portrait.
          color = 11;
          if (ellipse(x, y, .50, .47, .24, .33)) color = 9;
          if (ellipse(x, y, .50, .25, .25, .15)) color = 4;
          if (rect(x, y, .25, .23, .31, .52) ||
              rect(x, y, .68, .23, .75, .52)) {
            color = 4;
          }
          if (ellipse(x, y, .42, .46, .025, .022) ||
              ellipse(x, y, .58, .46, .025, .022)) {
            color = 4;
          }
          if (y > .73 && ellipse(x, y, .50, .91, .38, .25)) color = 10;
          break;
        case 3: // Pet face.
          if (ellipse(x, y, .50, .52, .30, .33)) color = 5;
          if (ellipse(x, y, .28, .30, .13, .19) ||
              ellipse(x, y, .72, .30, .13, .19)) {
            color = 3;
          }
          if (ellipse(x, y, .40, .50, .025, .025) ||
              ellipse(x, y, .60, .50, .025, .025)) {
            color = 4;
          }
          if (ellipse(x, y, .50, .61, .10, .07)) color = 9;
          if (ellipse(x, y, .46, .60, .025, .018) ||
              ellipse(x, y, .54, .60, .025, .018)) {
            color = 4;
          }
          break;
        case 4: // Landscape with mountain ridges and a sun.
          color = y > .68 ? 2 : 1;
          if (ellipse(x, y, .78, .20, .09, .09)) color = 8;
          if (triangle(x, y, .28, .28, .34, .76)) color = 3;
          if (triangle(x, y, .68, .38, .35, .76)) color = 10;
          break;
        case 5: // Food on a plate.
          if (ellipse(x, y, .50, .56, .38, .31)) color = 5;
          if (ellipse(x, y, .50, .52, .23, .20)) color = 6;
          if (ellipse(x, y, .50, .31, .14, .06)) color = 2;
          if (ellipse(x, y, .41, .51, .025, .025) ||
              ellipse(x, y, .57, .57, .025, .025)) {
            color = 8;
          }
          break;
        case 6: // Anime-style face and hair.
          color = 1;
          if (ellipse(x, y, .50, .55, .25, .30)) color = 9;
          if (ellipse(x, y, .50, .31, .29, .19) ||
              triangle(x, y, .32, .20, .12, .53) ||
              triangle(x, y, .68, .20, .12, .53)) {
            color = 4;
          }
          if (ellipse(x, y, .41, .52, .035, .05) ||
              ellipse(x, y, .59, .52, .035, .05)) {
            color = 10;
          }
          if (ellipse(x, y, .34, .63, .04, .025) ||
              ellipse(x, y, .66, .63, .04, .025)) {
            color = 7;
          }
          break;
        case 7: // Text-like poster strokes.
          color = 5;
          if (rect(x, y, .14, .24, .20, .76) ||
              rect(x, y, .22, .24, .29, .31) ||
              rect(x, y, .22, .46, .29, .53) ||
              rect(x, y, .22, .69, .29, .76) ||
              rect(x, y, .37, .24, .42, .76) ||
              rect(x, y, .50, .24, .55, .76) ||
              rect(x, y, .55, .24, .66, .30) ||
              rect(x, y, .61, .30, .66, .70) ||
              rect(x, y, .55, .70, .66, .76) ||
              rect(x, y, .73, .24, .78, .76)) {
            color = 4;
          }
          break;
        case 8: // Night city and isolated stars.
          color = 4;
          if (y > .60 && x < .28) color = 10;
          if (y > .48 && x >= .28 && x < .53) color = 10;
          if (y > .66 && x >= .53 && x < .76) color = 10;
          if (y > .54 && x >= .76) color = 10;
          if (ellipse(x, y, .78, .20, .09, .09) ||
              ellipse(x, y, .18, .19, .018, .018) ||
              ellipse(x, y, .42, .13, .018, .018) ||
              ellipse(x, y, .62, .28, .018, .018)) {
            color = 8;
          }
          break;
        case 9: // Product silhouette on a plain backdrop.
          if (rect(x, y, .29, .18, .71, .82)) color = 6;
          if (rect(x, y, .35, .28, .65, .60)) color = 5;
          if (rect(x, y, .39, .38, .61, .42) ||
              rect(x, y, .39, .48, .58, .52)) {
            color = 11;
          }
          if (rect(x, y, .42, .12, .58, .20)) color = 4;
          break;
      }
      labels[row * size + column] = color;
    }
  }

  final backgroundIndex = typeIndex == 1 || typeIndex == 4
      ? 1
      : typeIndex == 2
      ? 11
      : typeIndex == 7
      ? 5
      : typeIndex == 8
      ? 4
      : 0;
  final bg = _basePalette[backgroundIndex];
  final shift = bg.red > 238 ? -18 : 18;
  final noise = BeadColor(
    code: 'NOISE',
    series: 'benchmark',
    hex: '#000000',
    red: (bg.red + shift).clamp(0, 255),
    green: (bg.green + shift).clamp(0, 255),
    blue: (bg.blue + shift).clamp(0, 255),
  );
  final colors = [..._basePalette, noise];
  final noiseCells = <int>{};
  for (var row = 1; row < size - 1; row++) {
    for (var column = 1; column < size - 1; column++) {
      final index = row * size + column;
      if (labels[index] != backgroundIndex ||
          labels[index - size] != backgroundIndex ||
          labels[index - 1] != backgroundIndex ||
          labels[index + 1] != backgroundIndex ||
          labels[index + size] != backgroundIndex) {
        continue;
      }
      if ((row * 17 + column * 31 + typeIndex) % 97 == 0) noiseCells.add(index);
    }
  }
  // Ensure a reproducible minimum of isolated, low-contrast background dots.
  if (noiseCells.length < 3) {
    for (
      var index = size * size ~/ 2;
      index < labels.length && noiseCells.length < 3;
      index++
    ) {
      final row = index ~/ size;
      final column = index % size;
      if (row == 0 || column == 0 || row + 1 == size || column + 1 == size) {
        continue;
      }
      if (labels[index] == backgroundIndex &&
          labels[index - size] == backgroundIndex &&
          labels[index - 1] == backgroundIndex &&
          labels[index + 1] == backgroundIndex &&
          labels[index + size] == backgroundIndex) {
        noiseCells.add(index);
      }
    }
  }

  const scale = 3;
  final source = img.Image(
    width: size * scale,
    height: size * scale,
    numChannels: 4,
  );
  for (var row = 0; row < size; row++) {
    for (var column = 0; column < size; column++) {
      final index = row * size + column;
      final codeIndex = noiseCells.contains(index)
          ? colors.length - 1
          : labels[index];
      final base = colors[codeIndex];
      for (var dy = 0; dy < scale; dy++) {
        for (var dx = 0; dx < scale; dx++) {
          final jitter = typeIndex == 0
              ? 0
              : ((column * 7 + row * 11 + dx * 3 + dy * 5) % 5) - 2;
          source.setPixelRgba(
            column * scale + dx,
            row * scale + dy,
            (base.red + jitter).clamp(0, 255),
            (base.green + jitter).clamp(0, 255),
            (base.blue + jitter).clamp(0, 255),
            255,
          );
        }
      }
    }
  }
  return _Fixture(Uint8List.fromList(img.encodePng(source)), [
    for (final index in labels) _basePalette[index].code,
  ], colors);
}

void _writeContactSheet(
  Directory directory,
  List<(String, int, PatternSheet, PatternSheet)> captures,
) {
  const cellSize = 3;
  const panelsPerRow = 2;
  const gap = 8;
  const panelWidth = 29 * cellSize;
  const panelHeight = 29 * cellSize;
  const labelHeight = 32;
  const groupGap = 12;
  final image = img.Image(
    width: panelsPerRow * (panelWidth * 2 + gap) + groupGap + gap * 2,
    height: 5 * (panelHeight + labelHeight + gap) + gap,
    numChannels: 4,
  );
  img.fill(image, color: img.ColorRgba8(248, 246, 239, 255));
  for (var index = 0; index < captures.length; index++) {
    final (_, _, before, after) = captures[index];
    final groupX =
        gap + (index % panelsPerRow) * (panelWidth * 2 + gap + groupGap);
    final groupY =
        gap + (index ~/ panelsPerRow) * (panelHeight + labelHeight + gap);
    img.drawString(
      image,
      _typeLabels[index],
      font: arial14,
      x: groupX,
      y: groupY,
      color: img.ColorRgb8(40, 53, 43),
    );
    img.drawString(
      image,
      'v0.2.6',
      font: arial14,
      x: groupX,
      y: groupY + 15,
      color: img.ColorRgb8(40, 53, 43),
    );
    img.drawString(
      image,
      'v0.2.7',
      font: arial14,
      x: groupX + panelWidth + gap,
      y: groupY + 15,
      color: img.ColorRgb8(40, 53, 43),
    );
    _paintSheet(image, before, groupX, groupY + labelHeight, cellSize);
    _paintSheet(
      image,
      after,
      groupX + panelWidth + gap,
      groupY + labelHeight,
      cellSize,
    );
  }
  File('${directory.path}/synthetic-v0.2.7-before-after.png')
      .writeAsBytesSync(img.encodePng(image));
}

void _paintSheet(
  img.Image canvas,
  PatternSheet sheet,
  int x,
  int y,
  int cellSize,
) {
  for (var row = 0; row < sheet.size; row++) {
    for (var column = 0; column < sheet.size; column++) {
      final bead = sheet.colorAt(row, column);
      img.fillRect(
        canvas,
        x1: x + column * cellSize,
        y1: y + row * cellSize,
        x2: x + (column + 1) * cellSize - 1,
        y2: y + (row + 1) * cellSize - 1,
        color: bead == null
            ? img.ColorRgba8(0, 0, 0, 0)
            : img.ColorRgba8(bead.red, bead.green, bead.blue, 255),
        alphaBlend: false,
      );
    }
  }
}
