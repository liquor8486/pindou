import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings extends ChangeNotifier {
  AppSettings.memory() : _store = null;

  AppSettings._(this._store);

  static const gridSizes = [29, 52, 104];
  static const minColors = 8;
  static const maxColors = 221;
  static const _themeKey = 'settings.theme';
  static const _sizeKey = 'settings.gridSize';
  static const _colorKey = 'settings.colorLimit';

  final SharedPreferences? _store;
  ThemeMode _themeMode = ThemeMode.system;
  int _gridSize = 52;
  int _colorLimit = 48;

  ThemeMode get themeMode => _themeMode;
  int get gridSize => _gridSize;
  int get colorLimit => _colorLimit;

  static Future<AppSettings> load() async {
    try {
      final store = await SharedPreferences.getInstance();
      final settings = AppSettings._(store);
      final theme = store.get(_themeKey);
      final size = store.get(_sizeKey);
      final limit = store.get(_colorKey);
      settings._themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == theme,
        orElse: () => ThemeMode.system,
      );
      if (size is int && gridSizes.contains(size)) {
        settings._gridSize = size;
      }
      if (limit is int) {
        settings._colorLimit = limit.clamp(minColors, maxColors);
      }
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
    _colorLimit = limit.clamp(minColors, maxColors);
    notifyListeners();
    if (await _store?.setInt(_colorKey, _colorLimit) == false) {
      throw StateError('无法保存默认颜色上限');
    }
  }
}
