import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'pattern_record.dart';

abstract interface class PatternLocalDataSource {
  Future<List<PatternRecord>> readAll();
  Future<void> writeAll(Iterable<PatternRecord> records);
}

class JsonPatternLocalDataSource implements PatternLocalDataSource {
  JsonPatternLocalDataSource(this._file);

  final File _file;

  static Future<JsonPatternLocalDataSource> open() async {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    return JsonPatternLocalDataSource(
      File('${directory.path}${Platform.pathSeparator}patterns.json'),
    );
  }

  @override
  Future<List<PatternRecord>> readAll() async {
    if (!await _file.exists()) return <PatternRecord>[];
    final content = await _file.readAsString();
    if (content.trim().isEmpty) return <PatternRecord>[];
    final decoded = jsonDecode(content);
    if (decoded is! List) throw const FormatException('本地图纸缓存格式无效');
    return decoded
        .whereType<Map>()
        .map(
          (item) =>
              PatternRecord.fromLocalJson(Map<String, dynamic>.from(item)),
        )
        .toList(growable: false);
  }

  @override
  Future<void> writeAll(Iterable<PatternRecord> records) async {
    await _file.parent.create(recursive: true);
    final temporary = File('${_file.path}.tmp');
    await temporary.writeAsString(
      jsonEncode(
        records.map((record) => record.toLocalJson()).toList(growable: false),
      ),
      flush: true,
    );
    if (await _file.exists()) await _file.delete();
    await temporary.rename(_file.path);
  }
}

class MemoryPatternLocalDataSource implements PatternLocalDataSource {
  MemoryPatternLocalDataSource([Iterable<PatternRecord> initial = const []])
    : _records = List.of(initial);

  List<PatternRecord> _records;

  @override
  Future<List<PatternRecord>> readAll() async => List.of(_records);

  @override
  Future<void> writeAll(Iterable<PatternRecord> records) async =>
      _records = List.of(records);
}
