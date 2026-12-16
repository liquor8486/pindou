import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:pindou/src/features/account/update_install_dialog.dart';
import 'package:pindou/src/services/app_updates.dart';
import 'package:pindou/src/services/update_installer.dart';

void main() {
  testWidgets('update dialog reports the failure and retries download', (
    tester,
  ) async {
    final service = _RetryOnceInstallService();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => UpdateInstallDialog(
                  release: _release,
                  installService: service,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('下载超时，请检查网络后重试。'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(service.attempts, 2);
    expect(find.text('已下载并校验通过。'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);
  });

  testWidgets(
    'download progress is visible and cancellation closes the dialog',
    (tester) async {
      final service = _CancellableInstallService();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => UpdateInstallDialog(
                    release: _release,
                    installService: service,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('50%'), findsOneWidget);

      await tester.tap(find.text('取消下载'));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateInstallDialog), findsNothing);
      expect(service.cancelled, isTrue);
    },
  );
}

final _release = LatestRelease(version: Version.parse('0.2.5'), notes: '更新说明');

class _RetryOnceInstallService implements UpdateInstallService {
  int attempts = 0;

  @override
  Future<String> downloadAndInstall({
    required LatestRelease release,
    required UpdateCancellationToken cancellation,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    attempts++;
    if (attempts == 1) {
      throw const UpdateDownloadException('下载超时，请检查网络后重试。');
    }
    onProgress(const DownloadProgress(1024, 1024));
    return '已下载并校验通过。';
  }
}

class _CancellableInstallService implements UpdateInstallService {
  bool cancelled = false;

  @override
  Future<String> downloadAndInstall({
    required LatestRelease release,
    required UpdateCancellationToken cancellation,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    onProgress(const DownloadProgress(512, 1024));
    await cancellation.whenCancelled;
    cancelled = true;
    throw const UpdateDownloadCancelled();
  }
}
