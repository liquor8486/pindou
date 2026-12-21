import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/color_merge_strength.dart';

class AppSettings extends ChangeNotifier {
  AppSettings.memory() : _store = null;

  AppSettings._(this._store);

  static const _themeKey = 'settings.theme';
  static const _mergeStrengthKey = 'settings.colorMergeStrength';

  final SharedPreferences? _store;
  ThemeMode _themeMode = ThemeMode.system;
  ColorMergeStrength _colorMergeStrength = ColorMergeStrength.balanced;

  ThemeMode get themeMode => _themeMode;
  ColorMergeStrength get colorMergeStrength => _colorMergeStrength;

  static Future<AppSettings> load() async {
    try {
      final store = await SharedPreferences.getInstance();
      final settings = AppSettings._(store);
      final theme = store.get(_themeKey);
      final mergeStrength = store.get(_mergeStrengthKey);
      settings._themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == theme,
        orElse: () => ThemeMode.system,
      );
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

  Future<void> setColorMergeStrength(ColorMergeStrength strength) async {
    _colorMergeStrength = strength;
    notifyListeners();
    if (await _store?.setString(_mergeStrengthKey, strength.name) == false) {
      throw StateError('无法保存颜色合并设置');
    }
  }
}
