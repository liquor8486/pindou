import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:pindou/main.dart';

void main() {
  testWidgets('home advertises local processing and the supported grid sizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const PinDouApp());
    await tester.pumpAndSettle();

    expect(find.text('PinDou'), findsOneWidget);
    expect(find.text('从相册选图'), findsOneWidget);
    expect(find.text('原图本地处理'), findsOneWidget);
    expect(find.text('29 × 29'), findsOneWidget);
    expect(find.text('52 × 52'), findsOneWidget);
    await tester.ensureVisible(find.text('104 × 104'));
    expect(find.text('104 × 104'), findsOneWidget);
  });
}
