import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:pub_semver/pub_semver.dart';

const appVersion = '0.2.3';
const updateTimeout = Duration(seconds: 20);
final repositoryUri = Uri.https('github.com', '/liquor8486/pindou');
final latestReleaseUri = repositoryUri.replace(
  path: '${repositoryUri.path}/releases/latest',
);
final _apiUri = Uri.https(
  'api.github.com',
  '/repos/liquor8486/pindou/releases/latest',
);

class UpdateCheckException implements Exception {
  const UpdateCheckException(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

Version _version(Object? tag) {
  if (tag is! String) throw const FormatException();
  return Version.parse(tag.startsWith('v') ? tag.substring(1) : tag);
}

Future<http.Response> _request(
  http.Client client,
  Uri uri, {
  bool head = false,
  Duration timeout = updateTimeout,
}) async {
  final abort = Completer<void>();
  final request =
      http.AbortableRequest(
          head ? 'HEAD' : 'GET',
          uri,
          abortTrigger: abort.future,
        )
        ..followRedirects = false
        ..headers['Accept'] = head ? 'text/html' : 'application/vnd.github+json'
        ..headers['User-Agent'] = 'PinDou/$appVersion';

  return client
      .send(request)
      .then(http.Response.fromStream)
      .timeout(
        timeout,
        onTimeout: () {
          abort.complete();
          throw TimeoutException('release check');
        },
      );
}

Future<Version> _api(
  http.Client client, {
  Duration timeout = updateTimeout,
}) async {
  final response = await _request(client, _apiUri, timeout: timeout);
  if (response.statusCode != 200) {
    throw UpdateCheckException('HTTP ${response.statusCode}');
  }
  final data = jsonDecode(response.body);
  return _version(data is Map ? data['tag_name'] : null);
}

Future<Version> _redirect(
  http.Client client, {
  Duration timeout = updateTimeout,
}) async {
  var uri = latestReleaseUri;
  final tagPath = '${repositoryUri.path}/releases/tag/';
  for (var hop = 0; hop < 3; hop++) {
    final response = await _request(client, uri, head: true, timeout: timeout);
    if (!const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
      throw UpdateCheckException('HTTP ${response.statusCode}（发布页没有版本跳转）');
    }
    final location = response.headers['location'];
    if (location == null || location.isEmpty) {
      throw const FormatException();
    }
    uri = uri.resolve(location);
    if (!uri.isScheme('https') ||
        uri.authority != repositoryUri.authority ||
        !uri.path.startsWith('${repositoryUri.path}/')) {
      throw const UpdateCheckException('无效的版本跳转地址');
    }
    if (uri.path.startsWith(tagPath)) {
      return _version(uri.path.substring(tagPath.length));
    }
  }
  throw const UpdateCheckException('版本跳转次数过多');
}

String _reason(Exception error) => switch (error) {
  TimeoutException() => '请求超时（20 秒）',
  TlsException() => '安全连接失败（TLS）',
  SocketException() || http.ClientException() => '网络不可达',
  FormatException() => '版本信息格式无效',
  UpdateCheckException(:final reason) => reason,
  _ => '请求异常：$error',
};

/// Tries the API, falls back to the canonical latest-release redirect, and
/// retries the two-source lookup once before surfacing categorized details.
Future<Version> fetchLatestVersion(
  http.Client client, {
  Duration timeout = updateTimeout,
}) async {
  for (var attempt = 0; ; attempt++) {
    try {
      return await _api(client, timeout: timeout);
    } on Exception catch (apiError) {
      try {
        return await _redirect(client, timeout: timeout);
      } on Exception catch (pageError) {
        if (attempt == 0) continue;
        throw UpdateCheckException(
          'API：${_reason(apiError)}；发布页：${_reason(pageError)}',
        );
      }
    }
  }
}
