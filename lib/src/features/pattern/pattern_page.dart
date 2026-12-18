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
import '../../domain/pattern_generator.dart';
import '../../domain/pattern_preview.dart';
import '../../domain/pattern_sheet.dart';
import '../../services/app_settings.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';

class PatternPage extends StatefulWidget {
  const PatternPage({
    required this.imageBytes,
    required this.palette,
    required this.initialSize,
    this.initialMaxColors,
    this.automaticColorLimit = true,
    this.mergeStrength = ColorMergeStrength.balanced,
    this.repository,
    super.key,
  });

  final Uint8List imageBytes;
  final BeadPalette palette;
  final int initialSize;
  final int? initialMaxColors;
  final bool automaticColorLimit;
  final ColorMergeStrength mergeStrength;
  final PatternRepository? repository;

  @override
  State<PatternPage> createState() => _PatternPageState();
}

class _PatternPageState extends State<PatternPage>
    with SingleTickerProviderStateMixin {
  late int _size = widget.initialSize;
  late int _maxColors =
      widget.initialMaxColors ??
      AppSettings.defaultColorLimitFor(widget.initialSize);
  late bool _automaticColorLimit = widget.automaticColorLimit;
  bool _generating = false;
  String? _error;
  PatternSheet? _sheet;
  String? _savedMessage;
  late final TabController _tabs = TabController(length: 2, vsync: this);

  Future<void> _generate() async {
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final result = await compute<Map<String, Object?>, Map<String, Object?>>(
        _generateInBackground,
        <String, Object?>{
          'bytes': widget.imageBytes,
          'size': _size,
          'maxColors': _maxColors,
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
        size: _size,
        cells: cells,
        palette: colors,
      );
      setState(() {
        _sheet = generatedSheet;
        _savedMessage = null;
      });
      final repository = widget.repository;
      if (repository != null) {
        try {
          final saved = await repository.saveGeneratedSheet(generatedSheet);
          if (mounted) {
            setState(() => _savedMessage = _statusLabel(saved.syncStatus));
          }
        } catch (error) {
          if (mounted) setState(() => _savedMessage = '本机保存失败：$error');
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _sharePattern() async {
    final sheet = _sheet;
    if (sheet == null) return;
    try {
      final cellPixels = sheet.size >= 104
          ? 24
          : sheet.size >= 52
          ? 34
          : 44;
      final bytes = PatternExporter.render(sheet, cellPixels: cellPixels);
      final file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}PinDou-${sheet.size}x${sheet.size}-${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          title: 'PinDou ${sheet.size}×${sheet.size} 图纸',
          text: '由 PinDou 本地生成 · ${sheet.beadCount} 颗豆',
          files: [XFile(file.path, mimeType: 'image/png')],
          fileNameOverrides: ['PinDou-${sheet.size}x${sheet.size}.png'],
        ),
      );
    } catch (error) {
      if (mounted) {
        showAppNotice(context, '导出失败：$error', kind: NoticeKind.error);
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
                  _ConfigurationCard(
                    size: _size,
                    maxColors: _maxColors,
                    generating: _generating,
                    onSizeChanged: (value) => setState(() {
                      _size = value;
                      if (_automaticColorLimit) {
                        _maxColors = AppSettings.defaultColorLimitFor(value);
                      }
                    }),
                    onMaxColorsChanged: (value) => setState(() {
                      _maxColors = value;
                      _automaticColorLimit = false;
                    }),
                    onGenerate: _generate,
                  ),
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
                        '正在提取主色并匹配 Lab 色差…',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  ],
                  if (sheet != null && !_generating) ...[
                    const SizedBox(height: 18),
                    _SummaryCard(sheet: sheet),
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
                    PatternResultTabs(controller: _tabs, sheet: sheet),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _sharePattern,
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
  final sheet = PatternGenerator.generate(
    imageBytes: message['bytes']! as Uint8List,
    size: message['size']! as int,
    maxColors: message['maxColors']! as int,
    colors: colors,
    mergeStrength: ColorMergeStrength.values.firstWhere(
      (strength) => strength.name == message['mergeStrength'],
      orElse: () => ColorMergeStrength.balanced,
    ),
  );
  return <String, Object?>{
    'cells': sheet.cells.map((color) => color?.code).toList(growable: false),
    'palette': sheet.palette.map((color) => color.code).toList(growable: false),
  };
}

class _ConfigurationCard extends StatelessWidget {
  const _ConfigurationCard({
    required this.size,
    required this.maxColors,
    required this.generating,
    required this.onSizeChanged,
    required this.onMaxColorsChanged,
    required this.onGenerate,
  });

  final int size;
  final int maxColors;
  final bool generating;
  final ValueChanged<int> onSizeChanged;
  final ValueChanged<int> onMaxColorsChanged;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '图纸设置',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: PinDouTheme.ink,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                for (final option in AppSettings.gridSizes)
                  ChoiceChip(
                    label: Text('$option × $option'),
                    selected: size == option,
                    onSelected: (_) => onSizeChanged(option),
                    selectedColor: const Color(0xFFE5EFE1),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.palette_outlined,
                  size: 19,
                  color: PinDouTheme.forest,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '颜色上限',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '$maxColors 色',
                  style: const TextStyle(
                    color: PinDouTheme.forest,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            Slider(
              value: maxColors.toDouble(),
              min: AppSettings.minColors.toDouble(),
              max: AppSettings.maxColors.toDouble(),
              divisions: AppSettings.maxColors - AppSettings.minColors,
              onChanged: (value) => onMaxColorsChanged(value.round()),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: generating ? null : onGenerate,
                icon: Icon(
                  generating
                      ? Icons.hourglass_top_rounded
                      : Icons.auto_awesome_rounded,
                ),
                label: Text(generating ? '正在生成…' : '生成拼豆图纸'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.sheet});
  final PatternSheet sheet;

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
            child: Text(
              '${sheet.size} × ${sheet.size} 图纸已就绪',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: PinDouTheme.ink,
              ),
            ),
          ),
          Text(
            '${sheet.inventory.length} 色 · ${sheet.beadCount} 颗',
            style: const TextStyle(
              fontSize: 12,
              color: PinDouTheme.forest,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class PatternResultTabs extends StatelessWidget {
  const PatternResultTabs({
    required this.controller,
    required this.sheet,
    super.key,
  });

  final TabController controller;
  final PatternSheet sheet;

  @override
  Widget build(BuildContext context) {
    return Column(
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
          builder: (context, _) => SizedBox(
            height: 510,
            child: IndexedStack(
              index: controller.index,
              children: [
                PatternViewer(sheet: sheet),
                _InventoryList(sheet: sheet),
              ],
            ),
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
        final side = math
            .min(constraints.maxWidth, constraints.maxHeight)
            .clamp(1.0, 720.0)
            .toDouble();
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
                alignment: Alignment.center,
                minScale: 1,
                maxScale: 5,
                boundaryMargin: EdgeInsets.zero,
                clipBehavior: Clip.hardEdge,
                child: SizedBox.square(
                  dimension: side,
                  child: Image.memory(
                    bytes,
                    key: const Key('pattern-preview-image'),
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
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
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 6),
      itemCount: entries.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 7),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
            child: Text(
              '共 ${sheet.inventory.length} 种颜色 · ${sheet.beadCount} 颗拼豆',
              style: const TextStyle(
                color: Colors.black54,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
        final entry = entries[index - 1];
        final color = colorsByCode[entry.key]!;
        return Card(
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
              '${entry.value} 颗',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: PinDouTheme.forest,
              ),
            ),
          ),
        );
      },
    );
  }
}
