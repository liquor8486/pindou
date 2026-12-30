import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/pattern_record.dart';
import '../../data/pattern_repository.dart';
import '../../domain/bead_color.dart';
import '../../domain/color_merge_strength.dart';
import '../../domain/pattern_exporter.dart';
import '../../domain/pattern_preview.dart';
import '../../domain/pattern_sheet.dart';
import '../../domain/subject_pattern_generator.dart';
import '../../services/user_facing_error.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/transparency_checkerboard.dart';
import '../crop/crop_page.dart';

class PatternPage extends StatefulWidget {
  const PatternPage({
    required this.imageBytes,
    this.pixelArt = false,
    required this.palette,
    this.mergeStrength = ColorMergeStrength.balanced,
    this.repository,
    super.key,
  });

  final Uint8List imageBytes;
  final bool pixelArt;
  final BeadPalette palette;
  final ColorMergeStrength mergeStrength;
  final PatternRepository? repository;

  @override
  State<PatternPage> createState() => _PatternPageState();
}

class _PatternPageState extends State<PatternPage>
    with SingleTickerProviderStateMixin {
  late Uint8List _imageBytes = widget.imageBytes;
  int _detailAdjustment = 0;
  int _baseLongEdge = 52;
  bool _generating = false;
  bool _backgroundChoiceAvailable = false;
  bool _preserveBackground = false;
  int _referenceLongEdge = 52;
  SubjectComplexity _complexity = SubjectComplexity.simple;
  String? _error;
  PatternSheet? _sheet;
  String? _savedMessage;
  String? _savedRecordId;
  late final TabController _tabs = TabController(length: 2, vsync: this);

  int get _minimumLongEdge => 52;

  int get _maximumLongEdge => 104;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _generate();
    });
  }

  Future<void> _generate() async {
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final result = await compute<Map<String, Object?>, Map<String, Object?>>(
        _generateInBackground,
        <String, Object?>{
          'bytes': _imageBytes,
          'pixelArt': widget.pixelArt,
          'detailAdjustment': _detailAdjustment,
          'preserveBackground': _backgroundChoiceAvailable
              ? _preserveBackground
              : null,
          'mergeStrength': widget.mergeStrength.name,
          'colors': widget.palette.colors
              .map(
                (color) => <Object?>[
                  color.code,
                  color.series,
                  color.hex,
                  color.red,
                  color.green,
                  color.blue,
                ],
              )
              .toList(growable: false),
        },
      );
      final byCode = {
        for (final color in widget.palette.colors) color.code: color,
      };
      final cells = (result['cells'] as List<Object?>)
          .map((code) => code == null ? null : byCode[code as String])
          .toList(growable: false);
      final colors = (result['palette'] as List<Object?>)
          .map((code) => byCode[code as String]!)
          .toList(growable: false);
      if (!mounted) return;
      final generatedSheet = PatternSheet(
        width: result['width']! as int,
        height: result['height']! as int,
        cells: cells,
        palette: colors,
      );
      setState(() {
        _sheet = generatedSheet;
        _savedMessage = null;
        _complexity = SubjectComplexity.values.firstWhere(
          (value) => value.name == result['complexity'],
          orElse: () => SubjectComplexity.medium,
        );
        _referenceLongEdge = result['referenceLongEdge']! as int;
        final diagnostics = result['diagnostics'] as Map<String, Object?>?;
        final sizeDecision =
            diagnostics?['sizeDecision'] as Map<String, Object?>?;
        _baseLongEdge =
            sizeDecision?['referenceLongEdge'] as int? ?? _referenceLongEdge;
        _backgroundChoiceAvailable =
            result['backgroundChoiceAvailable']! as bool;
        if (result['backgroundPreferenceRecommended']! as bool) {
          _preserveBackground = result['preserveBackground']! as bool;
        }
      });
      final repository = widget.repository;
      if (repository != null) {
        try {
          final saved = _savedRecordId == null
              ? await repository.saveGeneratedSheet(generatedSheet)
              : await repository.updateGeneratedSheet(
                  _savedRecordId!,
                  generatedSheet,
                );
          _savedRecordId = saved.id;
          if (mounted) {
            setState(() => _savedMessage = _statusLabel(saved.syncStatus));
          }
        } catch (error) {
          if (mounted) {
            setState(
              () => _savedMessage =
                  '本机保存失败：${userFacingError(error, fallback: '请检查存储空间和权限。')}',
            );
          }
        }
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = userFacingError(error, fallback: '图纸生成失败，请重新选择图片后重试。'),
        );
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _adjustDetail(int delta) async {
    if (_generating) return;
    setState(() {
      final target = (_referenceLongEdge + delta).clamp(52, 104).toInt();
      _detailAdjustment = target - _baseLongEdge;
    });
    await _generate();
  }

  Future<void> _setPreserveBackground(bool value) async {
    if (_generating) return;
    setState(() => _preserveBackground = value);
    await _generate();
  }

  Future<void> _adjustRange() async {
    final cropped = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(builder: (_) => CropPage(imageBytes: _imageBytes)),
    );
    if (cropped == null || !mounted) return;
    setState(() {
      _imageBytes = cropped;
      _detailAdjustment = 0;
      _backgroundChoiceAvailable = false;
      _preserveBackground = false;
    });
    await _generate();
  }

  Future<void> _sharePattern() async {
    final sheet = _sheet;
    if (sheet == null) return;
    try {
      final cellPixels = sheet.size >= 68
          ? 24
          : sheet.size >= 42
          ? 34
          : 44;
      final bytes = PatternExporter.render(sheet, cellPixels: cellPixels);
      final file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}PinDou-${sheet.width}x${sheet.height}-${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          title: 'PinDou ${sheet.width}×${sheet.height} 图纸',
          text: '由 PinDou 本地生成 · ${sheet.beadCount} 颗豆',
          files: [XFile(file.path, mimeType: 'image/png')],
          fileNameOverrides: ['PinDou-${sheet.width}x${sheet.height}.png'],
        ),
      );
    } catch (error) {
      if (mounted) {
        showAppNotice(
          context,
          '导出失败：${userFacingError(error, fallback: '请检查存储权限后重试。')}',
          kind: NoticeKind.error,
        );
      }
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sheet = _sheet;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    return StudioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('图纸生成'),
          actions: [
            GlassIconAction(
              tooltip: '调整范围',
              onPressed: _adjustRange,
              icon: Icons.crop_free_rounded,
            ),
            if (sheet != null) ...[
              const SizedBox(width: 8),
              GlassIconAction(
                tooltip: '分享图纸图片',
                onPressed: _sharePattern,
                icon: Icons.ios_share_rounded,
              ),
            ],
            const SizedBox(width: 10),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 26),
                      children: [
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          GlassSurface(
                            radius: 18,
                            tint: PinDouTheme.coral.withValues(alpha: .16),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                '生成失败：$_error',
                                style: const TextStyle(
                                  color: PinDouTheme.coral,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (_generating) ...[
                          const SizedBox(height: 36),
                          const Center(child: CircularProgressIndicator()),
                          const SizedBox(height: 12),
                          Center(
                            child: Text(
                              '正在识别主体并生成比例图纸…',
                              style: TextStyle(
                                color: subtle,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        if (sheet != null && !_generating) ...[
                          const SizedBox(height: 10),
                          _SummaryCard(
                            sheet: sheet,
                            complexity: _complexity,
                            referenceLongEdge: _referenceLongEdge,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed:
                                      _generating ||
                                          sheet.size <= _minimumLongEdge
                                      ? null
                                      : () => _adjustDetail(-6),
                                  icon: const Icon(Icons.remove_rounded),
                                  label: const Text('更简单'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed:
                                      _generating ||
                                          sheet.size >= _maximumLongEdge
                                      ? null
                                      : () => _adjustDetail(6),
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('更精细'),
                                ),
                              ),
                            ],
                          ),
                          if (_backgroundChoiceAvailable) ...[
                            const SizedBox(height: 6),
                            SwitchListTile.adaptive(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              title: const Text(
                                '保留背景',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              value: _preserveBackground,
                              onChanged: _generating
                                  ? null
                                  : _setPreserveBackground,
                            ),
                          ],
                          if (_savedMessage != null) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const PerlerBeadSwatch(
                                  color: PinDouTheme.leaf,
                                  size: 14,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    '图纸已保存：$_savedMessage',
                                    style: TextStyle(
                                      color: dark
                                          ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                          : PinDouTheme.forest,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          PatternResultTabs(
                            controller: _tabs,
                            sheet: sheet,
                            onShare: _sharePattern,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _statusLabel(PatternSyncStatus status) {
  return switch (status) {
    PatternSyncStatus.localOnly => '仅本地',
    PatternSyncStatus.pending => '待同步',
    PatternSyncStatus.synced => '已同步',
    PatternSyncStatus.failed => '同步失败（本地已保存）',
  };
}

Map<String, Object?> _generateInBackground(Map<String, Object?> message) {
  final rows = message['colors']! as List<Object?>;
  final colors = rows
      .map((row) {
        final values = row! as List<Object?>;
        return BeadColor(
          code: values[0]! as String,
          series: values[1]! as String,
          hex: values[2]! as String,
          red: values[3]! as int,
          green: values[4]! as int,
          blue: values[5]! as int,
        );
      })
      .toList(growable: false);
  final result = SubjectPatternGenerator.generate(
    imageBytes: message['bytes']! as Uint8List,
    pixelArt: message['pixelArt'] == true,
    colors: colors,
    detailAdjustment: message['detailAdjustment']! as int,
    preserveBackground: message['preserveBackground'] as bool?,
    mergeStrength: ColorMergeStrength.values.firstWhere(
      (strength) => strength.name == message['mergeStrength'],
      orElse: () => ColorMergeStrength.balanced,
    ),
  );
  final sheet = result.sheet;
  return <String, Object?>{
    'width': sheet.width,
    'height': sheet.height,
    'cells': sheet.cells.map((color) => color?.code).toList(growable: false),
    'palette': sheet.palette.map((color) => color.code).toList(growable: false),
    'complexity': result.complexity.name,
    'referenceLongEdge': result.referenceLongEdge,
    'backgroundChoiceAvailable': result.backgroundChoiceAvailable,
    'backgroundPreferenceRecommended': true,
    'preserveBackground': result.preserveBackground,
    'imageType': result.imageType.name,
    'diagnostics': result.diagnostics,
  };
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.sheet,
    required this.complexity,
    required this.referenceLongEdge,
  });

  final PatternSheet sheet;
  final SubjectComplexity complexity;
  final int referenceLongEdge;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xDD25211E), Color(0xCC271F1B)]
              : const [Color(0xF0F6F1EA), Color(0xF5FAF8F4), Color(0xEEF4E4D9)],
        ),
        border: Border.all(
          width: 1.2,
          color: dark
              ? Colors.white.withValues(alpha: .16)
              : Colors.white.withValues(alpha: .94),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            const PerlerBeadSwatch(
              color: PinDouTheme.coral,
              size: 26,
              elevated: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${sheet.width}×${sheet.height} · ${sheet.inventory.length} 色 · ${sheet.beadCount} 颗',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${switch (complexity) {
                      SubjectComplexity.simple => '简单',
                      SubjectComplexity.medium => '中等',
                      SubjectComplexity.complex => '复杂',
                    }}图 · 自动参考长边 $referenceLongEdge 格',
                    style: TextStyle(fontSize: 12, color: subtle),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PatternResultTabs extends StatefulWidget {
  final VoidCallback? onShare;
  const PatternResultTabs({
    this.onShare,
    required this.controller,
    required this.sheet,
    super.key,
  });

  final TabController controller;
  final PatternSheet sheet;

  @override
  State<PatternResultTabs> createState() => _PatternResultTabsState();
}

class _PatternResultTabsState extends State<PatternResultTabs> {
  bool _showColorCodes = false;
  String? _highlightedColorCode;

  @override
  void didUpdateWidget(covariant PatternResultTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sheet != widget.sheet &&
        !widget.sheet.inventory.containsKey(_highlightedColorCode)) {
      _highlightedColorCode = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    final activeColor = dark ? theme.colorScheme.primary : PinDouTheme.forest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          radius: 20,
          child: TabBar(
            controller: widget.controller,
            dividerColor: Colors.transparent,
            labelColor: activeColor,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800),
            unselectedLabelColor: subtle,
            indicatorColor: activeColor,
            tabs: const [
              Tab(text: '图纸'),
              Tab(text: '用量清单'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) => widget.controller.index == 0
              ? _patternTab(context, activeColor)
              : _InventoryList(sheet: widget.sheet),
        ),
        if (widget.onShare != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.onShare,
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('导出并分享图纸图片'),
            style: OutlinedButton.styleFrom(
              foregroundColor: activeColor,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _patternTab(BuildContext context, Color activeColor) {
    final sheet = widget.sheet;
    final subtle = PinDouTheme.subtleInk(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: SizedBox(
              height: 430,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Center(
                  child: PatternViewer(
                    sheet: sheet,
                    showColorCodes: _showColorCodes,
                    highlightedColorCode: _highlightedColorCode,
                  ),
                ),
              ),
            ),
          ),
        ),
        SwitchListTile.adaptive(
          key: const Key('pattern-show-color-codes'),
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: const Text(
            '显示色号',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          value: _showColorCodes,
          onChanged: (value) => setState(() => _showColorCodes = value),
        ),
        if (_highlightedColorCode != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 5),
            child: Text(
              '正在突出显示 ${_highlightedColorCode!} · 再点色号可取消',
              style: TextStyle(color: subtle, fontSize: 12),
            ),
          ),
        SizedBox(
          height: 58,
          child: ListView.separated(
            key: const Key('pattern-color-strip'),
            scrollDirection: Axis.horizontal,
            itemCount: sheet.palette.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (context, index) {
              final color = sheet.palette[index];
              final selected = _highlightedColorCode == color.code;
              return Semantics(
                button: true,
                selected: selected,
                label: '色号 ${color.code}${selected ? '，已选中' : ''}',
                child: InkWell(
                  key: Key('pattern-color-${color.code}'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(
                    () => _highlightedColorCode = selected ? null : color.code,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? activeColor.withValues(alpha: .13)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? activeColor : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PerlerBeadSwatch(color: color.color, size: 27),
                        const SizedBox(width: 5),
                        Text(
                          color.code,
                          style: TextStyle(
                            color: subtle,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class PatternViewer extends StatelessWidget {
  const PatternViewer({
    required this.sheet,
    this.transformationController,
    this.showColorCodes = false,
    this.highlightedColorCode,
    super.key,
  });
  final PatternSheet sheet;
  final TransformationController? transformationController;
  final bool showColorCodes;
  final String? highlightedColorCode;

  @override
  Widget build(BuildContext context) {
    return _PatternPreviewImage(
      sheet: sheet,
      transformationController: transformationController,
      showColorCodes: showColorCodes,
      highlightedColorCode: highlightedColorCode,
    );
  }
}

class _PatternPreviewImage extends StatefulWidget {
  const _PatternPreviewImage({
    required this.sheet,
    this.transformationController,
    required this.showColorCodes,
    this.highlightedColorCode,
  });

  final PatternSheet sheet;
  final TransformationController? transformationController;
  final bool showColorCodes;
  final String? highlightedColorCode;

  @override
  State<_PatternPreviewImage> createState() => _PatternPreviewImageState();
}

class _PatternPreviewImageState extends State<_PatternPreviewImage> {
  late Future<Uint8List> _previewFuture;
  final TransformationController _ownedTransform = TransformationController();
  TransformationController get _transform =>
      widget.transformationController ?? _ownedTransform;

  @override
  void initState() {
    super.initState();
    _previewFuture = _render();
  }

  @override
  void didUpdateWidget(covariant _PatternPreviewImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sheet != oldWidget.sheet ||
        widget.showColorCodes != oldWidget.showColorCodes ||
        widget.highlightedColorCode != oldWidget.highlightedColorCode) {
      _transform.value = Matrix4.identity();
      _previewFuture = _render();
    }
  }

  Future<Uint8List> _render() => renderPatternPreview(
    widget.sheet,
    showColorCodes: widget.showColorCodes,
    highlightedColorCode: widget.highlightedColorCode,
  );

  @override
  void dispose() {
    _ownedTransform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = math.min(
          constraints.maxWidth / widget.sheet.width,
          constraints.maxHeight / widget.sheet.height,
        );
        final previewWidth = widget.sheet.width * fit;
        final previewHeight = widget.sheet.height * fit;
        return FutureBuilder<Uint8List>(
          future: _previewFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: const Center(child: Icon(Icons.broken_image_outlined)),
              );
            }
            final bytes = snapshot.data;
            if (bytes == null) {
              return ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Center(
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              );
            }
            return GestureDetector(
              onDoubleTap: () => _transform.value = Matrix4.identity(),
              child: InteractiveViewer(
                transformationController: _transform,
                constrained: false,
                alignment: Alignment.center,
                minScale: 1,
                maxScale: 5,
                boundaryMargin: EdgeInsets.zero,
                clipBehavior: Clip.hardEdge,
                child: TransparencyCheckerboard(
                  child: SizedBox(
                    key: const Key('pattern-preview-canvas'),
                    width: previewWidth,
                    height: previewHeight,
                    child: Image.memory(
                      bytes,
                      key: const Key('pattern-preview-image'),
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _InventoryList extends StatelessWidget {
  const _InventoryList({required this.sheet});
  final PatternSheet sheet;

  @override
  Widget build(BuildContext context) {
    final colorsByCode = {for (final color in sheet.palette) color.code: color};
    final entries = sheet.inventory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final subtle = PinDouTheme.subtleInk(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
          child: Text(
            '共 ${sheet.inventory.length} 种颜色 · ${sheet.beadCount} 颗拼豆',
            style: TextStyle(color: subtle, fontWeight: FontWeight.w700),
          ),
        ),
        for (final entry in entries) ...[
          _tile(context, colorsByCode[entry.key]!, entry.value),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _tile(BuildContext context, BeadColor color, int count) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    final accent = dark ? theme.colorScheme.primary : PinDouTheme.forest;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PerlerBeadSwatch(color: color.color, size: 28),
            const SizedBox(width: 8),
            Container(
              width: 36,
              height: 26,
              decoration: BoxDecoration(
                color: color.color,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x20000000)),
              ),
              child: Center(
                child: Text(
                  color.code,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: color.color.computeLuminance() > .42
                        ? PinDouTheme.ink
                        : Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        title: Text(
          'MARD ${color.code}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          '${color.series} 系 · ${color.hex}',
          style: TextStyle(color: subtle),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count 颗',
            style: TextStyle(fontWeight: FontWeight.w800, color: accent),
          ),
        ),
      ),
    );
  }
}
