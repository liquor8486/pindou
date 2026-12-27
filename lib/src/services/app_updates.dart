import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';

import 'user_facing_error.dart';

const updateTimeout = Duration(seconds: 20);
const updateDownloadTimeout = Duration(seconds: 45);
final repositoryUri = Uri.https('github.com', '/liquor8486/pindou');
// GitHub remains the integrity source and the primary installer source. This
// proxy is used only after a direct installer download fails; it is never
// used for SHA256SUMS.txt.
const updateMirrorBase = 'https://gh-proxy.com/';
final latestReleaseUri = repositoryUri.replace(
  path: '${repositoryUri.path}/releases/latest',
);
final _apiUri = Uri.https(
  'api.github.com',
  '/repos/liquor8486/pindou/releases/latest',
);

/// Reads the installed package version from Android/Windows package metadata.
Future<String> readInstalledAppVersion() async =>
    (await PackageInfo.fromPlatform()).version;

class UpdateCheckException implements Exception {
  const UpdateCheckException(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

class LatestRelease {
  const LatestRelease({required this.version, required this.notes});

  final Version version;
  final String notes;
}

class UpdateDownloadException implements Exception {
  const UpdateDownloadException(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

class UpdateDownloadCancelled implements Exception {
  const UpdateDownloadCancelled();
}

class UpdateCancellationToken {
  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }
}

class DownloadProgress {
  const DownloadProgress(this.received, this.total);

  final int received;
  final int? total;

  double? get fraction => total == null || total == 0
      ? null
      : (received / total!).clamp(0, 1).toDouble();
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
        ..headers['User-Agent'] = 'PinDou';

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

Future<LatestRelease> _api(
  http.Client client, {
  Duration timeout = updateTimeout,
}) async {
  final response = await _request(client, _apiUri, timeout: timeout);
  if (response.statusCode != 200) {
    throw UpdateCheckException('状态码 ${response.statusCode}');
  }
  final data = jsonDecode(response.body);
  if (data is! Map) throw const FormatException();
  final notes = data['body'];
  return LatestRelease(
    version: _version(data['tag_name']),
    notes: notes is String && notes.trim().isNotEmpty
        ? notes.trim()
        : '此版本暂无更新说明。',
  );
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
      throw UpdateCheckException('状态码 ${response.statusCode}（发布页没有版本跳转）');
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
  TlsException() => '安全连接失败',
  SocketException() || http.ClientException() => '网络不可达',
  FormatException() => '版本信息格式无效',
  UpdateCheckException(:final reason) => reason,
  _ => userFacingError(error, fallback: '请求失败，请检查网络后重试。'),
};

/// Tries the API, falls back to the canonical latest-release redirect, and
/// retries the two-source lookup once before surfacing categorized details.
Future<LatestRelease> fetchLatestRelease(
  http.Client client, {
  Duration timeout = updateTimeout,
}) async {
  for (var attempt = 0; ; attempt++) {
    try {
      return await _api(client, timeout: timeout);
    } on Exception catch (apiError) {
      try {
        final version = await _redirect(client, timeout: timeout);
        return LatestRelease(version: version, notes: 'Release 更新说明暂时无法读取。');
      } on Exception catch (pageError) {
        if (attempt == 0) continue;
        throw UpdateCheckException(
          '接口请求：${_reason(apiError)}；发布页：${_reason(pageError)}',
        );
      }
    }
  }
}

Future<Version> fetchLatestVersion(
  http.Client client, {
  Duration timeout = updateTimeout,
}) async => (await fetchLatestRelease(client, timeout: timeout)).version;

Uri latestAssetUri(String assetName) => Uri.https(
  repositoryUri.authority,
  '${repositoryUri.path}/releases/latest/download/$assetName',
);

Uri mirrorAssetUri(String assetName) =>
    Uri.parse('$updateMirrorBase${latestAssetUri(assetName)}');

String downloadFailureReason(Object error) => switch (error) {
  UpdateDownloadCancelled() => '下载已取消。',
  UpdateDownloadException(:final reason) => reason,
  TimeoutException() => '下载超时，请检查网络后重试。',
  SocketException() || http.ClientException() => '网络不可达，请检查网络后重试。',
  _ => '下载失败：${userFacingError(error, fallback: '请检查网络后重试。')}',
};

Future<void> _downloadAssetFromSource({
  required http.Client client,
  required Uri uri,
  required File partialFile,
  required UpdateCancellationToken cancellation,
  required void Function(DownloadProgress) onProgress,
  required Duration timeout,
}) async {
  final abort = Completer<void>();
  unawaited(
    cancellation.whenCancelled.then((_) {
      if (!abort.isCompleted) abort.complete();
    }),
  );
  final request = http.AbortableRequest('GET', uri, abortTrigger: abort.future)
    ..headers['User-Agent'] = 'PinDou';
  final response = await client.send(request).timeout(timeout);
  if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
  if (response.statusCode != 200) {
    await response.stream.drain<void>();
    throw UpdateDownloadException('状态码 ${response.statusCode}');
  }

  final sink = partialFile.openWrite();
  var received = 0;
  try {
    onProgress(DownloadProgress(0, response.contentLength));
    await for (final chunk in response.stream.timeout(timeout)) {
      if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
      sink.add(chunk);
      received += chunk.length;
      onProgress(DownloadProgress(received, response.contentLength));
    }
    await sink.flush();
  } finally {
    await sink.close();
  }
  if (received == 0) {
    throw const UpdateDownloadException('下载得到的安装包为空文件');
  }
}

String _downloadSourceFailure(Object error) => switch (error) {
  UpdateDownloadException(:final reason) => reason,
  TimeoutException() => '请求超时',
  SocketException() || http.ClientException() => '网络不可达',
  _ => userFacingError(error, fallback: '请求失败，请检查网络后重试。'),
};

Future<void> _downloadInstallerWithFallback({
  required http.Client client,
  required File partialFile,
  required String assetName,
  required UpdateCancellationToken cancellation,
  required void Function(DownloadProgress) onProgress,
  required Duration timeout,
}) async {
  final sources = <MapEntry<String, Uri>>[
    MapEntry('GitHub 直链', latestAssetUri(assetName)),
    MapEntry('备用镜像', mirrorAssetUri(assetName)),
  ];
  final failures = <String>[];
  for (final source in sources) {
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
    if (await partialFile.exists()) await partialFile.delete();
    try {
      await _downloadAssetFromSource(
        client: client,
        uri: source.value,
        partialFile: partialFile,
        cancellation: cancellation,
        onProgress: onProgress,
        timeout: timeout,
      );
      return;
    } on UpdateDownloadCancelled {
      rethrow;
    } on Exception catch (error) {
      failures.add('${source.key}：${_downloadSourceFailure(error)}');
    }
  }
  throw UpdateDownloadException(failures.join('；'));
}

/// Downloads an installer from GitHub first and the installer-only mirror on
/// failure. SHA256SUMS.txt always comes from the direct GitHub URL, then the
/// verified file is published from its temporary .part path.
Future<File> downloadAndVerifyReleaseAsset({
  required http.Client client,
  required Directory directory,
  required String assetName,
  required UpdateCancellationToken cancellation,
  required void Function(DownloadProgress) onProgress,
  Duration timeout = updateDownloadTimeout,
}) async {
  if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
  if (assetName.contains('/') || assetName.contains('\\')) {
    throw const UpdateDownloadException('无效的更新文件名。');
  }
  await directory.create(recursive: true);
  final partialFile = File(
    '${directory.path}${Platform.pathSeparator}$assetName.part',
  );
  final finalFile = File(
    '${directory.path}${Platform.pathSeparator}$assetName',
  );
  try {
    await _downloadInstallerWithFallback(
      client: client,
      partialFile: partialFile,
      assetName: assetName,
      cancellation: cancellation,
      onProgress: onProgress,
      timeout: timeout,
    );
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();

    final sumsResponse = await client
        .get(
          latestAssetUri('SHA256SUMS.txt'),
          headers: {'User-Agent': 'PinDou'},
        )
        .timeout(timeout);
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
    if (sumsResponse.statusCode != 200) {
      throw UpdateDownloadException('无法读取校验文件：状态码 ${sumsResponse.statusCode}。');
    }
    final expected = _expectedSha256(sumsResponse.body, assetName);
    if (expected == null) {
      throw const UpdateDownloadException('SHA256SUMS.txt 中没有该安装包的校验值。');
    }
    final actual = await sha256.bind(partialFile.openRead()).first;
    if (actual.toString().toLowerCase() != expected) {
      throw const UpdateDownloadException('SHA-256 校验不匹配，已删除损坏文件。');
    }
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
    if (await finalFile.exists()) await finalFile.delete();
    return await partialFile.rename(finalFile.path);
  } on UpdateDownloadCancelled {
    rethrow;
  } on UpdateDownloadException {
    rethrow;
  } on TimeoutException {
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
    throw const UpdateDownloadException('下载超时，请检查网络后重试。');
  } on SocketException {
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
    throw const UpdateDownloadException('网络不可达，请检查网络后重试。');
  } on http.ClientException {
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
    throw const UpdateDownloadException('网络不可达，请检查网络后重试。');
  } on Exception {
    if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
    rethrow;
  } finally {
    if (await partialFile.exists()) await partialFile.delete();
    if (cancellation.isCancelled && await finalFile.exists()) {
      await finalFile.delete();
    }
  }
}

String? _expectedSha256(String sums, String assetName) {
  for (final line in const LineSplitter().convert(sums)) {
    final match = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$').firstMatch(line);
    if (match != null && match.group(2) == assetName) {
      return match.group(1)!.toLowerCase();
    }
  }
  return null;
}
