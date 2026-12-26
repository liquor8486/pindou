import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/pattern_repository.dart';
import '../../domain/bead_color.dart';
import '../../domain/free_canvas_config.dart';
import '../../domain/pattern_sheet.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';

class FreeCanvas extends StatefulWidget {
  const FreeCanvas({
    super.key,
    required this.palette,
    required this.repository,
    required this.onSaved,
  });

  final BeadPalette palette;
  final PatternRepository repository;
  final VoidCallback onSaved;

  @override
  State<FreeCanvas> createState() => _CanvasState();
}

class _CanvasState extends State<FreeCanvas> {
  FreeCanvasConfig config = const FreeCanvasConfig();
  late List<BeadColor?> cells = List<BeadColor?>.filled(
    config.width * config.height,
    null,
  );
  final history = <List<BeadColor?>>[];
  late BeadColor? ink = availableColors.first;
  bool saving = false;
  (int, int)? last;

  List<BeadColor> get availableColors => widget.palette.colors
      .where((c) => config.enabledSeries.contains(c.series))
      .toList();

  List<BeadColor> get quickColors {
    final all = availableColors;
    if (all.length <= 8) return all;
    return {
      for (var i = 0; i < 8; i++) all[i * (all.length - 1) ~/ 7],
      ?ink,
    }.toList();
  }

  Future<void> moreColors() async {
    final selected = await showModalBottomSheet<BeadColor>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * .78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '选择豆色',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                  Text('${availableColors.length} 色'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 5,
                  crossAxisSpacing: 5,
                  childAspectRatio: 1.12,
                ),
                itemCount: availableColors.length,
                itemBuilder: (_, i) {
                  final c = availableColors[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.pop(ctx, c),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        PerlerBeadSwatch(
                          color: c.color,
                          size: 29,
                          selected: ink == c,
                        ),
                        const SizedBox(height: 3),
                        Text(c.code, style: Theme.of(ctx).textTheme.labelSmall),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) setState(() => ink = selected);
  }

  Future<void> configure() async {
    if (saving) return;
    final next = await showCanvasSetup(
      context,
      widget.palette,
      initial: config,
    );
    if (next == null || !mounted || next.sameAs(config)) return;
    if (cells.any((c) => c != null)) {
      final clear = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('更换画布设置？'),
          content: const Text('更换形状、大小或色系会清除当前未保存的画布。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('继续绘制'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('新建画布'),
            ),
          ],
        ),
      );
      if (clear != true || !mounted) return;
    }
    setState(() {
      config = next;
      cells = List<BeadColor?>.filled(next.width * next.height, null);
      history.clear();
      last = null;
      ink = availableColors.first;
    });
  }

  void mark(Offset p, double step) {
    if (saving) return;
    final x = (p.dx / step).floor(), y = (p.dy / step).floor();
    if (x < 0 || x >= config.width || y < 0 || y >= config.height) {
      last = null;
      return;
    }
    if (last == null) {
      if (history.length >= 30) history.removeAt(0);
      history.add(List.of(cells));
    }
    final from = last ?? (x, y),
        dx = x - from.$1,
        dy = y - from.$2,
        n = math.max(1, math.max(dx.abs(), dy.abs()));
    setState(() {
      for (int j = 0; j <= n; j++) {
        final col = (from.$1 + dx * j / n).round();
        final row = (from.$2 + dy * j / n).round();
        if (config.contains(col, row)) cells[row * config.width + col] = ink;
      }
      last = (x, y);
    });
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await widget.repository.saveGeneratedSheet(
        PatternSheet(
          width: config.width,
          height: config.height,
          cells: List.of(cells),
          palette: cells.whereType<BeadColor>().toSet().toList(),
        ),
        name: '自由画布',
      );
      if (mounted) {
        setState(() {
          cells = List<BeadColor?>.filled(config.width * config.height, null);
          history.clear();
          last = null;
        });
        widget.onSaved();
      }
    } catch (_) {
      if (mounted) {
        showAppNotice(context, '未能保存，画布已保留。', kind: NoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final placedCount = cells.whereType<BeadColor>().length;
    final canSave = !saving && placedCount > 0;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xDD24201E), Color(0xC81B1816)]
              : const [Color(0xF2FFFFFF), Color(0xE0F5F0E8)],
        ),
        border: Border.all(
          width: 1.2,
          color: dark
              ? Colors.white.withValues(alpha: .15)
              : Colors.white.withValues(alpha: .95),
        ),
        boxShadow: [
          BoxShadow(
            color: dark ? const Color(0x3D050404) : const Color(0x122E241C),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          if (!dark)
            const BoxShadow(
              color: Color(0x0EC97B5E),
              blurRadius: 28,
              offset: Offset(0, 12),
            ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(
          children: [
            Row(
              children: [
                const PerlerBeadSwatch(
                  color: PinDouTheme.coral,
                  size: 18,
                  elevated: true,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '自由画布${placedCount > 0 ? ' · $placedCount 颗' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '撤销',
                  visualDensity: VisualDensity.compact,
                  onPressed: history.isEmpty || saving
                      ? null
                      : () => setState(() => cells = history.removeLast()),
                  icon: const Icon(Icons.undo_rounded, size: 19),
                ),
                IconButton(
                  tooltip: '画布设置',
                  visualDensity: VisualDensity.compact,
                  onPressed: configure,
                  icon: const Icon(Icons.tune_rounded, size: 19),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: canSave
                        ? (dark
                              ? const Color(0xFF342E29)
                              : const Color(0xFFEBE2D6))
                        : Colors.transparent,
                    foregroundColor: canSave
                        ? (dark ? const Color(0xFFF3ECE4) : PinDouTheme.ink)
                        : scheme.onSurface.withValues(alpha: .34),
                    side: canSave
                        ? BorderSide(
                            color: dark
                                ? Colors.white.withValues(alpha: .18)
                                : Colors.white.withValues(alpha: .92),
                          )
                        : BorderSide.none,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: canSave ? save : null,
                  icon: Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: canSave
                        ? PinDouTheme.coral
                        : scheme.onSurface.withValues(alpha: .34),
                  ),
                  label: const Text(
                    '保存到空间',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${config.width} × ${config.height} · ${config.shape.label} · ${config.validBeads} 颗可用',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton(onPressed: configure, child: const Text('设置')),
                ],
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: dark
                      ? Colors.white.withValues(alpha: .12)
                      : Colors.white.withValues(alpha: .92),
                ),
                boxShadow: [
                  BoxShadow(
                    color: dark
                        ? const Color(0x33000000)
                        : const Color(0x0F20352A),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: LayoutBuilder(
                  builder: (_, box) => GestureDetector(
                    key: const ValueKey('free-board'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      last = null;
                      mark(d.localPosition, box.maxWidth / config.width);
                      last = null;
                    },
                    onPanDown: (_) => last = null,
                    onPanStart: (d) =>
                        mark(d.localPosition, box.maxWidth / config.width),
                    onPanUpdate: (d) =>
                        mark(d.localPosition, box.maxWidth / config.width),
                    onPanEnd: (_) => last = null,
                    child: AspectRatio(
                      aspectRatio: config.width / config.height,
                      child: CustomPaint(
                        painter: _Board(
                          config,
                          List.of(cells),
                          scheme,
                          dark: dark,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: dark
                    ? Colors.white.withValues(alpha: .05)
                    : const Color(0x99EDEAE2),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: dark
                      ? Colors.white.withValues(alpha: .09)
                      : Colors.white.withValues(alpha: .80),
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 1,
                runSpacing: 0,
                children: [
                  for (final c in [...quickColors, null])
                    Semantics(
                      selected: ink == c,
                      child: IconButton(
                        tooltip: c?.code ?? '擦除',
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => setState(() => ink = c),
                        constraints: const BoxConstraints.tightFor(
                          width: 34,
                          height: 34,
                        ),
                        padding: EdgeInsets.zero,
                        icon: c == null
                            ? Container(
                                width: 25,
                                height: 25,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: ink == null
                                      ? PinDouTheme.coral.withValues(alpha: .16)
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: ink == null
                                        ? PinDouTheme.coral
                                        : scheme.outlineVariant,
                                  ),
                                ),
                                child: Icon(
                                  Icons.auto_fix_normal_rounded,
                                  size: 14.5,
                                  color: ink == null
                                      ? PinDouTheme.coral
                                      : scheme.outline,
                                ),
                              )
                            : PerlerBeadSwatch(
                                color: c.color,
                                size: 24,
                                selected: ink == c,
                              ),
                      ),
                    ),
                  IconButton(
                    tooltip: '更多豆色',
                    visualDensity: VisualDensity.compact,
                    onPressed: moreColors,
                    icon: const Icon(Icons.more_horiz_rounded),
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

extension on CanvasShape {
  String get label => switch (this) {
    CanvasShape.square => '方形',
    CanvasShape.hexagon => '正六边形',
    CanvasShape.circle => '圆形',
  };
  IconData get icon => switch (this) {
    CanvasShape.square => Icons.crop_square,
    CanvasShape.hexagon => Icons.hexagon_outlined,
    CanvasShape.circle => Icons.circle_outlined,
  };
}

Future<FreeCanvasConfig?> showCanvasSetup(
  BuildContext context,
  BeadPalette palette, {
  FreeCanvasConfig initial = const FreeCanvasConfig(),
}) => showModalBottomSheet<FreeCanvasConfig>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _CanvasSetup(palette: palette, initial: initial),
);

class _CanvasSetup extends StatefulWidget {
  const _CanvasSetup({required this.palette, required this.initial});
  final BeadPalette palette;
  final FreeCanvasConfig initial;
  @override
  State<_CanvasSetup> createState() => _CanvasSetupState();
}

class _CanvasSetupState extends State<_CanvasSetup> {
  late FreeCanvasConfig value = widget.initial;
  Future<void> dimensions() async {
    final result = await showDialog<(int, int)>(
      context: context,
      builder: (_) =>
          _CanvasDimensionsDialog(width: value.width, height: value.height),
    );
    if (result != null && mounted) {
      setState(
        () => value = value.copyWith(width: result.$1, height: result.$2),
      );
    }
  }

  Future<void> chooseSeries() async {
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) =>
          _SeriesPicker(palette: widget.palette, selected: value.enabledSeries),
    );
    if (result != null && result.isNotEmpty && mounted) {
      setState(() => value = value.copyWith(enabledSeries: result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final count = widget.palette.colors
        .where((c) => value.enabledSeries.contains(c.series))
        .length;
    return FractionallySizedBox(
      heightFactor: .94,
      child: Material(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '画布设置',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                children: [
                  SegmentedButton<CanvasShape>(
                    showSelectedIcon: false,
                    segments: [
                      for (final shape in CanvasShape.values)
                        ButtonSegment(
                          value: shape,
                          icon: Icon(shape.icon),
                          label: Text(shape.label),
                        ),
                    ],
                    selected: {value.shape},
                    onSelectionChanged: (s) =>
                        setState(() => value = value.copyWith(shape: s.first)),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 112,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: .6),
                      ),
                    ),
                    child: CustomPaint(painter: _ShapePreview(value)),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Row(
                        children: [
                          const Icon(Icons.grid_on),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${value.shape.label}拼豆板',
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(
                                  '宽 ${value.width} 颗 · 高 ${value.height} 颗',
                                  style: theme.textTheme.bodyMedium,
                                ),
                                Text(
                                  '有效豆位  ${value.validBeads} 颗',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text('常用尺寸', style: theme.textTheme.titleMedium),
                      ),
                      TextButton.icon(
                        onPressed: dimensions,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('自定义'),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      for (final n in FreeCanvasConfig.presets)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                backgroundColor:
                                    value.width == n && value.height == n
                                    ? scheme.primary
                                    : null,
                                foregroundColor:
                                    value.width == n && value.height == n
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              onPressed: () => setState(
                                () =>
                                    value = value.copyWith(width: n, height: n),
                              ),
                              child: FittedBox(child: Text('$n × $n')),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.local_offer_outlined),
                      title: const Text('豆子品牌与色系'),
                      subtitle: Text('MARD · $count 色可用'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: chooseSeries,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 2, 4, 0),
                    child: Text(
                      '目前提供 MARD 色卡；未选中的色系不会出现在画笔中。',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, value),
                  icon: const Icon(Icons.add),
                  label: const Text('创建画布'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CanvasDimensionsDialog extends StatefulWidget {
  const _CanvasDimensionsDialog({required this.width, required this.height});
  final int width, height;
  @override
  State<_CanvasDimensionsDialog> createState() =>
      _CanvasDimensionsDialogState();
}

class _CanvasDimensionsDialogState extends State<_CanvasDimensionsDialog> {
  late final width = TextEditingController(text: '${widget.width}');
  late final height = TextEditingController(text: '${widget.height}');
  @override
  void dispose() {
    width.dispose();
    height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('自定义画布尺寸'),
    content: Row(
      children: [
        Expanded(
          child: TextField(
            controller: width,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '宽', suffixText: '颗'),
          ),
        ),
        const Padding(padding: EdgeInsets.all(8), child: Text('×')),
        Expanded(
          child: TextField(
            controller: height,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '高', suffixText: '颗'),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () {
          final w = int.tryParse(width.text), h = int.tryParse(height.text);
          if (w == null || h == null || w < 1 || h < 1 || w > 104 || h > 104) {
            showAppNotice(context, '宽和高需为 1–104 颗。', kind: NoticeKind.error);
            return;
          }
          Navigator.pop(context, (w, h));
        },
        child: const Text('应用'),
      ),
    ],
  );
}

class _SeriesPicker extends StatefulWidget {
  const _SeriesPicker({required this.palette, required this.selected});
  final BeadPalette palette;
  final Set<String> selected;
  @override
  State<_SeriesPicker> createState() => _SeriesPickerState();
}

class _SeriesPickerState extends State<_SeriesPicker> {
  late final selected = Set<String>.of(widget.selected);
  @override
  Widget build(BuildContext context) {
    final groups = <String, List<BeadColor>>{};
    for (final c in widget.palette.colors) {
      groups.putIfAbsent(c.series, () => []).add(c);
    }
    return FractionallySizedBox(
      heightFactor: .85,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'MARD 色系',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => selected.addAll(groups.keys)),
                    child: const Text('全选'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final entry in groups.entries)
                    CheckboxListTile(
                      value: selected.contains(entry.key),
                      title: Text('${entry.key} 色系'),
                      subtitle: Text('${entry.value.length} 色'),
                      secondary: Wrap(
                        children: [
                          for (final c in entry.value.take(5))
                            Container(
                              width: 16,
                              height: 16,
                              margin: const EdgeInsets.only(right: 2),
                              decoration: BoxDecoration(
                                color: c.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      onChanged: (v) => setState(
                        () => v == true
                            ? selected.add(entry.key)
                            : selected.remove(entry.key),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, selected),
                  child: Text(
                    '应用 · ${groups.entries.where((e) => selected.contains(e.key)).fold<int>(0, (n, e) => n + e.value.length)} 色',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShapePreview extends CustomPainter {
  const _ShapePreview(this.config);
  final FreeCanvasConfig config;
  @override
  void paint(Canvas canvas, Size size) {
    final step =
        math.min(size.width / config.width, size.height / config.height) * .8;
    final board = Size(config.width * step, config.height * step),
        origin = Offset(
          (size.width - board.width) / 2,
          (size.height - board.height) / 2,
        );
    final dot = Paint()..color = const Color(0xff89998d);
    for (int y = 0; y < config.height; y++) {
      for (int x = 0; x < config.width; x++) {
        if (config.contains(x, y)) {
          canvas.drawCircle(
            Offset(origin.dx + (x + .5) * step, origin.dy + (y + .5) * step),
            math.max(1, step * .11),
            dot,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_ShapePreview old) => old.config != config;
}

class _Board extends CustomPainter {
  _Board(this.config, this.cells, this.scheme, {required this.dark});

  final FreeCanvasConfig config;
  final List<BeadColor?> cells;
  final ColorScheme scheme;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final boardPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? const [Color(0xFF1E1B19), Color(0xFF171513)]
            : const [Color(0xFFF3F0EA), Color(0xFFEAE5DC)],
      ).createShader(rect);
    canvas.drawRect(rect, boardPaint);

    final cellW = size.width / config.width;
    final cellH = size.height / config.height;
    final d = math.min(cellW, cellH);
    final socketPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = dark
          ? Colors.white.withValues(alpha: .07)
          : const Color(0x225C5046);
    final pegShadowPaint = Paint()
      ..color = dark ? const Color(0x44000000) : const Color(0x1E4F4339);
    final pegPaint = Paint()
      ..color = dark ? const Color(0xFF332E2A) : const Color(0xFFFCFBF8);

    final beadPaint = Paint();
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    final holePaint = Paint();

    for (int i = 0; i < cells.length; i++) {
      final col = i % config.width;
      final row = i ~/ config.width;
      if (!config.contains(col, row)) continue;
      final cx = (col + 0.5) * cellW;
      final cy = (row + 0.5) * cellH;
      final center = Offset(cx, cy);
      final c = cells[i];

      if (c == null) {
        canvas.drawCircle(center, d * 0.34, socketPaint);
        canvas.drawCircle(
          center + const Offset(0, 0.6),
          d * 0.115,
          pegShadowPaint,
        );
        canvas.drawCircle(center, d * 0.105, pegPaint);
      } else {
        final radius = d * 0.43;
        // Soft bead contact shadow
        beadPaint
          ..shader = null
          ..color = c.color.withValues(alpha: dark ? .30 : .26);
        canvas.drawCircle(center + Offset(0, d * 0.06), radius, beadPaint);

        // Plump cylindrical satin perler bead body
        final hi = Color.lerp(c.color, Colors.white, 0.25)!;
        final lo = Color.lerp(c.color, Colors.black, 0.15)!;
        beadPaint.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [hi, c.color, lo],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
        canvas.drawCircle(center, radius, beadPaint);

        // Specular micro-chamfer highlight
        rimPaint.color = Colors.white.withValues(alpha: dark ? .22 : .45);
        canvas.drawCircle(center, radius - 0.4, rimPaint);

        // Authentic hollow perler bead center hole
        holePaint.color = dark
            ? Color.lerp(const Color(0xFF181614), c.color, 0.22)!
            : Color.lerp(const Color(0xFFE7E3DA), c.color, 0.18)!;
        canvas.drawCircle(center, radius * 0.38, holePaint);
      }
    }
  }

  @override
  bool shouldRepaint(_Board old) => true;
}
