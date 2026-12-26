import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/bead_color.dart';
import '../../domain/pattern_sheet.dart';
import '../../data/pattern_repository.dart';
import '../../widgets/app_notice.dart';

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
    for (final code in ['F13', 'A4', 'B4', 'C9', 'D7', 'H7', 'H2'])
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
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '自由画布',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: '撤销',
                  onPressed: history.isEmpty || saving
                      ? null
                      : () => setState(() => cells = history.removeLast()),
                  icon: const Icon(Icons.undo, size: 19),
                ),
                TextButton.icon(
                  onPressed: saving || cells.every((c) => c == null)
                      ? null
                      : save,
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('保存到空间'),
                ),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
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
                    child: CustomPaint(painter: _Board(List.of(cells), scheme)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final c in [...colors, null])
                  Semantics(
                    selected: ink == c,
                    child: IconButton(
                      tooltip: c?.code ?? '擦除',
                      onPressed: () => setState(() => ink = c),
                      constraints: const BoxConstraints.tightFor(
                        width: 34,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      icon: c == null
                          ? Icon(
                              Icons.auto_fix_normal,
                              color: ink == null
                                  ? scheme.primary
                                  : scheme.outline,
                            )
                          : Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.color,
                                border: Border.all(
                                  width: ink == c ? 2 : 1,
                                  color: ink == c
                                      ? scheme.onSurface
                                      : scheme.outlineVariant,
                                ),
                              ),
                              child: ink == c
                                  ? Icon(
                                      Icons.check,
                                      size: 15,
                                      color: c.color.computeLuminance() > .45
                                          ? Colors.black
                                          : Colors.white,
                                    )
                                  : null,
                            ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Board extends CustomPainter {
  _Board(this.cells, this.scheme);
  final List<BeadColor?> cells;
  final ColorScheme scheme;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint(), d = size.width / _CanvasState.w;
    canvas.drawColor(scheme.surfaceContainerLow, BlendMode.src);
    for (int i = 0; i < cells.length; i++) {
      final x = i % _CanvasState.w * d,
          y = i ~/ _CanvasState.w * d,
          c = cells[i];
      if (c == null) {
        p.color = scheme.outlineVariant;
        canvas.drawCircle(Offset(x + d / 2, y + d / 2), 1, p);
      } else {
        p.color = c.color;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + .4, y + .4, d - .8, d - .8),
            Radius.circular(d * .2),
          ),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Board old) => true;
}
