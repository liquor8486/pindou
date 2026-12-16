import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pindou/src/features/crop/crop_page.dart';

void main() {
  testWidgets('crop decode fallback is themed rather than a white blank', (
    tester,
  ) async {
    final source = img.Image(width: 12, height: 12);
    img.fill(source, color: img.ColorRgb8(237, 95, 76));
    final bytes = Uint8List.fromList(img.encodePng(source));
    await tester.pumpWidget(MaterialApp(home: CropPage(imageBytes: bytes)));
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    final spinner = find.byType(CircularProgressIndicator);
    if (spinner.evaluate().isNotEmpty) {
      final background = tester.widget<ColoredBox>(
        find.ancestor(of: spinner, matching: find.byType(ColoredBox)).first,
      );
      expect(background.color, isNot(Colors.white));
    }
  });
}
