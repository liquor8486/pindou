import '../domain/bead_color.dart';
import '../domain/pattern_sheet.dart';

enum PatternSyncStatus { localOnly, pending, synced, failed }

class PatternRecord {
  const PatternRecord({
    required this.id,
    required this.userId,
    required this.name,
    int? gridSize,
    int? width,
    int? height,
    required this.cells,
    required this.colorCounts,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
    required this.syncStatus,
    required this.lastSyncError,
  }) : gridSize = gridSize ?? width ?? 0,
       width = width ?? gridSize ?? 0,
       height = height ?? gridSize ?? 0;

  final String id;

  /// The local owner. Null means the pattern was created before sign-in and
  /// has not yet been claimed by an account.
  final String? userId;
  final String name;

  /// Legacy field retained for older local/remote records and app builds.
  final int gridSize;
  final int width;
  final int height;
  final List<String?> cells;
  final Map<String, int> colorCounts;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final PatternSyncStatus syncStatus;
  final String? lastSyncError;

  int get beadCount => colorCounts.values.fold(0, (sum, count) => sum + count);

  PatternRecord copyWith({
    String? userId,
    bool clearUserId = false,
    String? name,
    int? gridSize,
    int? width,
    int? height,
    List<String?>? cells,
    Map<String, int>? colorCounts,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    PatternSyncStatus? syncStatus,
    String? lastSyncError,
    bool clearLastSyncError = false,
  }) {
    return PatternRecord(
      id: id,
      userId: clearUserId ? null : userId ?? this.userId,
      name: name ?? this.name,
      gridSize: gridSize ?? this.gridSize,
      width: width ?? this.width,
      height: height ?? this.height,
      cells: cells ?? this.cells,
      colorCounts: colorCounts ?? this.colorCounts,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncError: clearLastSyncError
          ? null
          : lastSyncError ?? this.lastSyncError,
    );
  }

  Map<String, dynamic> toLocalJson() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'grid_size': gridSize,
      'width': width,
      'height': height,
      'cells': cells,
      'color_counts': colorCounts,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'deleted_at': deletedAt?.toUtc().toIso8601String(),
      'sync_status': syncStatus.name,
      'last_sync_error': lastSyncError,
    };
  }

  Map<String, dynamic> toRemoteJson({required String remoteUserId}) {
    return {
      'id': id,
      'user_id': remoteUserId,
      'name': name,
      'grid_size': gridSize,
      'width': width,
      'height': height,
      'cells': cells,
      'color_counts': colorCounts,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'deleted_at': deletedAt?.toUtc().toIso8601String(),
    };
  }

  factory PatternRecord.fromLocalJson(Map<String, dynamic> json) {
    return PatternRecord(
      id: _requiredString(json['id']),
      userId: _optionalString(json['user_id']),
      name: _requiredString(json['name']),
      gridSize:
          _optionalInt(json['grid_size']) ?? _optionalInt(json['width']) ?? 0,
      width: _optionalInt(json['width']) ?? _requiredInt(json['grid_size']),
      height: _optionalInt(json['height']) ?? _requiredInt(json['grid_size']),
      cells: _cells(json['cells']),
      colorCounts: _colorCounts(json['color_counts']),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
      deletedAt: _optionalDate(json['deleted_at']),
      syncStatus: _syncStatus(json['sync_status']),
      lastSyncError: _optionalString(json['last_sync_error']),
    );
  }

  factory PatternRecord.fromRemoteJson(Map<String, dynamic> json) {
    return PatternRecord(
      id: _requiredString(json['id']),
      userId: _optionalString(json['user_id']),
      name: _requiredString(json['name']),
      gridSize:
          _optionalInt(json['grid_size']) ?? _optionalInt(json['width']) ?? 0,
      width: _optionalInt(json['width']) ?? _requiredInt(json['grid_size']),
      height: _optionalInt(json['height']) ?? _requiredInt(json['grid_size']),
      cells: _cells(json['cells']),
      colorCounts: _colorCounts(json['color_counts']),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
      deletedAt: _optionalDate(json['deleted_at']),
      syncStatus: PatternSyncStatus.synced,
      lastSyncError: null,
    );
  }

  factory PatternRecord.fromSheet({
    required String id,
    required String? userId,
    required String name,
    required PatternSheet sheet,
    required DateTime now,
    required PatternSyncStatus syncStatus,
  }) {
    return PatternRecord(
      id: id,
      userId: userId,
      name: name,
      gridSize: sheet.width,
      width: sheet.width,
      height: sheet.height,
      cells: sheet.cells.map((color) => color?.code).toList(growable: false),
      colorCounts: Map<String, int>.from(sheet.inventory),
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
      syncStatus: syncStatus,
      lastSyncError: null,
    );
  }

  PatternSheet toSheet(BeadPalette palette) {
    final byCode = {for (final color in palette.colors) color.code: color};
    final mappedCells = cells
        .map((code) => code == null ? null : byCode[code])
        .toList(growable: false);
    final usedCodes = <String>{for (final code in cells) ?code};
    final usedPalette = palette.colors
        .where((color) => usedCodes.contains(color.code))
        .toList(growable: false);
    return PatternSheet(
      width: width,
      height: height,
      cells: mappedCells,
      palette: usedPalette,
    );
  }

  static String _requiredString(Object? value) {
    final string = value?.toString().trim();
    if (string == null || string.isEmpty) {
      throw const FormatException('图纸记录缺少文本字段');
    }
    return string;
  }

  static String? _optionalString(Object? value) => value?.toString();

  static int _requiredInt(Object? value) {
    if (value is int) return value;
    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed == null) throw const FormatException('图纸记录缺少数字字段');
    return parsed;
  }

  static int? _optionalInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  static List<String?> _cells(Object? value) {
    // Legacy entries without cells still have a usable library card.
    if (value is! List) return const [];
    return value.map((cell) => cell?.toString()).toList(growable: false);
  }

  static Map<String, int> _colorCounts(Object? value) {
    if (value is! Map) return const <String, int>{};
    return value.map(
      (key, value) => MapEntry(key.toString(), _requiredInt(value)),
    );
  }

  static DateTime _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) throw const FormatException('图纸记录日期无效');
    return date.toUtc();
  }

  static DateTime? _optionalDate(Object? value) {
    if (value == null) return null;
    return _date(value);
  }

  static PatternSyncStatus _syncStatus(Object? value) {
    return PatternSyncStatus.values.firstWhere(
      (status) => status.name == value?.toString(),
      orElse: () => PatternSyncStatus.localOnly,
    );
  }
}
