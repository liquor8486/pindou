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
  bool _generating = false;
  bool _backgroundChoiceAvailable = false;
  bool _preserveBackground = false;
  int _referenceLongEdge = 42;
  SubjectComplexity _complexity = SubjectComplexity.simple;
  String? _error;
  PatternSheet? _sheet;
  String? _savedMessage;
  String? _savedRecordId;
  late final TabController _tabs = TabController(length: 2, vsync: this);

  int get _minimumLongEdge => switch (_complexity) {
    SubjectComplexity.simple => 36,
    SubjectComplexity.medium => 48,
    SubjectComplexity.complex => 60,
  };

  int get _maximumLongEdge => switch (_complexity) {
    SubjectComplexity.simple => 48,
    SubjectComplexity.medium => 60,
    SubjectComplexity.complex => 84,
  };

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
      _detailAdjustment = (_detailAdjustment + delta).clamp(-12, 16).toInt();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('图纸生成'),
        actions: [
          IconButton(
            tooltip: '调整范围',
            onPressed: _adjustRange,
            icon: const Icon(Icons.crop_free_rounded),
          ),
          if (sheet != null)
            IconButton(
              tooltip: '分享图纸图片',
              onPressed: _sharePattern,
              icon: const Icon(Icons.ios_share_rounded),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
                children: [
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      '生成失败：$_error',
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                  if (_generating) ...[
                    const SizedBox(height: 22),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 8),
                    const Center(
                      child: Text(
                        '正在识别主体并生成比例图纸…',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  ],
                  if (sheet != null && !_generating) ...[
                    const SizedBox(height: 18),
                    _SummaryCard(
                      sheet: sheet,
                      complexity: _complexity,
                      referenceLongEdge: _referenceLongEdge,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _generating || sheet.size <= _minimumLongEdge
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
                                    sheet.size >= _maximumLongEdge ||
                                    _detailAdjustment >= 16
                                ? null
                                : () => _adjustDetail(6),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('更精细'),
                          ),
                        ),
                      ],
                    ),
                    if (_backgroundChoiceAvailable) ...[
                      const SizedBox(height: 4),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('保留背景'),
                        value: _preserveBackground,
                        onChanged: _generating ? null : _setPreserveBackground,
                      ),
                    ],
                    if (_savedMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '图纸已保存：$_savedMessage',
                        style: const TextStyle(
                          color: PinDouTheme.forest,
                          fontWeight: FontWeight.w700,
                        ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFE8EFE4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: PinDouTheme.forest),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${sheet.width}×${sheet.height} · ${sheet.inventory.length} 色 · ${sheet.beadCount} 颗',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: PinDouTheme.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${switch (complexity) {
                    SubjectComplexity.simple => '简单',
                    SubjectComplexity.medium => '中等',
                    SubjectComplexity.complex => '复杂',
                  }}图 · 自动参考长边 $referenceLongEdge 格',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PatternResultTabs extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: TabBar(
            controller: controller,
            labelColor: PinDouTheme.forest,
            unselectedLabelColor: Colors.black54,
            indicatorColor: PinDouTheme.forest,
            tabs: const [
              Tab(text: '图纸'),
              Tab(text: '用量清单'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: controller,
          builder: (context, _) => controller.index == 0
              ? SizedBox(
                  height: 510,
                  child: Center(child: PatternViewer(sheet: sheet)),
                )
              : _InventoryList(sheet: sheet),
        ),
        if (onShare != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onShare,
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('导出并分享图纸图片'),
            style: OutlinedButton.styleFrom(
              foregroundColor: PinDouTheme.forest,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class PatternViewer extends StatelessWidget {
  const PatternViewer({
    required this.sheet,
    this.transformationController,
    super.key,
  });
  final PatternSheet sheet;
  final TransformationController? transformationController;

  @override
  Widget build(BuildContext context) {
    return _PatternPreviewImage(
      sheet: sheet,
      transformationController: transformationController,
    );
  }
}

class _PatternPreviewImage extends StatefulWidget {
  const _PatternPreviewImage({
    required this.sheet,
    this.transformationController,
  });

  final PatternSheet sheet;
  final TransformationController? transformationController;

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
    _previewFuture = renderPatternPreview(widget.sheet);
  }

  @override
  void didUpdateWidget(covariant _PatternPreviewImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sheet != oldWidget.sheet) {
      _transform.value = Matrix4.identity();
      _previewFuture = renderPatternPreview(widget.sheet);
    }
  }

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
          child: Text(
            '共 ${sheet.inventory.length} 种颜色 · ${sheet.beadCount} 颗拼豆',
            style: const TextStyle(
              color: Colors.black54,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (final entry in entries) ...[
          _tile(colorsByCode[entry.key]!, entry.value),
          const SizedBox(height: 7),
        ],
      ],
    );
  }

  Widget _tile(BeadColor color, int count) => Card(
    margin: EdgeInsets.zero,
    child: ListTile(
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.color,
          borderRadius: BorderRadius.circular(13),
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
      title: Text(
        'MARD ${color.code}',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text('${color.series} 系 · ${color.hex}'),
      trailing: Text(
        '$count 颗',
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: PinDouTheme.forest,
        ),
      ),
    ),
  );
}
