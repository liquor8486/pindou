import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/pattern_exporter.dart';
import 'package:pindou/src/domain/pattern_preview.dart';
import 'package:pindou/src/domain/pattern_sheet.dart';
import 'package:pindou/src/features/pattern/pattern_page.dart';
import 'package:pindou/src/widgets/transparency_checkerboard.dart';

BeadColor _color(String code, int red, int green, int blue) => BeadColor(
  code: code,
  series: 'A',
  hex:
      '#${red.toRadixString(16).padLeft(2, '0')}${green.toRadixString(16).padLeft(2, '0')}${blue.toRadixString(16).padLeft(2, '0')}',
  red: red,
  green: green,
  blue: blue,
);

PatternSheet _sheet() {
  final coral = _color('A1', 235, 90, 70);
  final green = _color('B2', 40, 130, 80);
  return PatternSheet(
    size: 2,
    cells: [coral, green, null, coral],
    palette: [coral, green],
  );
}

void main() {
  test('transparent export remains clear while previews use neutral gray', () {
    final decoded = img.decodePng(PatternExporter.render(_sheet()))!;
    expect(decoded.getPixel(10, 60).a, 0);
    expect(TransparencyCheckerboard.lightCell, const Color(0xFFC9CCD1));
    expect(TransparencyCheckerboard.darkCell, const Color(0xFFB8BCC2));
  });

  test(
    'preview hides color codes by default while export keeps them',
    () async {
      final sheet = _sheet();
      final preview = await renderPatternPreview(sheet);
      final unlabeled = PatternExporter.render(
        sheet,
        cellPixels: 44,
        showColorCodes: false,
      );
      final exported = PatternExporter.render(sheet, cellPixels: 44);
      expect(preview, orderedEquals(unlabeled));
      expect(preview, isNot(orderedEquals(exported)));
    },
  );

  test(
    'highlight preview fades other colors without changing export',
    () async {
      final sheet = _sheet();
      final preview = img.decodePng(
        await renderPatternPreview(sheet, highlightedColorCode: 'B2'),
      )!;
      final export = img.decodePng(PatternExporter.render(sheet))!;

      expect(
        preview.getPixel(10, 10).r,
        greaterThan(export.getPixel(10, 10).r),
      );
      expect(preview.getPixel(60, 10).g, export.getPixel(60, 10).g);
    },
  );

  testWidgets('color strip toggles a highlight and code display starts off', (
    tester,
  ) async {
    final controller = TabController(length: 2, vsync: const TestVSync());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              PatternResultTabs(controller: controller, sheet: _sheet()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final codeSwitch = tester.widget<Switch>(
      find.descendant(
        of: find.byKey(const Key('pattern-show-color-codes')),
        matching: find.byType(Switch),
      ),
    );
    expect(codeSwitch.value, isFalse);
    expect(find.textContaining('正在突出显示'), findsNothing);

    final colorA1 = find.byKey(const Key('pattern-color-A1'));
    await tester.ensureVisible(colorA1);
    await tester.pumpAndSettle();
    await tester.tap(colorA1);
    await tester.pump();
    expect(find.text('正在突出显示 A1 · 再点色号可取消'), findsOneWidget);
    await tester.tap(colorA1);
    await tester.pump();
    expect(find.textContaining('正在突出显示'), findsNothing);
  });

  test(
    'rectangular preview renders actual width and transparent cells',
    () async {
      final coral = _color('A1', 235, 90, 70);
      final sheet = PatternSheet(
        width: 3,
        height: 2,
        cells: [coral, null, coral, coral, coral, null],
        palette: [coral],
      );
      final preview = await renderPatternPreview(sheet);
      final decoded = img.decodePng(preview)!;

      expect(decoded.width / decoded.height, 1.5);
      expect(decoded.getPixel(50, 20).a, 0);
      expect(decoded.getPixel(50, 60).a, 255);
    },
  );

  testWidgets('rectangular preview keeps the original width-to-height ratio', (
    tester,
  ) async {
    final coral = _color('A1', 235, 90, 70);
    final sheet = PatternSheet(
      width: 3,
      height: 2,
      cells: [coral, coral, null, coral, null, coral],
      palette: [coral],
    );
    await tester.runAsync(() => renderPatternPreview(sheet));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              height: 300,
              child: PatternViewer(sheet: sheet),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(
      find.byKey(const Key('pattern-preview-image')),
    );
    expect(image.fit, BoxFit.contain);
    final size = tester.getSize(
      find.byKey(const Key('pattern-preview-canvas')),
    );
    expect(size.width / size.height, closeTo(1.5, .001));
  });

  testWidgets('result preview container follows the sheet ratio', (
    tester,
  ) async {
    final controller = TabController(length: 2, vsync: const TestVSync());
    addTearDown(controller.dispose);
    final sheet = PatternSheet(
      width: 5,
      height: 2,
      cells: List<BeadColor?>.filled(10, _color('A1', 235, 90, 70)),
      palette: [_color('A1', 235, 90, 70)],
    );
    await tester.runAsync(() => renderPatternPreview(sheet));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [PatternResultTabs(controller: controller, sheet: sheet)],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final preview = tester.getSize(
      find.byKey(const Key('pattern-preview-canvas')),
    );
    expect(preview.width / preview.height, closeTo(2.5, .001));
  });

  testWidgets(
    'pattern preview remains an image through max zoom and resets on double tap',
    (tester) async {
      final controller = TransformationController();
      addTearDown(controller.dispose);
      await tester.runAsync(() => renderPatternPreview(_sheet()));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 340,
                height: 460,
                child: PatternViewer(
                  sheet: _sheet(),
                  transformationController: controller,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final imageFinder = find.byKey(const Key('pattern-preview-image'));
      expect(imageFinder, findsOneWidget);
      expect(find.byType(TransparencyCheckerboard), findsOneWidget);

      final center = tester.getCenter(imageFinder);
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(controller.value.getMaxScaleOnAxis(), closeTo(1, .001));

      final first = await tester.startGesture(
        center + const Offset(-20, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        center + const Offset(20, 0),
        pointer: 2,
      );
      await first.moveBy(const Offset(-180, 0));
      await second.moveBy(const Offset(180, 0));
      await tester.pump();
      await first.up();
      await second.up();
      await tester.pumpAndSettle();

      final firstScale = controller.value.getMaxScaleOnAxis();
      expect(firstScale, greaterThan(1));
      expect(firstScale, lessThanOrEqualTo(5.01));

      controller.value = Matrix4.diagonal3Values(5, 5, 1);
      await tester.pump();
      final imageCenter = tester.getCenter(find.byType(InteractiveViewer));
      final pointerA = await tester.startGesture(
        imageCenter - const Offset(80, 0),
        pointer: 3,
      );
      final pointerB = await tester.startGesture(
        imageCenter + const Offset(80, 0),
        pointer: 4,
      );
      await pointerA.moveBy(const Offset(-100, 0));
      await pointerB.moveBy(const Offset(100, 0));
      await tester.pump();
      await pointerA.up();
      await pointerB.up();
      await tester.pumpAndSettle();
      expect(controller.value.getMaxScaleOnAxis(), lessThanOrEqualTo(5.01));
      expect(imageFinder, findsOneWidget);

      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(controller.value.getMaxScaleOnAxis(), closeTo(1, .001));
      expect(controller.value.storage[12], closeTo(0, .001));
      expect(controller.value.storage[13], closeTo(0, .001));
    },
  );

  testWidgets('15 inventory rows and export share one vertical scroll', (
    tester,
  ) async {
    final colors = List.generate(15, (i) => _color('A$i', i, 100, 20));
    final sheet = PatternSheet(
      width: 3,
      height: 5,
      cells: colors,
      palette: colors,
    );
    final controller = TabController(
      length: 2,
      initialIndex: 1,
      vsync: const TestVSync(),
    );
    addTearDown(controller.dispose);
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: ListView(
              children: [
                PatternResultTabs(
                  sheet: sheet,
                  controller: controller,
                  onShare: () => tapped = true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final scroll = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    expect(scroll, findsOneWidget);
    final button = find.text('导出并分享图纸图片');
    expect(button.hitTestable(), findsNothing);
    await tester.scrollUntilVisible(button, 200, scrollable: scroll);
    await tester.pumpAndSettle();
    expect(find.text('MARD A14').hitTestable(), findsOneWidget);
    await tester.tap(button);
    expect(tapped, isTrue);
  });

  testWidgets('result tabs switch only by tapping, not by horizontal swipes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = TabController(length: 2, vsync: const TestVSync());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              SizedBox(
                width: 360,
                child: PatternResultTabs(
                  controller: controller,
                  sheet: _sheet(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(PatternViewer), const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(controller.index, 0);

    await tester.tap(find.text('用量清单'));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(find.text('共 2 种颜色 · 3 颗拼豆'), findsOneWidget);

    await tester.drag(find.text('MARD A1'), const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
  });
}
