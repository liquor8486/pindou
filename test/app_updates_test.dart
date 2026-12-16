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
    'retries once and preserves HTTP status when both sources fail',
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
              .having((error) => error.reason, 'reason', contains('HTTP 503'))
              .having((error) => error.reason, 'reason', contains('HTTP 404')),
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
}
