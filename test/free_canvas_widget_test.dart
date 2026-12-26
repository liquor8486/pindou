import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pindou/main.dart';
import 'package:pindou/src/services/app_services.dart';

void main() {
  testWidgets(
    'shape, custom dimensions and MARD series produce saved transparent board',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final services = AppServices.offline();
      await tester.pumpWidget(PinDouApp(services: services));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('画布设置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('正六边形'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('自定义'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '宽').first, '31');
      await tester.enterText(find.widgetWithText(TextField, '高').first, '19');
      await tester.tap(find.text('应用'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('豆子品牌与色系'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('B 色系'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('应用 ·'));
      await tester.pumpAndSettle();
      expect(find.text('MARD · 189 色可用'), findsOneWidget);
      await tester.tap(find.text('创建画布'));
      await tester.pumpAndSettle();
      expect(find.textContaining('31 × 19 · 正六边形'), findsOneWidget);
      final board = find.byKey(const ValueKey('free-board'));
      await tester.tapAt(tester.getCenter(board));
      await tester.pump();
      await tester.tap(find.text('保存到空间'));
      await tester.pumpAndSettle();
      final record = services.patterns.visibleRecords.single;
      expect((record.width, record.height), (31, 19));
      expect(record.cells.length, 31 * 19);
      expect(record.beadCount, 1);
      expect(record.cells.any((c) => c == null), isTrue);
    },
  );
}
