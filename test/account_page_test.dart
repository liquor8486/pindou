import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/pattern_sheet.dart';
import 'package:pindou/src/features/account/account_page.dart';
import 'package:pindou/src/services/app_services.dart';
import 'package:pindou/src/services/app_updates.dart';
import 'package:pindou/src/services/update_installer.dart';

void main() {
  testWidgets(
    'signed-out account page offers email login and registration while offline mode stays usable',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: AccountPage(
            services: AppServices.offlineForTests,
            onOpenLibrary: _noop,
            onOpenFreeCanvas: _noop,
            onOpenCommunity: _noop,
            packageVersionLoader: () async => '0.4.4',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('未登录'), findsOneWidget);
      expect(find.text('注册'), findsOneWidget);
      expect(find.text('当前云端账号服务未配置，图纸仍可在本机正常使用。'), findsOneWidget);
      expect(find.text('邮箱'), findsOneWidget);
      expect(find.text('退出登录'), findsNothing);
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('外观'), findsOneWidget);
      expect(find.text('图纸生成'), findsOneWidget);
      expect(find.text('隐私与同步'), findsOneWidget);
      expect(find.text('主题外观'), findsOneWidget);
      expect(find.text('按主体比例与图片复杂度自动估算'), findsOneWidget);
      expect(find.text('默认网格尺寸'), findsNothing);
      expect(find.textContaining('默认颜色数上限'), findsNothing);
      expect(find.text('颜色合并强度'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('account-action-3')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('检查更新'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(find.text('关于'), findsOneWidget);
      expect(find.text('v0.4.4'), findsOneWidget);
      expect(find.text('GitHub 仓库'), findsOneWidget);
    },
  );

  testWidgets('new release notes and in-app install action are shown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final installer = _FakeUpdateInstaller();

    await tester.pumpWidget(
      MaterialApp(
        home: AccountPage(
          services: AppServices.offlineForTests,
          onOpenLibrary: _noop,
          onOpenFreeCanvas: _noop,
          onOpenCommunity: _noop,
          packageVersionLoader: () async => '0.4.3',
          updateClientFactory: () => MockClient(
            (_) async => http.Response(
              '{"tag_name":"v0.9.0","body":"- Future update test fixture"}',
              200,
            ),
          ),
          updateInstallServiceFactory: () => installer,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('account-action-3')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-action-3')));
    await tester.pumpAndSettle();

    expect(find.text('发现新版本 v0.9.0'), findsOneWidget);
    expect(find.text('- Future update test fixture'), findsOneWidget);
    expect(find.text('立即更新'), findsOneWidget);
    await tester.tap(find.text('立即更新'));
    await tester.pumpAndSettle();
    expect(installer.calls, 1);
    expect(find.text('假安装器已启动'), findsOneWidget);
  });

  testWidgets('up-to-date notice is placed just above the app navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(
            services: AppServices.offlineForTests,
            onOpenLibrary: _noop,
            onOpenFreeCanvas: _noop,
            onOpenCommunity: _noop,
            packageVersionLoader: () async => '0.4.7',
            updateClientFactory: () => MockClient(
              (_) async =>
                  http.Response('{"tag_name":"v0.4.7","body":""}', 200),
            ),
          ),
          bottomNavigationBar: SizedBox(
            key: const ValueKey('shell-navigation'),
            height: 84,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('account-action-3')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('account-action-3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('已是最新版 v0.4.7'), findsOneWidget);
    final navRect = tester.getRect(
      find.byKey(const ValueKey('shell-navigation')),
    );
    final noticeRect = tester.getRect(find.byType(SnackBar));
    expect(navRect.top - noticeRect.bottom, inInclusiveRange(0, 12));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'settings show grouped existing preferences without fake controls',
    (tester) async {
      final services = AppServices.offline();
      addTearDown(services.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: AccountPage(
            services: services,
            onOpenLibrary: _noop,
            onOpenFreeCanvas: _noop,
            onOpenCommunity: _noop,
            packageVersionLoader: () async => '0.4.5',
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -620));
      await tester.pumpAndSettle();

      expect(find.text('外观'), findsOneWidget);
      expect(find.text('图纸生成'), findsOneWidget);
      expect(find.text('隐私与同步'), findsOneWidget);
      expect(find.text('按主体比例与图片复杂度自动估算'), findsOneWidget);
      expect(find.text('数据清理'), findsNothing);
      expect(find.text('青少年模式'), findsNothing);
    },
  );

  testWidgets(
    'profile summary uses real record counts and actions open features',
    (tester) async {
      final services = AppServices.offline();
      addTearDown(services.dispose);
      const bead = BeadColor(
        code: 'A01',
        series: 'Test',
        hex: '#FFFFFF',
        red: 255,
        green: 255,
        blue: 255,
      );
      await services.patterns.saveGeneratedSheet(
        const PatternSheet(
          width: 2,
          height: 2,
          cells: [bead, null, bead, bead],
          palette: [bead],
        ),
      );
      var libraryOpened = false;
      var canvasOpened = false;
      var communityOpened = false;

      await tester.pumpWidget(
        MaterialApp(
          home: AccountPage(
            services: services,
            onOpenLibrary: () => libraryOpened = true,
            onOpenFreeCanvas: () => canvasOpened = true,
            onOpenCommunity: () => communityOpened = true,
            packageVersionLoader: () async => '0.4.7',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('图纸总数'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('总豆数'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('最近同步'), findsOneWidget);
      expect(find.text('仅本地'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('account-action-0')),
        180,
        scrollable: find.byType(Scrollable).first,
      );

      for (var index = 0; index < 3; index++) {
        final tile = find.byKey(ValueKey('account-action-$index'));
        await tester.scrollUntilVisible(
          tile,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pump();
      }
      expect(libraryOpened, isTrue);
      expect(canvasOpened, isTrue);
      expect(communityOpened, isTrue);
    },
  );
}

void _noop() {}

class _FakeUpdateInstaller implements UpdateInstallService {
  int calls = 0;

  @override
  Future<String> downloadAndInstall({
    required LatestRelease release,
    required UpdateCancellationToken cancellation,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    calls++;
    onProgress(const DownloadProgress(100, 100));
    return '假安装器已启动';
  }
}
