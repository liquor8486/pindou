import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/pattern_repository.dart';
import '../../domain/bead_color.dart';
import '../../domain/free_canvas_config.dart';
import '../../domain/pattern_sheet.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';

class FreeCanvasEditorPage extends StatelessWidget {
  const FreeCanvasEditorPage({
    super.key,
    required this.initialConfig,
    required this.palette,
    required this.repository,
    required this.onSaved,
  });

  final FreeCanvasConfig initialConfig;
  final BeadPalette palette;
  final PatternRepository repository;
  final VoidCallback onSaved;

  @override
  Widget build(BuildContext context) => StudioBackdrop(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: FreeCanvas(
          initialConfig: initialConfig,
          palette: palette,
          repository: repository,
          onSaved: () {
            onSaved();
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    ),
  );
}

class FreeCanvas extends StatefulWidget {
  const FreeCanvas({
    super.key,
    required this.initialConfig,
    required this.palette,
    required this.repository,
    required this.onSaved,
  });

  final FreeCanvasConfig initialConfig;
  final BeadPalette palette;
  final PatternRepository repository;
  final VoidCallback onSaved;

  @override
  State<FreeCanvas> createState() => _CanvasState();
}

enum _CanvasAction { undo, fit, settings }

class _CanvasState extends State<FreeCanvas> {
  late FreeCanvasConfig config = widget.initialConfig;
  late List<BeadColor?> cells = List<BeadColor?>.filled(
    config.width * config.height,
    null,
  );
  final history = <List<BeadColor?>>[];
  late BeadColor? ink = availableColors.first;
  bool saving = false;
  (int, int)? last;
  final Map<int, Offset> _pointers = {};
  Matrix4 _boardTransform = Matrix4.identity();
  double _scale = 1;
  Offset _pan = Offset.zero;
  bool _multiTouchGesture = false;
  bool _dragged = false;
  Offset _strokeStart = Offset.zero;
  double _pinchStartScale = 1;
  double _pinchStartDistance = 1;
  Offset _pinchStartScene = Offset.zero;
  Size? _lastViewport;
  Size? _lastBoard;

  List<BeadColor> get availableColors => widget.palette.colors
      .where((c) => config.enabledSeries.contains(c.series))
      .toList();

  List<BeadColor> get quickColors {
    final all = availableColors;
    if (all.length <= 6) return all;
    return {
      for (var i = 0; i < 6; i++) all[i * (all.length - 1) ~/ 5],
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

  void mark(Offset p, Size boardSize) {
    if (saving) return;
    final cellWidth = boardSize.width / config.width;
    final cellHeight = boardSize.height / config.height;
    final x = (p.dx / cellWidth).floor(), y = (p.dy / cellHeight).floor();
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

  Offset _baseOffset(Size viewport, Size board) => Offset(
    (viewport.width - board.width) / 2,
    (viewport.height - board.height) / 2,
  );

  void _syncTransform(Size viewport, Size board) {
    final base = _baseOffset(viewport, board);
    _boardTransform = Matrix4.identity()
      ..translateByDouble(base.dx + _pan.dx, base.dy + _pan.dy, 0, 1)
      ..scaleByDouble(_scale, _scale, _scale, 1);
  }

  Offset _toBoard(Offset point) => Offset(
    (point.dx - _boardTransform.entry(0, 3)) / _scale,
    (point.dy - _boardTransform.entry(1, 3)) / _scale,
  );

  List<Offset> get _activePoints => _pointers.values.take(2).toList();

  void _pointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length == 1) {
      _strokeStart = event.localPosition;
      _dragged = false;
      last = null;
      return;
    }
    if (!_multiTouchGesture && _pointers.length >= 2) {
      final points = _activePoints;
      final focal = (points[0] + points[1]) / 2;
      _multiTouchGesture = true;
      _dragged = true;
      _pinchStartScale = _scale;
      _pinchStartDistance = (points[0] - points[1]).distance;
      _pinchStartScene = _toBoard(focal);
    }
  }

  void _pointerMove(PointerMoveEvent event, Size viewport, Size board) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    if (_multiTouchGesture && _pointers.length >= 2) {
      final points = _activePoints;
      final focal = (points[0] + points[1]) / 2;
      final distance = (points[0] - points[1]).distance;
      final ratio = _pinchStartDistance == 0
          ? 1.0
          : distance / _pinchStartDistance;
      final nextScale = (_pinchStartScale * ratio).clamp(1.0, 5.0).toDouble();
      final desired = focal - _pinchStartScene * nextScale;
      final minX = board.width * nextScale > viewport.width
          ? viewport.width - board.width * nextScale
          : (viewport.width - board.width * nextScale) / 2;
      final minY = board.height * nextScale > viewport.height
          ? viewport.height - board.height * nextScale
          : (viewport.height - board.height * nextScale) / 2;
      final maxX = board.width * nextScale > viewport.width ? 0.0 : minX;
      final maxY = board.height * nextScale > viewport.height ? 0.0 : minY;
      final base = _baseOffset(viewport, board);
      setState(() {
        _scale = nextScale;
        _pan = Offset(
          desired.dx.clamp(minX, maxX).toDouble() - base.dx,
          desired.dy.clamp(minY, maxY).toDouble() - base.dy,
        );
        _syncTransform(viewport, board);
      });
      return;
    }
    if (_pointers.length == 1 && !_multiTouchGesture) {
      if (!_dragged) {
        mark(_toBoard(_strokeStart), board);
        _dragged = true;
      }
      mark(_toBoard(event.localPosition), board);
    }
  }

  void _pointerUp(PointerEvent event, Size board) {
    if (!_pointers.containsKey(event.pointer)) return;
    if (_pointers.length == 1 && !_multiTouchGesture && !_dragged) {
      mark(_toBoard(event.localPosition), board);
    }
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty) {
      _multiTouchGesture = false;
      _dragged = false;
      last = null;
    }
  }

  void _pointerCancel(PointerCancelEvent event) {
    _pointers.remove(event.pointer);
    last = null;
    if (_pointers.isEmpty) {
      _multiTouchGesture = false;
      _dragged = false;
    }
  }

  void _resetView() {
    final viewport = _lastViewport, board = _lastBoard;
    if (viewport == null || board == null) return;
    setState(() {
      _scale = 1;
      _pan = Offset.zero;
      _syncTransform(viewport, board);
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

  Future<void> leaveEditor() async {
    if (saving) return;
    if (cells.any((c) => c != null)) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('退出自由画布？'),
          content: const Text('当前画布还没有保存，退出后会丢失本次绘制。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('继续绘制'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('退出'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final placedCount = cells.whereType<BeadColor>().length;
    final canSave = !saving && placedCount > 0;
    return PopScope<void>(
      canPop: placedCount == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leaveEditor();
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              children: [
                Row(
                  key: const ValueKey('canvas-toolbar'),
                  children: [
                    IconButton(
                      tooltip: '返回创作',
                      onPressed: leaveEditor,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const PerlerBeadSwatch(
                      color: PinDouTheme.coral,
                      size: 22,
                      elevated: true,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '自由画布',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (placedCount > 0)
                            Text(
                              '$placedCount 颗已落豆',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    PopupMenuButton<_CanvasAction>(
                      tooltip: '画布工具',
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.more_horiz_rounded),
                      onSelected: (action) {
                        switch (action) {
                          case _CanvasAction.undo:
                            if (history.isNotEmpty && !saving) {
                              setState(() => cells = history.removeLast());
                            }
                          case _CanvasAction.fit:
                            _resetView();
                          case _CanvasAction.settings:
                            configure();
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem<_CanvasAction>(
                          value: _CanvasAction.undo,
                          enabled: history.isNotEmpty && !saving,
                          child: const Row(
                            children: [
                              Icon(Icons.undo_rounded, size: 19),
                              SizedBox(width: 10),
                              Text('撤销上一步'),
                            ],
                          ),
                        ),
                        const PopupMenuItem<_CanvasAction>(
                          value: _CanvasAction.fit,
                          child: Row(
                            children: [
                              Icon(Icons.fit_screen_rounded, size: 19),
                              SizedBox(width: 10),
                              Text('适配画布'),
                            ],
                          ),
                        ),
                        const PopupMenuItem<_CanvasAction>(
                          value: _CanvasAction.settings,
                          child: Row(
                            children: [
                              Icon(Icons.tune_rounded, size: 19),
                              SizedBox(width: 10),
                              Text('画布设置'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${config.width} × ${config.height} · ${config.shape.label} · ${config.validBeads} 颗可用',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: .08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$placedCount 颗',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  fit: FlexFit.loose,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final aspect = config.width / config.height;
                      final maxHeight = constraints.hasBoundedHeight
                          ? constraints.maxHeight
                          : constraints.maxWidth / aspect;
                      final panelWidth = math.min(
                        constraints.maxWidth,
                        maxHeight * aspect,
                      );
                      final panelHeight = panelWidth / aspect;
                      final boardSize = Size(panelWidth, panelHeight);
                      final viewport = boardSize;
                      if (_lastViewport != null && _lastViewport != viewport) {
                        _scale = 1;
                        _pan = Offset.zero;
                      }
                      _lastViewport = viewport;
                      _lastBoard = boardSize;
                      _syncTransform(viewport, boardSize);
                      return Center(
                        child: SizedBox(
                          key: const ValueKey('free-board-viewport'),
                          width: panelWidth,
                          height: panelHeight,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: dark
                                      ? const [
                                          Color(0xFF1E1B19),
                                          Color(0xFF171513),
                                        ]
                                      : const [
                                          Color(0xFFF3F0EA),
                                          Color(0xFFEAE5DC),
                                        ],
                                ),
                                border: Border.all(
                                  color: dark
                                      ? Colors.white.withValues(alpha: .10)
                                      : const Color(0x665C5046),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: dark ? .18 : .08,
                                    ),
                                    blurRadius: 18,
                                    offset: const Offset(0, 7),
                                  ),
                                ],
                              ),
                              child: Listener(
                                key: const ValueKey('free-board'),
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: _pointerDown,
                                onPointerMove: (event) =>
                                    _pointerMove(event, viewport, boardSize),
                                onPointerUp: (event) =>
                                    _pointerUp(event, boardSize),
                                onPointerCancel: _pointerCancel,
                                child: Stack(
                                  clipBehavior: Clip.hardEdge,
                                  children: [
                                    Positioned(
                                      left: 0,
                                      top: 0,
                                      child: Transform(
                                        alignment: Alignment.topLeft,
                                        transform: _boardTransform,
                                        child: SizedBox.fromSize(
                                          size: boardSize,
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
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '单指落豆 · 双指缩放/平移 · 画布工具可还原视图',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 5),
                GlassSurface(
                  radius: 23,
                  tint: scheme.primary.withValues(alpha: .08),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final c in [...quickColors, null])
                            Semantics(
                              selected: ink == c,
                              child: IconButton(
                                tooltip: c?.code ?? '擦除',
                                onPressed: () => setState(() => ink = c),
                                constraints: const BoxConstraints.tightFor(
                                  width: 40,
                                  height: 42,
                                ),
                                padding: EdgeInsets.zero,
                                icon: c == null
                                    ? Container(
                                        width: 27,
                                        height: 27,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: ink == null
                                              ? PinDouTheme.coral.withValues(
                                                  alpha: .16,
                                                )
                                              : Colors.transparent,
                                          border: Border.all(
                                            color: ink == null
                                                ? PinDouTheme.coral
                                                : scheme.outlineVariant,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.auto_fix_normal_rounded,
                                          size: 15,
                                          color: ink == null
                                              ? PinDouTheme.coral
                                              : scheme.outline,
                                        ),
                                      )
                                    : PerlerBeadSwatch(
                                        color: c.color,
                                        size: 26,
                                        selected: ink == c,
                                      ),
                              ),
                            ),
                          IconButton(
                            tooltip: '更多豆色',
                            onPressed: moreColors,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: canSave ? save : null,
                    icon: saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(saving ? '正在保存…' : '保存到作品空间 · $placedCount 颗'),
                  ),
                ),
              ],
            ),
          ),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '画布设置',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '选择板型与尺寸，实时预览可用豆位',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: PinDouTheme.subtleInk(context),
                          ),
                        ),
                      ],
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
                  const _CanvasSectionLabel(
                    title: '选择板型',
                    subtitle: '不同形状会自动调整可落豆区域',
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      for (final shape in CanvasShape.values)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: _CanvasShapeOption(
                              key: ValueKey('canvas-shape-${shape.name}'),
                              shape: shape,
                              selected: value.shape == shape,
                              onTap: () => setState(
                                () => value = value.copyWith(shape: shape),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  GlassSurface(
                    radius: 26,
                    tint: PinDouTheme.coral.withValues(alpha: .12),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.visibility_outlined,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                '实时预览',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: .09),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${value.shape.label}拼豆板',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            height: 154,
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: .58),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(
                                  alpha: .48,
                                ),
                              ),
                            ),
                            child: CustomPaint(
                              painter: _ShapePreview(
                                value,
                                dotColor: scheme.primary.withValues(alpha: .86),
                                boardColor: scheme.primary.withValues(
                                  alpha: .11,
                                ),
                                outlineColor: scheme.primary.withValues(
                                  alpha: .48,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _CanvasMetric(
                                  icon: Icons.grid_4x4_rounded,
                                  label: '画布尺寸',
                                  value: '${value.width} × ${value.height} 颗',
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 34,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                ),
                                color: scheme.outlineVariant.withValues(
                                  alpha: .55,
                                ),
                              ),
                              Expanded(
                                child: _CanvasMetric(
                                  icon: Icons.radio_button_checked_rounded,
                                  label: '有效豆位',
                                  value: '${value.validBeads} 颗',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '常用尺寸',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: dimensions,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('自定义'),
                      ),
                    ],
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: FreeCanvasConfig.presets.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.2,
                        ),
                    itemBuilder: (_, index) {
                      final n = FreeCanvasConfig.presets[index];
                      return _CanvasSizeOption(
                        size: n,
                        selected: value.width == n && value.height == n,
                        onTap: () => setState(
                          () => value = value.copyWith(width: n, height: n),
                        ),
                      );
                    },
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

class _CanvasSectionLabel extends StatelessWidget {
  const _CanvasSectionLabel({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: PinDouTheme.subtleInk(context),
          ),
        ),
      ],
    );
  }
}

class _CanvasShapeOption extends StatelessWidget {
  const _CanvasShapeOption({
    required this.shape,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final CanvasShape shape;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(17);
    return Semantics(
      button: true,
      selected: selected,
      label: '${shape.label}画布',
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          height: 94,
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: .13)
                : scheme.surface.withValues(alpha: .16),
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: .45)
                  : scheme.outlineVariant.withValues(alpha: .30),
              width: selected ? 1.3 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                shape.icon,
                size: 28,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 4),
              Text(
                shape.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected ? scheme.primary : scheme.onSurface,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CanvasSizeOption extends StatelessWidget {
  const _CanvasSizeOption({
    required this.size,
    required this.selected,
    required this.onTap,
  });

  final int size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '$size × $size 画布',
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: .13)
                : scheme.surface.withValues(alpha: .76),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: .72)
                  : scheme.outlineVariant.withValues(alpha: .34),
              width: selected ? 1.6 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: .12),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.grid_4x4_rounded,
                size: 24,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 5),
              Text(
                '$size × $size',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: selected ? scheme.primary : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CanvasMetric extends StatelessWidget {
  const _CanvasMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 19, color: scheme.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: PinDouTheme.subtleInk(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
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
          if (w == null ||
              h == null ||
              w < 1 ||
              h < 1 ||
              w > FreeCanvasConfig.maxDimension ||
              h > FreeCanvasConfig.maxDimension) {
            showAppNotice(
              context,
              '宽和高需为 1–${FreeCanvasConfig.maxDimension} 颗。',
              kind: NoticeKind.error,
            );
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
  const _ShapePreview(
    this.config, {
    required this.dotColor,
    required this.boardColor,
    required this.outlineColor,
  });

  final FreeCanvasConfig config;
  final Color dotColor;
  final Color boardColor;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final step =
        math.min(size.width / config.width, size.height / config.height) * .94;
    final board = Size(config.width * step, config.height * step),
        origin = Offset(
          (size.width - board.width) / 2,
          (size.height - board.height) / 2,
        );
    final bounds = origin & board;
    final shapePath = Path();
    switch (config.shape) {
      case CanvasShape.square:
        shapePath.addRRect(
          RRect.fromRectAndRadius(bounds, Radius.circular(step * .30)),
        );
      case CanvasShape.circle:
        shapePath.addOval(bounds);
      case CanvasShape.hexagon:
        shapePath
          ..moveTo(bounds.center.dx, bounds.top + bounds.height * .125)
          ..lineTo(bounds.right, bounds.top + bounds.height * .25)
          ..lineTo(bounds.right, bounds.bottom - bounds.height * .25)
          ..lineTo(bounds.center.dx, bounds.bottom - bounds.height * .125)
          ..lineTo(bounds.left, bounds.bottom - bounds.height * .25)
          ..lineTo(bounds.left, bounds.top + bounds.height * .25)
          ..close();
    }
    canvas.drawPath(shapePath, Paint()..color = boardColor);
    canvas.save();
    canvas.clipPath(shapePath);

    // A preview made only of tiny dots disappears on a small phone. Draw a
    // readable board grid first, then place the sockets on top. Large boards
    // are decimated deterministically so the setup sheet stays responsive.
    final stride = math.max(
      1,
      (math.max(config.width, config.height) / 72).ceil(),
    );
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.55, math.min(1.2, step * .055))
      ..color = dotColor.withValues(alpha: .20);
    for (var x = 0; x <= config.width; x += stride) {
      final dx = origin.dx + x * step;
      canvas.drawLine(
        Offset(dx, origin.dy),
        Offset(dx, origin.dy + board.height),
        grid,
      );
    }
    for (var y = 0; y <= config.height; y += stride) {
      final dy = origin.dy + y * step;
      canvas.drawLine(
        Offset(origin.dx, dy),
        Offset(origin.dx + board.width, dy),
        grid,
      );
    }

    final socket = Paint()..color = dotColor.withValues(alpha: .78);
    final socketRadius = math.max(1.35, math.min(4.5, step * .22));
    for (int y = 0; y < config.height; y += stride) {
      for (int x = 0; x < config.width; x += stride) {
        if (config.contains(x, y)) {
          final spanX = math.min(stride, config.width - x);
          final spanY = math.min(stride, config.height - y);
          canvas.drawCircle(
            Offset(
              origin.dx + (x + spanX / 2) * step,
              origin.dy + (y + spanY / 2) * step,
            ),
            socketRadius,
            socket,
          );
        }
      }
    }
    canvas.restore();
    canvas.drawPath(
      shapePath,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(_ShapePreview old) =>
      old.config != config ||
      old.dotColor != dotColor ||
      old.boardColor != boardColor ||
      old.outlineColor != outlineColor;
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
    final gridPaint = Paint()..style = PaintingStyle.stroke;
    final majorGridPaint = Paint()..style = PaintingStyle.stroke;
    for (var x = 0; x <= config.width; x++) {
      final major = x > 0 && x < config.width && x % 10 == 0;
      gridPaint
        ..strokeWidth = math.max(.45, math.min(1.1, d * .045))
        ..color = dark
            ? Colors.white.withValues(alpha: major ? .18 : .075)
            : (major ? const Color(0xAAAE655C) : const Color(0x445C5046));
      majorGridPaint
        ..strokeWidth = math.max(1.0, math.min(1.8, d * .085))
        ..color = gridPaint.color;
      canvas.drawLine(
        Offset(x * cellW, 0),
        Offset(x * cellW, size.height),
        major ? majorGridPaint : gridPaint,
      );
    }
    for (var y = 0; y <= config.height; y++) {
      final major = y > 0 && y < config.height && y % 10 == 0;
      gridPaint
        ..strokeWidth = math.max(.45, math.min(1.1, d * .045))
        ..color = dark
            ? Colors.white.withValues(alpha: major ? .18 : .075)
            : (major ? const Color(0xAAAE655C) : const Color(0x445C5046));
      majorGridPaint
        ..strokeWidth = math.max(1.0, math.min(1.8, d * .085))
        ..color = gridPaint.color;
      canvas.drawLine(
        Offset(0, y * cellH),
        Offset(size.width, y * cellH),
        major ? majorGridPaint : gridPaint,
      );
    }
    // Small coordinate marks make a large blank board usable instead of
    // looking like an empty rectangle. Keep them sparse on dense boards.
    final labelStep = config.width > 120 || config.height > 120 ? 20 : 5;
    if (d >= 5) {
      final labelColor = dark
          ? Colors.white.withValues(alpha: .52)
          : const Color(0x995C5046);
      final fontSize = math.max(6.0, math.min(10.0, d * .58));
      for (var x = 0; x < config.width; x += labelStep) {
        final painter = TextPainter(
          text: TextSpan(
            text: '${x + 1}',
            style: TextStyle(color: labelColor, fontSize: fontSize),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          Offset(x * cellW + (cellW - painter.width) / 2, 1),
        );
      }
      for (var y = 0; y < config.height; y += labelStep) {
        final painter = TextPainter(
          text: TextSpan(
            text: '${y + 1}',
            style: TextStyle(color: labelColor, fontSize: fontSize),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          Offset(1, y * cellH + (cellH - painter.height) / 2),
        );
      }
    }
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
