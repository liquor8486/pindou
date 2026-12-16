import 'package:material_ui/material_ui.dart';

import '../../services/app_updates.dart';
import '../../services/update_installer.dart';

class UpdateInstallDialog extends StatefulWidget {
  const UpdateInstallDialog({
    required this.release,
    required this.installService,
    super.key,
  });

  final LatestRelease release;
  final UpdateInstallService installService;

  @override
  State<UpdateInstallDialog> createState() => _UpdateInstallDialogState();
}

class _UpdateInstallDialogState extends State<UpdateInstallDialog> {
  UpdateCancellationToken _cancellation = UpdateCancellationToken();
  DownloadProgress _progress = const DownloadProgress(0, null);
  bool _busy = false;
  String? _error;
  String? _result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _progress = const DownloadProgress(0, null);
      _cancellation = UpdateCancellationToken();
    });
    try {
      final result = await widget.installService.downloadAndInstall(
        release: widget.release,
        cancellation: _cancellation,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
      );
      if (mounted) setState(() => _result = result);
    } on UpdateDownloadCancelled {
      // The user closed the progress dialog while cancelling the transfer.
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is UpdateInstallException
              ? error.message
              : downloadFailureReason(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _cancel() {
    _cancellation.cancel();
    setState(() => _busy = false);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    if (_busy) _cancellation.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fraction = _progress.fraction;
    final percent = fraction == null ? null : (fraction * 100).round();
    final downloadedMb = _progress.received / (1024 * 1024);
    final totalMb = _progress.total == null
        ? null
        : _progress.total! / (1024 * 1024);
    return AlertDialog(
      title: Text(
        _result == null
            ? _error == null
                  ? '正在更新到 v${widget.release.version}'
                  : '更新下载失败'
            : '更新文件已准备好',
      ),
      content: _result != null
          ? Text(_result!)
          : _error != null
          ? Text(_error!)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(value: fraction),
                const SizedBox(height: 12),
                Text(
                  percent == null
                      ? '已下载 ${downloadedMb.toStringAsFixed(1)} MB'
                      : '下载中 $percent% · ${downloadedMb.toStringAsFixed(1)} / '
                            '${totalMb!.toStringAsFixed(1)} MB',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text('下载完成后将校验 SHA-256，再启动对应平台的安装流程。'),
              ],
            ),
      actions: [
        if (_busy)
          TextButton(onPressed: _cancel, child: const Text('取消下载'))
        else if (_error != null) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
          FilledButton(onPressed: _start, child: const Text('重试')),
        ] else
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('完成'),
          ),
      ],
    );
  }
}
