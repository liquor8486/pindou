import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pindou/src/features/account/account_page.dart';
import 'package:pindou/src/services/app_services.dart';

void main() {
  testWidgets(
    'signed-out account page offers email login and registration while offline mode stays usable',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: AccountPage(services: AppServices.offlineForTests)),
      );
      await tester.pumpAndSettle();

      expect(find.text('登录 PinDou'), findsOneWidget);
      expect(find.text('注册'), findsOneWidget);
      expect(find.text('未登录也可以完整生成和查看图纸。当前尚未配置云端账号服务。'), findsOneWidget);
      expect(find.text('邮箱'), findsOneWidget);
      expect(find.text('退出登录'), findsNothing);
    },
  );
}
