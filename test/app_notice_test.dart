import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pindou/src/theme.dart';
import 'package:pindou/src/widgets/app_notice.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('success notice is floating, themed, and set to 2.5s', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: PinDouTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showAppNotice(context, '图纸已保存'),
                child: const Text('显示提示'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('显示提示'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('图纸已保存'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.behavior, SnackBarBehavior.floating);
    expect(snackBar.duration, const Duration(milliseconds: 2500));
    expect(snackBar.shape, isA<RoundedRectangleBorder>());
    expect(
      (snackBar.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(16),
    );
    expect(snackBar.backgroundColor, isNot(PinDouTheme.ink));

    expect(tester.takeException(), isNull);
  });

  testWidgets('failure notice adapts to dark mode and colors its action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: PinDouTheme.light,
        darkTheme: PinDouTheme.dark,
        themeMode: ThemeMode.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showAppNotice(
                  context,
                  '同步失败：网络不可达',
                  kind: NoticeKind.error,
                  action: (label: '重试', onPressed: () {}),
                ),
                child: const Text('显示提示'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('显示提示'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('同步失败：网络不可达'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(
      snackBar.backgroundColor,
      PinDouTheme.dark.colorScheme.surfaceContainerHigh,
    );
    expect(snackBar.action!.textColor, PinDouTheme.dark.colorScheme.primary);
    expect(tester.takeException(), isNull);
  });

  testWidgets('update notice sits close above the bottom navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: PinDouTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showAppNotice(
                  context,
                  '已是最新版 v0.4.7',
                  placement: AppNoticePlacement.aboveBottomNavigation,
                ),
                child: const Text('检查完成'),
              ),
            ),
            bottomNavigationBar: SizedBox(
              key: const ValueKey('bottom-navigation'),
              height: 76,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('检查完成'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final navigationRect = tester.getRect(
      find.byKey(const ValueKey('bottom-navigation')),
    );
    final noticeRect = tester.getRect(find.byType(SnackBar));
    expect(navigationRect.top - noticeRect.bottom, inInclusiveRange(0, 12));
    expect(
      tester
          .widget<SnackBar>(find.byType(SnackBar))
          .margin!
          .resolve(TextDirection.ltr)
          .bottom,
      4,
    );
    expect(tester.takeException(), isNull);
  });
}
