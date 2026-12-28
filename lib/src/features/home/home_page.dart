import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/pattern_record.dart';
import '../../domain/bead_color.dart';
import '../../domain/chart_import.dart';
import '../../domain/pattern_sheet.dart';
import '../../services/app_services.dart';
import '../../services/image_link_import.dart';
import '../../services/user_facing_error.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';
import '../account/account_page.dart';
import '../community/community_page.dart';
import '../library/pattern_library_page.dart';
import '../library/pattern_thumbnail.dart';
import '../pattern/pattern_page.dart';
import 'canvas_page.dart';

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
  bool _openingCanvas = false;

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
                const SizedBox(height: 10),
                Text(
                  '${sheet.width} × ${sheet.height} · ${sheet.inventory.length} 色 · ${sheet.beadCount} 颗',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '按格子底色匹配 MARD，请与原图核对。',
                  style: TextStyle(color: PinDouTheme.subtleInk(ctx)),
                ),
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

  Future<void> _openFreeCanvas() async {
    if (_busy || _openingCanvas) return;
    setState(() => _openingCanvas = true);
    try {
      final palette = await _paletteFuture;
      if (!mounted) return;
      final config = await showCanvasSetup(context, palette);
      if (config == null || !mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => FreeCanvasEditorPage(
            initialConfig: config,
            palette: palette,
            repository: _services.patterns,
            onSaved: () => select(1),
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        showAppNotice(
          context,
          '自由画布暂时无法打开：${userFacingError(error)}',
          kind: NoticeKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _openingCanvas = false);
    }
  }

  int tab = 0;
  static const labels = ['创作', '作品空间', '社区', '我的'];
  static const icons = [
    Icons.auto_awesome_outlined,
    Icons.grid_view_outlined,
    Icons.public_outlined,
    Icons.person_outline_rounded,
  ];
  static const activeIcons = [
    Icons.auto_awesome_rounded,
    Icons.grid_view_rounded,
    Icons.public_rounded,
    Icons.person_rounded,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  autofocus: true,
                  maxLines: 2,
                  onChanged: (v) => input = v,
                  decoration: const InputDecoration(labelText: '图片链接或分享文字'),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: asChart,
                  onChanged: (v) => update(() => asChart = v ?? false),
                  title: const Text('按已有色号网格识别'),
                ),
                Text(
                  '仅下载公开图片。分享页需提供公开配图，不读取登录信息。',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: PinDouTheme.subtleInk(ctx),
                  ),
                ),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);

    final importEntries = [
      (
        '图片生成',
        Icons.image_outlined,
        '插画或照片',
        PinDouTheme.forest,
        () => _chooseImage(ImageSource.gallery),
      ),
      (
        '像素画生成',
        Icons.grid_on_rounded,
        '按像素网格生成',
        PinDouTheme.slate,
        () => _chooseImage(ImageSource.gallery, pixel: true),
      ),
      (
        '色号图识别',
        Icons.palette_outlined,
        '还原彩色网格',
        const Color(0xFFC59638),
        () => _chooseImage(ImageSource.gallery, chart: true),
      ),
      ('链接导入', Icons.link_rounded, '粘贴公开分享链接', PinDouTheme.coral, _openLink),
    ];

    return StudioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: IndexedStack(
          index: tab,
          children: [
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                    children: [
                      Row(
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11),
                              boxShadow: [
                                BoxShadow(
                                  color: dark
                                      ? const Color(0x40000000)
                                      : const Color(0x1A362B22),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/brand/pindou.png',
                              width: 40,
                              height: 40,
                              semanticLabel: 'PinDou 应用图标',
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PinDou',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '拼豆工作室 · STUDIO',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                    color: subtle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          GlassSurface(
                            radius: 999,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const PerlerBeadSwatch(
                                    color: PinDouTheme.leaf,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'MARD 221',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: subtle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      GlassSurface(
                        key: const ValueKey('open-free-canvas'),
                        radius: 25,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(25),
                          onTap: _busy || _openingCanvas
                              ? null
                              : _openFreeCanvas,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: PinDouTheme.coral.withValues(
                                      alpha: dark ? .22 : .12,
                                    ),
                                    borderRadius: BorderRadius.circular(17),
                                    border: Border.all(
                                      color: PinDouTheme.coral.withValues(
                                        alpha: .24,
                                      ),
                                    ),
                                  ),
                                  child: const Center(
                                    child: PerlerBeadSwatch(
                                      color: PinDouTheme.coral,
                                      size: 27,
                                      elevated: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '自由画布',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '设置板型、尺寸与色系，进入专属绘制空间',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: subtle,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 15,
                                  color: subtle.withValues(alpha: .8),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Text(
                                  '导入素材生成',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '把灵感拼成一张图纸',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: subtle,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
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
                      const SizedBox(height: 10),
                      if (_busy)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: const LinearProgressIndicator(minHeight: 4),
                          ),
                        ),
                      LayoutBuilder(
                        builder: (_, box) => Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final item in importEntries)
                              SizedBox(
                                width: (box.maxWidth - 10) / 2,
                                child: GlassSurface(
                                  radius: 22,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(22),
                                    onTap: _busy ? null : item.$5,
                                    child: Padding(
                                      padding: const EdgeInsets.all(13),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  color: item.$4.withValues(
                                                    alpha: dark ? .20 : .11,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: item.$4.withValues(
                                                      alpha: dark ? .32 : .18,
                                                    ),
                                                  ),
                                                ),
                                                child: Icon(
                                                  item.$2,
                                                  color: dark
                                                      ? Color.lerp(
                                                          item.$4,
                                                          Colors.white,
                                                          .32,
                                                        )
                                                      : item.$4,
                                                  size: 20,
                                                ),
                                              ),
                                              const Spacer(),
                                              Icon(
                                                Icons.arrow_forward_ios_rounded,
                                                size: 12,
                                                color: subtle.withValues(
                                                  alpha: .65,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            item.$1,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item.$3,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: subtle,
                                            ),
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
              AccountPage(
                services: _services,
                onOpenLibrary: () => select(1),
                onOpenFreeCanvas: _openFreeCanvas,
                onOpenCommunity: () => select(2),
              )
            else
              const SizedBox(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: GlassSurface(
                radius: 34,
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
                              borderRadius: BorderRadius.circular(28),
                              onTap: () => select(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOutCubic,
                                decoration: BoxDecoration(
                                  gradient: tab == i
                                      ? LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: dark
                                              ? const [
                                                  Color(0xFF332D28),
                                                  Color(0xFF28231F),
                                                ]
                                              : const [
                                                  Color(0xF0F5EFE7),
                                                  Color(0xE0EBE0D3),
                                                ],
                                        )
                                      : null,
                                  borderRadius: BorderRadius.circular(28),
                                  border: tab == i
                                      ? Border.all(
                                          color: dark
                                              ? Colors.white.withValues(
                                                  alpha: .16,
                                                )
                                              : Colors.white.withValues(
                                                  alpha: .92,
                                                ),
                                        )
                                      : null,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      tab == i ? activeIcons[i] : icons[i],
                                      size: 21,
                                      color: tab == i
                                          ? (dark
                                                ? scheme.onSurface
                                                : PinDouTheme.ink)
                                          : subtle,
                                    ),
                                    const SizedBox(height: 1.5),
                                    Text(
                                      labels[i],
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: tab == i
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: tab == i
                                            ? (dark
                                                  ? scheme.onSurface
                                                  : PinDouTheme.ink)
                                            : subtle,
                                      ),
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
      ),
    );
  }
}

PatternSheet _recognize((Uint8List, BeadPalette) data) =>
    recognizeChart(data.$1, data.$2);
