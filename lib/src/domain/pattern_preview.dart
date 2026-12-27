import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'bead_color.dart';
import 'pattern_exporter.dart';
import 'pattern_sheet.dart';

const int _previewCacheLimit = 3;
final LinkedHashMap<String, Uint8List> _previewCache =
    LinkedHashMap<String, Uint8List>();

/// Renders the same labeled raster used by PNG export, off the UI isolate.
Future<Uint8List> renderPatternPreview(
  PatternSheet sheet, {
  bool showColorCodes = false,
  String? highlightedColorCode,
}) async {
  final key = _previewKey(sheet, showColorCodes, highlightedColorCode);
  final cached = _previewCache.remove(key);
  if (cached != null) {
    _previewCache[key] = cached;
    return cached;
  }

  final pixelsPerCell = sheet.size >= 68
      ? 24
      : sheet.size >= 42
      ? 34
      : 44;
  final bytes = await compute<Map<String, Object?>, Uint8List>(
    _renderPreviewInBackground,
    <String, Object?>{
      'width': sheet.width,
      'height': sheet.height,
      'cellPixels': pixelsPerCell,
      'showColorCodes': showColorCodes,
      'highlightedColorCode': highlightedColorCode,
      'cells': sheet.cells.map((color) => color?.code).toList(growable: false),
      'palette': sheet.palette.map(_colorToValues).toList(growable: false),
    },
  );
  _previewCache[key] = bytes;
  while (_previewCache.length > _previewCacheLimit) {
    _previewCache.remove(_previewCache.keys.first);
  }
  return bytes;
}

String _previewKey(
  PatternSheet sheet,
  bool showColorCodes,
  String? highlightedColorCode,
) {
  final values = <String>[
    'codes=$showColorCodes',
    'highlight=${highlightedColorCode ?? '-'}',
    '${sheet.width}x${sheet.height}',
    ...sheet.cells.map((color) => color?.code ?? '-'),
    ...sheet.palette.map((color) => '${color.code}:${color.hex}'),
  ];
  return values.join('|');
}

List<Object?> _colorToValues(BeadColor color) => <Object?>[
  color.code,
  color.series,
  color.hex,
  color.red,
  color.green,
  color.blue,
];

Uint8List _renderPreviewInBackground(Map<String, Object?> message) {
  final colors = (message['palette']! as List<Object?>)
      .map((row) {
        final values = row! as List<Object?>;
        return BeadColor(
          code: values[0]! as String,
          series: values[1]! as String,
          hex: values[2]! as String,
          red: values[3]! as int,
          green: values[4]! as int,
          blue: values[5]! as int,
        );
      })
      .toList(growable: false);
  final byCode = {for (final color in colors) color.code: color};
  final codes = message['cells']! as List<Object?>;
  final sheet = PatternSheet(
    width: message['width']! as int,
    height: message['height']! as int,
    cells: codes
        .map((code) => code == null ? null : byCode[code as String])
        .toList(growable: false),
    palette: colors,
  );
  return PatternExporter.render(
    sheet,
    cellPixels: message['cellPixels']! as int,
    showColorCodes: message['showColorCodes'] == true,
    highlightedColorCode: message['highlightedColorCode'] as String?,
  );
}
