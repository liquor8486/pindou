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
      final board = find.byKey(const ValueKey('free-board'));
      await tester.scrollUntilVisible(
        board,
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tapAt(tester.getCenter(board));
      await tester.pump();
      await tester.tap(find.text('保存到空间'));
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
