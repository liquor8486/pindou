import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pindou/src/features/library/pattern_library_page.dart';
import 'package:pindou/src/services/app_services.dart';

void main() {
  testWidgets('作品空间 has no app-bar sync button and keeps pull-to-refresh', (
    tester,
  ) async {
    final services = AppServices.offline();
    addTearDown(services.dispose);

    await tester.pumpWidget(
      MaterialApp(home: PatternLibraryPage(services: services)),
    );

    expect(find.text('我的作品空间'), findsOneWidget);
    expect(find.byTooltip('同步'), findsNothing);
    expect(find.byType(RefreshIndicator), findsOneWidget);
  });

  testWidgets('sync failure stays in the inline banner with a working retry', (
    tester,
  ) async {
    var retries = 0;
    const message = '图纸数据格式不符合云端要求，请更新应用后重试。';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PatternLibrarySyncBanner(
            signedIn: true,
            configured: true,
            error: message,
            onRetry: () => retries++,
          ),
        ),
      ),
    );

    expect(find.text(message), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.text('重试'));
    expect(retries, 1);
  });
}
