import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pindou/src/domain/color_merge_strength.dart';
import 'package:pindou/src/services/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('theme and merge strength preferences persist', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await AppSettings.load();

    expect(settings.themeMode, ThemeMode.system);
    expect(settings.colorMergeStrength, ColorMergeStrength.balanced);

    await settings.setThemeMode(ThemeMode.dark);
    await settings.setColorMergeStrength(ColorMergeStrength.strong);

    final restored = await AppSettings.load();
    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.colorMergeStrength, ColorMergeStrength.strong);
  });

  test('invalid stored values fall back safely', () async {
    SharedPreferences.setMockInitialValues({
      'settings.theme': 'unknown',
      'settings.colorMergeStrength': 'unknown',
      // Old fixed-grid preferences are ignored after the adaptive migration.
      'settings.gridSize': 104,
      'settings.colorLimit': 99,
    });
    final settings = await AppSettings.load();
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.colorMergeStrength, ColorMergeStrength.balanced);
  });
}
