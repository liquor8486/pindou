import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;
import 'package:path_provider/path_provider.dart';

import '../data/pattern_record.dart';
import '../domain/bead_color.dart';

typedef ThumbnailKey = ({String id, int revision});

class PatternThumbnailCache {
  PatternThumbnailCache({
    Future<Directory> Function()? cacheDirectory,
    Future<BeadPalette> Function()? loadPalette,
  }) : _cacheDirectory = cacheDirectory ?? getApplicationCacheDirectory,
       _loadPalette = loadPalette ?? BeadPalette.load;

  static final shared = PatternThumbnailCache();

  static ThumbnailKey keyFor(PatternRecord record) =>
      (id: record.id, revision: record.updatedAt.microsecondsSinceEpoch);

  final Future<Directory> Function() _cacheDirectory;
  final Future<BeadPalette> Function() _loadPalette;
  final _recent = <ThumbnailKey, Uint8List?>{};
  final _pending = <ThumbnailKey, Future<Uint8List?>>{};
  Future<Map<String, (int, int, int)>>? _colors;
  Future<Directory?>? _directory;

  Future<Uint8List?> load(PatternRecord record) {
    final key = keyFor(record);
    if (_recent.containsKey(key)) {
      final bytes = _recent.remove(key);
      _recent[key] = bytes;
      return SynchronousFuture(bytes);
    }
    return _pending.putIfAbsent(key, () async {
      final bytes = await _load(record, key);
      _pending.remove(key);
      _recent[key] = bytes;
      if (_recent.length > 128) _recent.remove(_recent.keys.first);
      return bytes;
    });
  }

  Future<Uint8List?> _load(PatternRecord record, ThumbnailKey key) async {
    final width = record.width;
    final height = record.height;
    if (width < 1 ||
        height < 1 ||
        width > 104 ||
        height > 104 ||
        record.cells.length != width * height) {
      return null;
    }
    try {
      final file = await _cacheFile(key);
      if (file != null) {
        try {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) return bytes;
        } on FileSystemException {
          // Missing or unreadable cache entries can be regenerated.
        }
      }

      final colors = await (_colors ??= _loadPalette().then(
        (palette) => {
          for (final color in palette.colors)
            color.code: (color.red, color.green, color.blue),
        },
      ));
      final bytes = await compute(_encodeThumbnail, (
        width: width,
        height: height,
        cells: record.cells,
        colors: colors,
      ), debugLabel: 'Encode pattern thumbnail');
      if (file != null && bytes != null) {
        try {
          final temporary = File('${file.path}.tmp');
          await temporary.writeAsBytes(bytes);
          await temporary.rename(file.path);
        } on FileSystemException {
          // The in-memory preview is still usable if the cache cannot be saved.
        }
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<File?> _cacheFile(ThumbnailKey key) async {
    // Encode IDs so a legacy ID cannot escape the cache directory.
    final id = utf8.encode(key.id);
    if (id.isEmpty || id.length > 80) return null;
    final directory = await (_directory ??= _openDirectory());
    if (directory == null) return null;
    final safeId = id
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return File(
      '${directory.path}${Platform.pathSeparator}$safeId-${key.revision}.png',
    );
  }

  Future<Directory?> _openDirectory() async {
    try {
      final root = await _cacheDirectory();
      final directory = Directory(
        '${root.path}${Platform.pathSeparator}pattern-thumbnails-v1',
      );
      return await directory.create(recursive: true);
    } catch (_) {
      return null;
    }
  }
}

Uint8List? _encodeThumbnail(
  ({
    int width,
    int height,
    List<String?> cells,
    Map<String, (int, int, int)> colors,
  })
  job,
) {
  final preview = image.Image(
    width: job.width,
    height: job.height,
    numChannels: 4,
  );
  var hasColor = false;
  for (var index = 0; index < job.cells.length; index++) {
    final code = job.cells[index];
    if (code == null) continue;
    final rgb = job.colors[code];
    if (rgb == null) return null;
    preview.setPixelRgba(
      index % job.width,
      index ~/ job.width,
      rgb.$1,
      rgb.$2,
      rgb.$3,
      255,
    );
    hasColor = true;
  }
  return hasColor ? image.encodePng(preview) : null;
}
