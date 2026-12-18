import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/color_merge_strength.dart';

class AppSettings extends ChangeNotifier {
  AppSettings.memory() : _store = null;

  AppSettings._(this._store);

  static const gridSizes = [29, 52, 104];
  static const minColors = 8;
  static const maxColors = 221;
  static const _themeKey = 'settings.theme';
  static const _sizeKey = 'settings.gridSize';
  static const _colorKey = 'settings.colorLimit';
  static const _mergeStrengthKey = 'settings.colorMergeStrength';

  final SharedPreferences? _store;
  ThemeMode _themeMode = ThemeMode.system;
  int _gridSize = 52;
  int? _customColorLimit;
  ColorMergeStrength _colorMergeStrength = ColorMergeStrength.balanced;

  ThemeMode get themeMode => _themeMode;
  int get gridSize => _gridSize;
  int get colorLimit => colorLimitFor(_gridSize);
  bool get hasCustomColorLimit => _customColorLimit != null;
  ColorMergeStrength get colorMergeStrength => _colorMergeStrength;

  static int defaultColorLimitFor(int size) => switch (size) {
    29 => 20,
    52 => 28,
    104 => 48,
    _ => 24,
  };

  int colorLimitFor(int size) =>
      _customColorLimit ?? defaultColorLimitFor(size);

  static Future<AppSettings> load() async {
    try {
      final store = await SharedPreferences.getInstance();
      final settings = AppSettings._(store);
      final theme = store.get(_themeKey);
      final size = store.get(_sizeKey);
      final limit = store.get(_colorKey);
      final mergeStrength = store.get(_mergeStrengthKey);
      settings._themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == theme,
        orElse: () => ThemeMode.system,
      );
      if (size is int && gridSizes.contains(size)) {
        settings._gridSize = size;
      }
      if (limit is int) {
        settings._customColorLimit = limit.clamp(minColors, maxColors);
      }
      settings._colorMergeStrength = ColorMergeStrength.values.firstWhere(
        (strength) => strength.name == mergeStrength,
        orElse: () => ColorMergeStrength.balanced,
      );
      return settings;
    } catch (_) {
      return AppSettings.memory();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    if (await _store?.setString(_themeKey, mode.name) == false) {
      throw StateError('无法保存主题外观');
    }
  }

  Future<void> setGridSize(int size) async {
    if (!gridSizes.contains(size)) return;
    _gridSize = size;
    notifyListeners();
    if (await _store?.setInt(_sizeKey, size) == false) {
      throw StateError('无法保存默认网格尺寸');
    }
  }

  Future<void> setColorLimit(int limit) async {
    _customColorLimit = limit.clamp(minColors, maxColors);
    notifyListeners();
    if (await _store?.setInt(_colorKey, _customColorLimit!) == false) {
      throw StateError('无法保存默认颜色上限');
    }
  }

  Future<void> setColorMergeStrength(ColorMergeStrength strength) async {
    _colorMergeStrength = strength;
    notifyListeners();
    if (await _store?.setString(_mergeStrengthKey, strength.name) == false) {
      throw StateError('无法保存颜色合并设置');
    }
  }
}
