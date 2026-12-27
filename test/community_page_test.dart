import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pindou/src/features/community/community_page.dart';
import 'package:pindou/src/services/app_services.dart';

void main() {
  testWidgets('作品广场 removes the toolbar refresh and keeps pull-to-refresh', (
    tester,
  ) async {
    final services = AppServices.offline();
    addTearDown(services.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: CommunityPage(services: services, onAccount: () {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('作品广场'), findsOneWidget);
    expect(find.byTooltip('刷新社区'), findsNothing);
    expect(find.byType(RefreshIndicator), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });
}
