import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:pindou/src/services/app_updates.dart';

void main() {
  test('reads the current version from the GitHub API', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.github.com');
      expect(request.url.path, '/repos/liquor8486/pindou/releases/latest');
      expect(request.followRedirects, isFalse);
      return http.Response('{"tag_name":"v0.2.4"}', 200);
    });
    expect(await fetchLatestVersion(client), Version.parse('0.2.4'));
    client.close();
  });

  test('falls back to the latest release Location tag', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      if (request.url.host == 'api.github.com') {
        return http.Response('rate limited', 403);
      }
      expect(request.url.path, '/liquor8486/pindou/releases/latest');
      return http.Response(
        '',
        302,
        headers: {'location': '/liquor8486/pindou/releases/tag/v0.2.4'},
      );
    });

    expect(await fetchLatestVersion(client), Version.parse('0.2.4'));
    expect(calls, 2);
    client.close();
  });

  test(
    'retries once and preserves HTTP status in Chinese when both sources fail',
    () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('', calls.isOdd ? 503 : 404);
      });

      await expectLater(
        fetchLatestVersion(client),
        throwsA(
          isA<UpdateCheckException>()
              .having((error) => error.reason, 'reason', contains('状态码 503'))
              .having((error) => error.reason, 'reason', contains('状态码 404')),
        ),
      );
      expect(calls, 4);
      client.close();
    },
  );

  test('reports timeout and retries once', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      return http.Response('', 503);
    });

    await expectLater(
      fetchLatestVersion(client, timeout: const Duration(milliseconds: 4)),
      throwsA(
        isA<UpdateCheckException>().having(
          (error) => error.reason,
          'reason',
          contains('请求超时（20 秒）'),
        ),
      ),
    );
    expect(calls, 4);
    await Future<void>.delayed(const Duration(milliseconds: 35));
    client.close();
  });

  test('distinguishes network failure from HTTP failure', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      throw http.ClientException('connection refused');
    });

    await expectLater(
      fetchLatestVersion(client),
      throwsA(
        isA<UpdateCheckException>().having(
          (error) => error.reason,
          'reason',
          contains('网络不可达'),
        ),
      ),
    );
    expect(calls, 4);
    client.close();
  });

  test('rejects a release redirect outside the trusted repository', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'api.github.com') {
        return http.Response('', 403);
      }
      return http.Response(
        '',
        302,
        headers: {'location': 'https://attacker.example/releases/tag/v9.9.9'},
      );
    });
    await expectLater(
      fetchLatestVersion(client),
      throwsA(
        isA<UpdateCheckException>().having(
          (error) => error.reason,
          'reason',
          contains('无效的版本跳转地址'),
        ),
      ),
    );
    client.close();
  });

  test('downloads an asset and validates its published SHA-256', () async {
    final directory = await Directory.current.resolveSymbolicLinks().then(
      (path) => Directory('$path/.tmp/update-test-success'),
    );
    if (await directory.exists()) await directory.delete(recursive: true);
    addTearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    final bytes = utf8.encode('fake apk payload');
    final checksum = sha256.convert(bytes);
    var lastProgress = const DownloadProgress(0, null);
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/PinDou-android.apk')) {
        expect(request.url.host, 'github.com');
        return http.Response.bytes(bytes, 200);
      }
      if (request.url.path.endsWith('/SHA256SUMS.txt')) {
        expect(request.url.host, 'github.com');
        return http.Response('$checksum  PinDou-android.apk\n', 200);
      }
      return http.Response('', 404);
    });
    addTearDown(client.close);

    final file = await downloadAndVerifyReleaseAsset(
      client: client,
      directory: directory,
      assetName: 'PinDou-android.apk',
      cancellation: UpdateCancellationToken(),
      onProgress: (progress) => lastProgress = progress,
    );

    expect(file.path, endsWith('PinDou-android.apk'));
    expect(await file.readAsBytes(), bytes);
    expect(lastProgress.fraction, 1);
  });

  test(
    'installer falls back to mirror but checksum remains on GitHub',
    () async {
      final directory = Directory('.tmp/update-mirror-fallback');
      if (await directory.exists()) await directory.delete(recursive: true);
      addTearDown(() async {
        if (await directory.exists()) await directory.delete(recursive: true);
      });
      final bytes = utf8.encode('mirror apk payload');
      final checksum = sha256.convert(bytes);
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        if (request.url.host == 'github.com' &&
            request.url.path.endsWith('/PinDou-android.apk')) {
          return http.Response('temporarily unavailable', 503);
        }
        if (request.url.host == 'gh-proxy.com') {
          expect(request.url.path, contains('github.com/liquor8486/pindou'));
          expect(request.url.path, endsWith('/PinDou-android.apk'));
          return http.Response.bytes(bytes, 200);
        }
        if (request.url.path.endsWith('/SHA256SUMS.txt')) {
          expect(request.url.host, 'github.com');
          return http.Response('$checksum  PinDou-android.apk\n', 200);
        }
        return http.Response('', 404);
      });
      addTearDown(client.close);

      final file = await downloadAndVerifyReleaseAsset(
        client: client,
        directory: directory,
        assetName: 'PinDou-android.apk',
        cancellation: UpdateCancellationToken(),
        onProgress: (_) {},
      );

      expect(await file.readAsBytes(), bytes);
      expect(requests.map((uri) => uri.host), [
        'github.com',
        'gh-proxy.com',
        'github.com',
      ]);
      expect(requests.last.path, endsWith('/SHA256SUMS.txt'));
    },
  );

  test('reports errors from both installer sources', () async {
    final directory = Directory('.tmp/update-mirror-failures');
    if (await directory.exists()) await directory.delete(recursive: true);
    addTearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/PinDou-android.apk')) {
        return http.Response('', request.url.host == 'github.com' ? 502 : 504);
      }
      return http.Response('', 404);
    });
    addTearDown(client.close);

    await expectLater(
      downloadAndVerifyReleaseAsset(
        client: client,
        directory: directory,
        assetName: 'PinDou-android.apk',
        cancellation: UpdateCancellationToken(),
        onProgress: (_) {},
      ),
      throwsA(
        isA<UpdateDownloadException>()
            .having((error) => error.reason, 'reason', contains('状态码 502'))
            .having((error) => error.reason, 'reason', contains('状态码 504')),
      ),
    );
    expect(await directory.list().toList(), isEmpty);
  });

  test('rejects a corrupt mirror payload using only the GitHub checksum', () async {
    final directory = Directory('.tmp/update-corrupt-mirror');
    if (await directory.exists()) await directory.delete(recursive: true);
    addTearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      if (request.url.host == 'github.com' &&
          request.url.path.endsWith('/PinDou-android.apk')) {
        return http.Response('', 503);
      }
      if (request.url.host == 'gh-proxy.com') {
        return http.Response.bytes(utf8.encode('corrupt mirror payload'), 200);
      }
      if (request.url.path.endsWith('/SHA256SUMS.txt')) {
        expect(request.url.host, 'github.com');
        return http.Response(
          '${sha256.convert(utf8.encode('official artifact'))}  PinDou-android.apk\n',
          200,
        );
      }
      return http.Response('', 404);
    });
    addTearDown(client.close);

    await expectLater(
      downloadAndVerifyReleaseAsset(
        client: client,
        directory: directory,
        assetName: 'PinDou-android.apk',
        cancellation: UpdateCancellationToken(),
        onProgress: (_) {},
      ),
      throwsA(
        isA<UpdateDownloadException>().having(
          (error) => error.reason,
          'reason',
          contains('校验不匹配'),
        ),
      ),
    );
    expect(requests.map((uri) => uri.host), [
      'github.com',
      'gh-proxy.com',
      'github.com',
    ]);
    expect(await directory.list().toList(), isEmpty);
  });

  test('deletes a downloaded asset when SHA-256 does not match', () async {
    final directory = Directory('.tmp/update-test-mismatch');
    if (await directory.exists()) await directory.delete(recursive: true);
    addTearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/PinDou-windows-x64.zip')) {
        return http.Response.bytes(utf8.encode('not the release zip'), 200);
      }
      return http.Response('${'0' * 64}  PinDou-windows-x64.zip\n', 200);
    });
    addTearDown(client.close);

    await expectLater(
      downloadAndVerifyReleaseAsset(
        client: client,
        directory: directory,
        assetName: 'PinDou-windows-x64.zip',
        cancellation: UpdateCancellationToken(),
        onProgress: (_) {},
      ),
      throwsA(
        isA<UpdateDownloadException>().having(
          (error) => error.reason,
          'reason',
          contains('校验不匹配'),
        ),
      ),
    );
    expect(await directory.list().toList(), isEmpty);
  });

  test('a cancelled download never creates a file', () async {
    final directory = Directory('.tmp/update-test-cancelled');
    if (await directory.exists()) await directory.delete(recursive: true);
    addTearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    final cancellation = UpdateCancellationToken()..cancel();
    final client = MockClient((_) async => http.Response('', 200));
    addTearDown(client.close);

    await expectLater(
      downloadAndVerifyReleaseAsset(
        client: client,
        directory: directory,
        assetName: 'PinDou-android.apk',
        cancellation: cancellation,
        onProgress: (_) {},
      ),
      throwsA(isA<UpdateDownloadCancelled>()),
    );
    expect(await directory.exists(), isFalse);
  });
}
