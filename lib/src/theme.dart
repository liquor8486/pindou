import 'package:material_ui/material_ui.dart';

abstract final class PinDouTheme {
  // Warm Alabaster, Frosted Cashmere & Soft Apricot-Sand Studio Palette
  // Designed to melt seamlessly into the warm frosted background without harsh color blocks.
  static const ink = Color(0xFF2B2521);
  static const mutedInk = Color(0xFF786E65);
  static const stone = Color(0xFF6B5D52);
  // Retained alias for existing callers; now warm cashmere-stone instead of green.
  static const forest = stone;
  static const leaf = Color(0xFFBAA999);
  static const cream = Color(0xFFF7F4EE);
  static const paper = Color(0xFFFCFBF8);
  static const coral = Color(0xFFD97B5D);
  static const amber = Color(0xFFE0BA72);
  static const slate = Color(0xFF8699A6);
  static const blush = Color(0xFFD7A498);
  static const lavender = Color(0xFFDAD4E8);

  // Seamless warm porcelain atmospheric stops
  static const mistSage = Color(0xFFF4EFE7);
  static const alabaster = Color(0xFFFAF8F4);
  static const peachGlow = Color(0xFFF4E6DC);

  static const fontFallbacks = <String>[
    'Roboto',
    'Microsoft YaHei UI',
    'Microsoft YaHei',
    'PingFang SC',
    'Noto Sans SC',
    'sans-serif',
  ];

  static Color subtleInk(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFAEA49B)
      : mutedInk;

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFC8B4A0),
      brightness: Brightness.dark,
      primary: const Color(0xFFDCCBB9),
      onPrimary: const Color(0xFF211C18),
      secondary: const Color(0xFFE49378),
      tertiary: const Color(0xFFA2B4C0),
      surface: const Color(0xFF161413),
      onSurface: const Color(0xFFF2ECE5),
    );
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFF121110),
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: Color(0xFFF2ECE5),
          letterSpacing: -0.3,
          fontFamilyFallback: fontFallbacks,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xCC201D1B),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0x24FFFFFF)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF201D1B),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: Color(0x29FFFFFF)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF1E1B19),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF322C27),
          foregroundColor: const Color(0xFFF3ECE4),
          elevation: 0,
          side: const BorderSide(color: Color(0x30FFFFFF)),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            fontFamilyFallback: fontFallbacks,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFE8DFD5),
          backgroundColor: const Color(0x6624201D),
          side: const BorderSide(color: Color(0x2EFFFFFF)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontFamilyFallback: fontFallbacks,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF332D28);
            }
            return const Color(0x661F1C1A);
          }),
          foregroundColor: const WidgetStatePropertyAll(Color(0xFFF2ECE5)),
          side: const WidgetStatePropertyAll(
            BorderSide(color: Color(0x29FFFFFF)),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0x99201D1B),
        selectedColor: const Color(0xFF342E29),
        checkmarkColor: const Color(0xFFF2ECE5),
        side: const BorderSide(color: Color(0x26FFFFFF)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: const TextStyle(
          color: Color(0xFFF2ECE5),
          fontWeight: FontWeight.w600,
          fontFamilyFallback: fontFallbacks,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xB824201E),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0x24FFFFFF)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0x24FFFFFF)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFDCCBB9), width: 1.4),
        ),
      ),
    );
  }

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: stone,
      brightness: Brightness.light,
      primary: stone,
      onPrimary: Colors.white,
      secondary: coral,
      tertiary: slate,
      surface: paper,
      onSurface: ink,
    );
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.3,
          fontFamilyFallback: fontFallbacks,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xE0FDFCF9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xECFFFFFF), width: 1.2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFFFAF8F3),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: Color(0xFFFFFFFF), width: 1.2),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFFFAF8F3),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      // Soft warm champagne-sand tonal button that blends naturally into the canvas
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFE9E0D4),
          foregroundColor: ink,
          elevation: 0,
          side: const BorderSide(color: Color(0xF0FFFFFF), width: 1.1),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            fontFamilyFallback: fontFallbacks,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: const Color(0xBAFFFFFF),
          side: const BorderSide(color: Color(0xFFE6DFD5)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontFamilyFallback: fontFallbacks,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFFEAE1D5);
            }
            return const Color(0xB8FFFFFF);
          }),
          foregroundColor: const WidgetStatePropertyAll(ink),
          side: const WidgetStatePropertyAll(
            BorderSide(color: Color(0xFFE2DAD0)),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xDCFFFFFF),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFE8E2D9)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFE8E2D9)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFB5A494), width: 1.4),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xCCFFFFFF),
        selectedColor: const Color(0xFFEBE2D6),
        checkmarkColor: ink,
        side: const BorderSide(color: Color(0xFFE5DFD5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: const TextStyle(
          color: ink,
          fontWeight: FontWeight.w600,
          fontFamilyFallback: fontFallbacks,
        ),
      ),
    );
  }
}
