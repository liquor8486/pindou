import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pindou/src/widgets/glass_surface.dart';

void main() {
  testWidgets('high contrast glass stays solid, legible and tappable', (
    tester,
  ) async {
    var taps = 0;
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: MediaQuery(
            data: const MediaQueryData(highContrast: true),
            child: Center(
              child: GlassAction(
                icon: Icons.add,
                label: '创作',
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        tester.getSize(find.byType(TextButton)).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.text('创作'));
    }
    expect(taps, 2);
  });
}
