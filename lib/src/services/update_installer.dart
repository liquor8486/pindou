import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'app_updates.dart';
import 'user_facing_error.dart';

class UpdateInstallException implements Exception {
  const UpdateInstallException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class UpdateInstallService {
  Future<String> downloadAndInstall({
    required LatestRelease release,
    required UpdateCancellationToken cancellation,
    required void Function(DownloadProgress progress) onProgress,
  });
}

class PlatformUpdateInstallService implements UpdateInstallService {
  PlatformUpdateInstallService({http.Client Function()? clientFactory})
    : _clientFactory = clientFactory ?? http.Client.new;

  static const _androidChannel = MethodChannel(
    'com.liquor8486.pindou/update_installer',
  );
  final http.Client Function() _clientFactory;
  File? _verifiedAndroidApk;

  @override
  Future<String> downloadAndInstall({
    required LatestRelease release,
    required UpdateCancellationToken cancellation,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    final String assetName;
    final Directory downloadDirectory;
    if (Platform.isAndroid) {
      assetName = 'PinDou-android.apk';
      downloadDirectory = await getTemporaryDirectory();
    } else if (Platform.isWindows) {
      assetName = 'PinDou-windows-x64.zip';
      downloadDirectory =
          await getDownloadsDirectory() ?? await getTemporaryDirectory();
    } else {
      throw const UpdateInstallException('此平台暂不支持应用内更新。');
    }

    final client = _clientFactory();
    try {
      File file;
      if (Platform.isAndroid &&
          _verifiedAndroidApk != null &&
          await _verifiedAndroidApk!.exists()) {
        file = _verifiedAndroidApk!;
        onProgress(const DownloadProgress(1, 1));
      } else {
        file = await downloadAndVerifyReleaseAsset(
          client: client,
          directory: downloadDirectory,
          assetName: assetName,
          cancellation: cancellation,
          onProgress: onProgress,
        );
        if (Platform.isAndroid) _verifiedAndroidApk = file;
      }
      if (cancellation.isCancelled) throw const UpdateDownloadCancelled();

      if (Platform.isAndroid) {
        final allowed = await _androidChannel.invokeMethod<bool>(
          'requestInstallPermission',
        );
        if (cancellation.isCancelled) throw const UpdateDownloadCancelled();
        if (allowed != true) {
          throw const UpdateInstallException(
            '尚未允许 PinDou 安装未知应用。请在系统设置中开启权限后返回，再点“重试”。',
          );
        }
        await _androidChannel.invokeMethod<void>('installApk', {
          'path': file.path,
        });
        return 'SHA-256 校验通过，已打开 Android 系统安装界面。';
      }

      try {
        await Process.start('explorer.exe', [file.parent.path]);
      } on ProcessException {
        throw UpdateInstallException(
          '已下载并校验通过，但无法打开下载文件夹：${file.parent.path}。',
        );
      }
      return 'SHA-256 校验通过，已打开下载文件夹。请解压 '
          'PinDou-windows-x64.zip；请先退出旧版，再覆盖并启动。';
    } on PlatformException catch (error) {
      throw UpdateInstallException(
        userFacingError(error, fallback: '无法启动系统安装器，请检查应用权限。'),
      );
    } finally {
      client.close();
    }
  }
}
