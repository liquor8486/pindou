import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pindou/main.dart';
import 'package:pindou/src/services/app_services.dart';

void main() {
  testWidgets(
    'four glass navigation destinations, canvas saves into private searchable space',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final services = AppServices.offline();
      await tester.pumpWidget(PinDouApp(services: services));
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsWidgets);
      expect(find.text('自由画布'), findsOneWidget);
      expect(find.byKey(const ValueKey('free-board')), findsNothing);
      expect(find.text('制作流程'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('图片生成'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('图片生成'), findsOneWidget);
      expect(find.text('像素画生成'), findsOneWidget);
      expect(find.text('色号图识别'), findsOneWidget);
      await tester.tap(find.text('链接导入'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      final entry = find.byKey(const ValueKey('open-free-canvas'));
      await tester.scrollUntilVisible(
        entry,
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(entry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('画布设置'), findsOneWidget);
      expect(find.byKey(const ValueKey('free-board')), findsNothing);
      await tester.tap(find.text('创建画布'));
      await tester.pumpAndSettle();
      final board = find.byKey(const ValueKey('free-board'));
      expect(board, findsOneWidget);
      await tester.tapAt(tester.getCenter(board));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('保存到作品空间'));
      await tester.pumpAndSettle();
      expect(services.patterns.visibleRecords.single.beadCount, 1);
      expect(find.text('自由画布'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '不存在');
      await tester.pumpAndSettle();
      expect(find.text('没有找到匹配的图纸'), findsOneWidget);
      await tester.tap(find.text('社区'));
      await tester.pumpAndSettle();
      expect(find.text('社区尚未连接'), findsOneWidget);
      await tester.tap(find.text('发布作品'));
      await tester.pumpAndSettle();
      expect(find.text('登录 PinDou'), findsOneWidget);
    },
  );
}
