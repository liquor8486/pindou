import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

import '../../theme.dart';

class CropPage extends StatefulWidget {
  const CropPage({required this.imageBytes, this.imageProvider, super.key});

  final Uint8List imageBytes;
  final ImageProvider<Object>? imageProvider;

  @override
  State<CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<CropPage> {
  late final img.Image _source;
  double _zoom = .82;
  Offset _offset = Offset.zero;
  Offset? _dragStart;
  bool _isMoving = false;

  @override
  void initState() {
    super.initState();
    final decoded = img.decodeImage(widget.imageBytes);
    if (decoded == null) throw const FormatException('无法识别图片');
    _source = decoded;
  }

  Rect _imageRect(Size viewport) {
    final scale = (viewport.width / _source.width).clamp(
      0,
      viewport.height / _source.height,
    );
    final width = (_source.width * scale).toDouble();
    final height = (_source.height * scale).toDouble();
    return Rect.fromLTWH(
      (viewport.width - width) / 2,
      (viewport.height - height) / 2,
      width,
      height,
    );
  }

  Rect _cropRect(Rect imageRect) {
    final side = imageRect.shortestSide * _zoom;
    final left =
        (imageRect.left +
                (imageRect.width - side) / 2 +
                _offset.dx * imageRect.width)
            .clamp(imageRect.left, imageRect.right - side)
            .toDouble();
    final top =
        (imageRect.top +
                (imageRect.height - side) / 2 +
                _offset.dy * imageRect.height)
            .clamp(imageRect.top, imageRect.bottom - side)
            .toDouble();
    return Rect.fromLTWH(left, top, side, side);
  }

  void _moveCrop(Offset delta, Rect imageRect) {
    final side = imageRect.shortestSide * _zoom;
    final current = _cropRect(imageRect);
    final nextLeft = (current.left + delta.dx)
        .clamp(imageRect.left, imageRect.right - side)
        .toDouble();
    final nextTop = (current.top + delta.dy)
        .clamp(imageRect.top, imageRect.bottom - side)
        .toDouble();
    final centeredLeft = imageRect.left + (imageRect.width - side) / 2;
    final centeredTop = imageRect.top + (imageRect.height - side) / 2;
    setState(() {
      _offset = Offset(
        (nextLeft - centeredLeft) / imageRect.width,
        (nextTop - centeredTop) / imageRect.height,
      );
    });
  }

  Uint8List _croppedBytes(Rect crop, Rect imageRect) {
    final x = ((crop.left - imageRect.left) / imageRect.width * _source.width)
        .floor();
    final y = ((crop.top - imageRect.top) / imageRect.height * _source.height)
        .floor();
    final side = (crop.width / imageRect.width * _source.width).round();
    final safeX = x.clamp(0, _source.width - 1).toInt();
    final safeY = y.clamp(0, _source.height - 1).toInt();
    final safeSide = side.clamp(
      1,
      (_source.width - safeX).clamp(1, _source.height - safeY),
    );
    final squareSide = safeSide.clamp(1, _source.height - safeY).toInt();
    final cropped = img.copyCrop(
      _source,
      x: safeX,
      y: safeY,
      width: squareSide,
      height: squareSide,
    );
    return Uint8List.fromList(img.encodePng(cropped));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('裁剪图案')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewport = Size(
              (constraints.maxWidth - 40)
                  .clamp(200.0, constraints.maxWidth)
                  .toDouble(),
              constraints.maxHeight * .62,
            );
            final imageRect = _imageRect(viewport);
            final crop = _cropRect(imageRect);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                Text(
                  '移动取景框，选出想制作的正方形区域。',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: Colors.black54),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: viewport.height,
                  child: GestureDetector(
                    onPanStart: (details) {
                      _dragStart = details.localPosition;
                      _isMoving = crop.contains(details.localPosition);
                    },
                    onPanUpdate: (details) {
                      if (_isMoving && _dragStart != null) {
                        _moveCrop(details.delta, imageRect);
                      }
                    },
                    onPanEnd: (_) {
                      _dragStart = null;
                      _isMoving = false;
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fromRect(
                          rect: imageRect,
                          child: Image(
                            image:
                                widget.imageProvider ??
                                MemoryImage(widget.imageBytes),
                            fit: BoxFit.fill,
                            frameBuilder:
                                (context, child, frame, synchronousCall) {
                                  if (frame != null || synchronousCall) {
                                    return child;
                                  }
                                  final scheme = Theme.of(context).colorScheme;
                                  return ColoredBox(
                                    color: scheme.surfaceContainerHighest,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: scheme.primary,
                                      ),
                                    ),
                                  );
                                },
                            errorBuilder: (context, error, stackTrace) =>
                                ColoredBox(
                                  color: Theme.of(context).colorScheme.surface,
                                  child: Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ),
                          ),
                        ),
                        CustomPaint(painter: _CropOverlayPainter(crop)),
                        Positioned.fromRect(
                          rect: crop,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.zoom_out_rounded,
                      color: PinDouTheme.forest,
                    ),
                    Expanded(
                      child: Slider(
                        value: _zoom,
                        min: .35,
                        max: 1,
                        divisions: 13,
                        label: '${(_zoom * 100).round()}%',
                        onChanged: (value) => setState(() => _zoom = value),
                      ),
                    ),
                    const Icon(
                      Icons.zoom_in_rounded,
                      color: PinDouTheme.forest,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pop(_croppedBytes(crop, imageRect)),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('使用此裁剪'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter(this.crop);
  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Paint()..color = Colors.black.withValues(alpha: .58);
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, crop.top), shade);
    canvas.drawRect(
      Rect.fromLTRB(0, crop.bottom, size.width, size.height),
      shade,
    );
    canvas.drawRect(Rect.fromLTRB(0, crop.top, crop.left, crop.bottom), shade);
    canvas.drawRect(
      Rect.fromLTRB(crop.right, crop.top, size.width, crop.bottom),
      shade,
    );
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .58)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = crop.left + crop.width * i / 3;
      final y = crop.top + crop.height * i / 3;
      canvas.drawLine(Offset(x, crop.top), Offset(x, crop.bottom), line);
      canvas.drawLine(Offset(crop.left, y), Offset(crop.right, y), line);
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.crop != crop;
}
