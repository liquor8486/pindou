import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pindou/src/domain/color_merge_strength.dart';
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
      expect(settings.colorLimit, 28);
      expect(settings.hasCustomColorLimit, isFalse);
      expect(settings.colorMergeStrength, ColorMergeStrength.balanced);

      await settings.setThemeMode(ThemeMode.dark);
      await settings.setGridSize(104);
      await settings.setColorLimit(72);
      await settings.setColorMergeStrength(ColorMergeStrength.strong);

      final restored = await AppSettings.load();
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.gridSize, 104);
      expect(restored.colorLimit, 72);
      expect(restored.hasCustomColorLimit, isTrue);
      expect(restored.colorMergeStrength, ColorMergeStrength.strong);

      SharedPreferences.setMockInitialValues({
        'settings.theme': 'unknown',
        'settings.gridSize': 31,
        'settings.colorLimit': 999,
      });
      final recovered = await AppSettings.load();
      expect(recovered.themeMode, ThemeMode.system);
      expect(recovered.gridSize, 52);
      expect(recovered.colorLimit, AppSettings.maxColors);
      expect(recovered.hasCustomColorLimit, isTrue);
      expect(recovered.colorMergeStrength, ColorMergeStrength.balanced);
    },
  );

  test(
    'automatic MARD color budgets follow grid size until user overrides',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await AppSettings.load();
      expect(AppSettings.defaultColorLimitFor(29), 20);
      expect(AppSettings.defaultColorLimitFor(52), 28);
      expect(AppSettings.defaultColorLimitFor(104), 48);
      expect(settings.colorLimitFor(29), 20);
      expect(settings.colorLimitFor(104), 48);

      await settings.setColorLimit(31);
      expect(settings.colorLimitFor(29), 31);
      expect(settings.colorLimitFor(52), 31);
      expect(settings.colorLimitFor(104), 31);
    },
  );
}
