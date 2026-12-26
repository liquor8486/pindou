import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/pattern_repository.dart';
import '../../domain/bead_color.dart';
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
  static const w = 24, h = 12;
  var cells = List<BeadColor?>.filled(w * h, null);
  final history = <List<BeadColor?>>[];
  late final colors = [
    for (final code in ['M14', 'A13', 'B9', 'M2', 'H20', 'F20', 'H19'])
      widget.palette.colors.firstWhere((c) => c.code == code),
  ];
  late BeadColor? ink = colors.first;
  bool saving = false;
  (int, int)? last;

  void mark(Offset p, double step) {
    if (saving) return;
    final x = (p.dx / step).floor(), y = (p.dy / step).floor();
    if (x < 0 || x >= w || y < 0 || y >= h) {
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
        cells[(from.$2 + dy * j / n).round() * w +
                (from.$1 + dx * j / n).round()] =
            ink;
      }
      last = (x, y);
    });
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await widget.repository.saveGeneratedSheet(
        PatternSheet(
          width: w,
          height: h,
          cells: List.of(cells),
          palette: cells.whereType<BeadColor>().toSet().toList(),
        ),
        name: '手绘小图',
      );
      if (mounted) {
        setState(() {
          cells = List.filled(w * h, null);
          history.clear();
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
                Text(
                  '自由画布',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: dark
                        ? Colors.white.withValues(alpha: .08)
                        : PinDouTheme.forest.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    placedCount > 0 ? '$placedCount 颗' : '$w×$h',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: dark ? scheme.primary : PinDouTheme.forest,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '撤销',
                  visualDensity: VisualDensity.compact,
                  onPressed: history.isEmpty || saving
                      ? null
                      : () => setState(() => cells = history.removeLast()),
                  icon: const Icon(Icons.undo_rounded, size: 19),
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
                      mark(d.localPosition, box.maxWidth / w);
                      last = null;
                    },
                    onPanDown: (_) => last = null,
                    onPanStart: (d) => mark(d.localPosition, box.maxWidth / w),
                    onPanUpdate: (d) => mark(d.localPosition, box.maxWidth / w),
                    onPanEnd: (_) => last = null,
                    child: AspectRatio(
                      aspectRatio: w / h,
                      child: CustomPaint(
                        painter: _Board(List.of(cells), scheme, dark: dark),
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
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final c in [...colors, null])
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Board extends CustomPainter {
  _Board(this.cells, this.scheme, {required this.dark});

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

    final d = size.width / _CanvasState.w;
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
      final cx = (i % _CanvasState.w + 0.5) * d;
      final cy = (i ~/ _CanvasState.w + 0.5) * d;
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
