import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pindou/src/services/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'preferences persist and invalid stored values fall back safely',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await AppSettings.load();

      expect(settings.themeMode, ThemeMode.system);
      expect(settings.gridSize, 52);
      expect(settings.colorLimit, 48);

      await settings.setThemeMode(ThemeMode.dark);
      await settings.setGridSize(104);
      await settings.setColorLimit(72);

      final restored = await AppSettings.load();
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.gridSize, 104);
      expect(restored.colorLimit, 72);

      SharedPreferences.setMockInitialValues({
        'settings.theme': 'unknown',
        'settings.gridSize': 31,
        'settings.colorLimit': 999,
      });
      final recovered = await AppSettings.load();
      expect(recovered.themeMode, ThemeMode.system);
      expect(recovered.gridSize, 52);
      expect(recovered.colorLimit, AppSettings.maxColors);
    },
  );
}
