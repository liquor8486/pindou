import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/bead_color.dart';
import '../../services/app_services.dart';
import '../community/community_page.dart';
import '../../widgets/glass_surface.dart';
import 'canvas_page.dart';
import '../../services/user_facing_error.dart';
import '../../widgets/app_notice.dart';
import '../../domain/chart_import.dart';
import '../../domain/pattern_sheet.dart';
import '../../data/pattern_record.dart';
import '../library/pattern_thumbnail.dart';
import '../../services/image_link_import.dart';
import '../account/account_page.dart';
import '../library/pattern_library_page.dart';
import '../pattern/pattern_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({this.services, super.key});

  final AppServices? services;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppServices get _services => widget.services ?? AppServices.offlineForTests;
  final Future<BeadPalette> _paletteFuture = BeadPalette.load();
  final ImagePicker _picker = ImagePicker();
  bool _busy = false;

  Future<void> _chooseImage(
    ImageSource source, {
    Uri? link,
    bool chart = false,
    bool pixel = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      late final Uint8List bytes;
      if (link != null) {
        bytes = await importImageLink(link);
      } else {
        final file = await _picker.pickImage(
          source: source,
          requestFullMetadata: false,
        );
        if (file == null || !mounted) return;
        bytes = await file.readAsBytes();
      }
      if (!mounted) return;
      if (bytes.lengthInBytes > 30 * 1024 * 1024) {
        throw const FormatException('图片大于 30 MB，请先缩小后再试。');
      }
      final imageProvider = ResizeImage(
        MemoryImage(bytes),
        width: 2048,
        height: 2048,
        policy: ResizeImagePolicy.fit,
      );
      Object? imageDecodeError;
      await precacheImage(
        imageProvider,
        context,
        onError: (error, _) => imageDecodeError = error,
      );
      if (!mounted) return;
      if (imageDecodeError != null) {
        throw const FormatException('图片无法解码，请尝试使用其他图片。');
      }
      final palette = await _paletteFuture;
      if (!mounted) return;
      if (chart) {
        final sheet = await compute(_recognize, (bytes, palette));
        if (!mounted) return;
        final row = PatternRecord.fromSheet(
          id: 'chart-preview',
          userId: null,
          name: '识别图纸',
          sheet: sheet,
          now: DateTime.now(),
          syncStatus: PatternSyncStatus.localOnly,
        );
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('核对色号图'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 240,
                  height: 180,
                  child: PatternThumbnail(record: row),
                ),
                Text(
                  '${sheet.width} × ${sheet.height} · ${sheet.inventory.length} 色 · ${sheet.beadCount} 颗',
                ),
                const Text('按格子底色匹配 MARD，请与原图核对。'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('保存到空间'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        await _services.patterns.saveGeneratedSheet(sheet, name: '识别图纸');
        if (mounted) select(1);
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PatternPage(
            imageBytes: bytes,
            pixelArt: pixel,
            palette: palette,
            mergeStrength: _services.settings.colorMergeStrength,
            repository: _services.patterns,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        showAppNotice(
          context,
          '图片处理失败：${userFacingError(error, fallback: '请检查图片后重试。')}',
          kind: NoticeKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int tab = 0;
  static const labels = ['创作', '作品空间', '社区', '我的'];
  static const icons = [
    Icons.auto_awesome_outlined,
    Icons.grid_view_rounded,
    Icons.public_outlined,
    Icons.person_outline,
  ];
  final visited = <int>{0};
  void select(int n) => setState(() {
    tab = n;
    visited.add(n);
  });

  Future<void> _openLink() async {
    var input = '', asChart = false;
    final result = await showDialog<(String, bool)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('链接导入'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  autofocus: true,
                  maxLines: 2,
                  onChanged: (v) => input = v,
                  decoration: const InputDecoration(labelText: '图片链接或分享文字'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: asChart,
                  onChanged: (v) => update(() => asChart = v ?? false),
                  title: const Text('按已有色号网格识别'),
                ),
                const Text('仅下载公开图片。分享页需提供公开配图，不读取登录信息。'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, (input, asChart)),
              child: const Text('导入'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    try {
      await _chooseImage(
        ImageSource.gallery,
        link: sharedImageUri(result.$1),
        chart: result.$2,
      );
    } catch (e) {
      if (mounted) {
        showAppNotice(context, userFacingError(e), kind: NoticeKind.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: tab,
        children: [
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/brand/pindou.png',
                          width: 36,
                          height: 36,
                          semanticLabel: 'PinDou 应用图标',
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'PinDou',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    FutureBuilder<BeadPalette>(
                      future: _paletteFuture,
                      builder: (ctx, snap) {
                        if (!snap.hasData) {
                          return SizedBox(
                            height: 230,
                            child: Center(
                              child: snap.hasError
                                  ? const Text('色卡暂不可用')
                                  : const CircularProgressIndicator(),
                            ),
                          );
                        }
                        return FreeCanvas(
                          palette: snap.requireData,
                          repository: _services.patterns,
                          onSaved: () => select(1),
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '导入素材生成',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (Platform.isAndroid)
                          GlassIconAction(
                            icon: Icons.camera_alt_outlined,
                            tooltip: '拍照生成',
                            onPressed: () => _chooseImage(ImageSource.camera),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_busy) const LinearProgressIndicator(),
                    LayoutBuilder(
                      builder: (_, box) => Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final item in [
                            (
                              '图片生成',
                              Icons.image_outlined,
                              '插画或照片',
                              () => _chooseImage(ImageSource.gallery),
                            ),
                            (
                              '像素画生成',
                              Icons.grid_on,
                              '按像素网格生成',
                              () => _chooseImage(
                                ImageSource.gallery,
                                pixel: true,
                              ),
                            ),
                            (
                              '色号图识别',
                              Icons.palette_outlined,
                              '还原彩色网格',
                              () => _chooseImage(
                                ImageSource.gallery,
                                chart: true,
                              ),
                            ),
                            ('链接导入', Icons.link, '粘贴公开分享链接', _openLink),
                          ])
                            SizedBox(
                              width: (box.maxWidth - 10) / 2,
                              child: GlassSurface(
                                radius: 18,
                                child: InkWell(
                                  onTap: _busy ? null : item.$4,
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          item.$2,
                                          color: scheme.primary,
                                          size: 24,
                                        ),
                                        const SizedBox(height: 9),
                                        Text(
                                          item.$1,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        Text(
                                          item.$3,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (visited.contains(1))
            PatternLibraryPage(services: _services)
          else
            const SizedBox(),
          if (visited.contains(2))
            ListenableBuilder(
              listenable: _services.auth,
              builder: (_, _) => CommunityPage(
                key: ValueKey(_services.auth.currentUser?.id),
                services: _services,
                onAccount: () => select(3),
              ),
            )
          else
            const SizedBox(),
          if (visited.contains(3))
            AccountPage(services: _services)
          else
            const SizedBox(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: GlassSurface(
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Expanded(
                        child: Semantics(
                          selected: tab == i,
                          button: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(30),
                            onTap: () => select(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              decoration: BoxDecoration(
                                color: tab == i
                                    ? scheme.primary.withValues(alpha: .15)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    icons[i],
                                    color: tab == i
                                        ? scheme.primary
                                        : scheme.onSurface,
                                  ),
                                  Text(
                                    labels[i],
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

PatternSheet _recognize((Uint8List, BeadPalette) data) =>
    recognizeChart(data.$1, data.$2);
