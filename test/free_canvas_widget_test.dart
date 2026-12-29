import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pindou/main.dart';
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/free_canvas_config.dart';
import 'package:pindou/src/features/home/canvas_page.dart';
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
      await tester.tap(find.byKey(const ValueKey('open-free-canvas')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('画布设置'), findsOneWidget);
      expect(find.byKey(const ValueKey('canvas-shape-square')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('canvas-shape-hexagon')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('canvas-shape-circle')), findsOneWidget);
      expect(find.text('实时预览'), findsNothing);
      expect(find.text('画布尺寸'), findsNothing);
      expect(find.text('有效豆位'), findsNothing);
      expect(tester.takeException(), isNull);
      for (final size in [36, 52, 78, 104, 156, 200]) {
        expect(find.text('$size × $size', skipOffstage: false), findsOneWidget);
      }
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('画布设置'), findsNothing);
      expect(find.byKey(const ValueKey('free-board')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('open-free-canvas')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('画布设置'), findsOneWidget);
      await tester.tap(find.text('正六边形'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('自定义'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '宽').first, '31');
      await tester.enterText(find.widgetWithText(TextField, '高').first, '19');
      await tester.tap(find.text('应用'));
      await tester.pumpAndSettle();
      final paletteEntry = find.text('豆子品牌与色系', skipOffstage: false);
      await tester.ensureVisible(paletteEntry);
      await tester.pumpAndSettle();
      await tester.tap(paletteEntry);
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
      final center = tester.getRect(board).center;
      final firstFinger = await tester.startGesture(
        center + const Offset(-24, 0),
        pointer: 1,
      );
      final secondFinger = await tester.startGesture(
        center + const Offset(24, 0),
        pointer: 2,
      );
      await tester.pump();
      await firstFinger.moveBy(const Offset(-40, 0));
      await secondFinger.moveBy(const Offset(40, 0));
      await tester.pump();
      await firstFinger.up();
      await secondFinger.up();
      await tester.pump();
      expect(find.byKey(const ValueKey('canvas-action-undo')), findsOneWidget);
      expect(find.byKey(const ValueKey('canvas-action-fit')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('canvas-action-settings')),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('canvas-action-undo'))).top,
        greaterThan(tester.getRect(board).bottom),
      );
      await tester.tap(find.byKey(const ValueKey('canvas-action-settings')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('画布设置'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('canvas-action-fit')));
      await tester.pumpAndSettle();
      final viewport = tester.getRect(
        find.byKey(const ValueKey('free-board-viewport')),
      );
      expect(viewport.width / viewport.height, closeTo(31 / 19, .08));
      await tester.tapAt(tester.getCenter(board));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('canvas-action-undo')));
      await tester.pumpAndSettle();
      expect(find.text('0 颗已落豆'), findsNothing);
      await tester.tapAt(tester.getCenter(board));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('保存到作品空间'));
      await tester.pumpAndSettle();
      final record = services.patterns.visibleRecords.single;
      expect((record.width, record.height), (31, 19));
      expect(record.cells.length, 31 * 19);
      expect(record.beadCount, 1);
      expect(record.cells.any((c) => c == null), isTrue);
    },
  );

  testWidgets('square canvas corners remain directly drawable', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final services = AppServices.offline();
    final palette = BeadPalette([
      const BeadColor(
        code: 'A1',
        series: 'A',
        hex: '#30241F',
        red: 48,
        green: 36,
        blue: 31,
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: FreeCanvasEditorPage(
          initialConfig: const FreeCanvasConfig(width: 36, height: 36),
          palette: palette,
          repository: services.patterns,
          onSaved: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final board = tester.getRect(find.byKey(const ValueKey('free-board')));
    for (final point in [
      board.topLeft + const Offset(2, 2),
      board.topRight + const Offset(-2, 2),
      board.bottomRight + const Offset(-2, -2),
      board.bottomLeft + const Offset(2, -2),
    ]) {
      await tester.tapAt(point);
    }
    await tester.pump();
    expect(find.text('4 颗已落豆'), findsOneWidget);
  });
}
