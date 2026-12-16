import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../widgets/app_notice.dart';

class CropPage extends StatefulWidget {
  const CropPage({required this.imageBytes, this.imageProvider, super.key});

  final Uint8List imageBytes;
  final ImageProvider<Object>? imageProvider;

  @override
  State<CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<CropPage> {
  static const double _minImageZoom = 1;
  static const double _maxImageZoom = 5;
  static const int _maxPreviewDimension = 2048;

  late final int _sourceWidth;
  late final int _sourceHeight;
  late final ImageProvider<Object> _previewProvider;
  double _cropScale = .82;
  double _imageZoom = _minImageZoom;
  Offset? _cropCenter;
  Offset _imageOffset = Offset.zero;
  double _gestureStartZoom = _minImageZoom;
  Offset _gestureStartImageOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
  Offset _gestureStartImagePoint = Offset.zero;
  Rect? _gestureStartCrop;
  bool _gestureMovesCrop = false;
  bool _cropping = false;

  @override
  void initState() {
    super.initState();
    final decoder = img.findDecoderForData(widget.imageBytes);
    final info = decoder?.startDecode(widget.imageBytes);
    if (info == null || info.width < 1 || info.height < 1) {
      throw const FormatException('无法识别图片');
    }
    _sourceWidth = info.width;
    _sourceHeight = info.height;
    _previewProvider =
        widget.imageProvider ??
        ResizeImage(
          MemoryImage(widget.imageBytes),
          width: _maxPreviewDimension,
          height: _maxPreviewDimension,
          policy: ResizeImagePolicy.fit,
        );
  }

  Rect _baseImageRect(Size viewport) {
    final scale = math.min(
      viewport.width / _sourceWidth,
      viewport.height / _sourceHeight,
    );
    final width = _sourceWidth * scale;
    final height = _sourceHeight * scale;
    return Rect.fromLTWH(
      (viewport.width - width) / 2,
      (viewport.height - height) / 2,
      width,
      height,
    );
  }

  Rect _imageRect(Rect base) => Rect.fromCenter(
    center: base.center + _imageOffset,
    width: base.width * _imageZoom,
    height: base.height * _imageZoom,
  );

  Rect _cropRect(Rect imageRect, Rect base, Size viewport) {
    final visible = imageRect.intersect(Offset.zero & viewport);
    final side = math.min(base.shortestSide * _cropScale, visible.shortestSide);
    final desired = _cropCenter ?? visible.center;
    final center = Offset(
      desired.dx.clamp(visible.left + side / 2, visible.right - side / 2),
      desired.dy.clamp(visible.top + side / 2, visible.bottom - side / 2),
    );
    return Rect.fromCenter(center: center, width: side, height: side);
  }

  Offset _clampImageOffset({
    required Offset offset,
    required double zoom,
    required Rect base,
    required Rect crop,
  }) {
    final halfWidth = base.width * zoom / 2;
    final halfHeight = base.height * zoom / 2;
    return Offset(
      offset.dx
          .clamp(
            crop.right - base.center.dx - halfWidth,
            crop.left - base.center.dx + halfWidth,
          )
          .toDouble(),
      offset.dy
          .clamp(
            crop.bottom - base.center.dy - halfHeight,
            crop.top - base.center.dy + halfHeight,
          )
          .toDouble(),
    );
  }

  void _setImageZoom(double value, Size viewport) {
    final nextZoom = value.clamp(_minImageZoom, _maxImageZoom).toDouble();
    final base = _baseImageRect(viewport);
    final currentCrop = _cropRect(_imageRect(base), base, viewport);
    final nextOffset = _clampImageOffset(
      offset: _imageOffset,
      zoom: nextZoom,
      base: base,
      crop: currentCrop,
    );
    setState(() {
      _imageZoom = nextZoom;
      _imageOffset = nextOffset;
    });
  }

  void _moveCrop(Offset delta, Rect imageRect, Rect base, Size viewport) {
    final current = _cropRect(imageRect, base, viewport);
    final visible = imageRect.intersect(Offset.zero & viewport);
    final nextCenter = Offset(
      (current.center.dx + delta.dx).clamp(
        visible.left + current.width / 2,
        visible.right - current.width / 2,
      ),
      (current.center.dy + delta.dy).clamp(
        visible.top + current.height / 2,
        visible.bottom - current.height / 2,
      ),
    );
    final nextCrop = Rect.fromCenter(
      center: nextCenter,
      width: current.width,
      height: current.height,
    );
    setState(() {
      _cropCenter = nextCenter;
      _imageOffset = _clampImageOffset(
        offset: _imageOffset,
        zoom: _imageZoom,
        base: base,
        crop: nextCrop,
      );
    });
  }

  void _handleScaleStart(ScaleStartDetails details, Rect crop, Rect base) {
    _gestureStartZoom = _imageZoom;
    _gestureStartImageOffset = _imageOffset;
    _gestureStartFocal = details.localFocalPoint;
    _gestureStartImagePoint =
        (details.localFocalPoint - base.center - _imageOffset) / _imageZoom;
    _gestureStartCrop = crop;
    _gestureMovesCrop = crop.contains(details.localFocalPoint);
  }

  void _handleScaleUpdate(
    ScaleUpdateDetails details,
    Rect crop,
    Size viewport,
  ) {
    final base = _baseImageRect(viewport);
    if (details.pointerCount > 1 || (details.scale - 1).abs() > .005) {
      final nextZoom = (_gestureStartZoom * details.scale)
          .clamp(_minImageZoom, _maxImageZoom)
          .toDouble();
      final proposed =
          details.localFocalPoint -
          base.center -
          _gestureStartImagePoint * nextZoom;
      final newImageRect = Rect.fromCenter(
        center: base.center + proposed,
        width: base.width * nextZoom,
        height: base.height * nextZoom,
      );
      final visible = newImageRect.intersect(Offset.zero & viewport);
      final targetCrop = _gestureStartCrop ?? crop;
      final safeCrop = Rect.fromCenter(
        center: targetCrop.center,
        width: math.min(targetCrop.width, visible.width),
        height: math.min(targetCrop.height, visible.height),
      );
      final safeOffset = _clampImageOffset(
        offset: proposed,
        zoom: nextZoom,
        base: base,
        crop: safeCrop,
      );
      setState(() {
        _imageZoom = nextZoom;
        _imageOffset = safeOffset;
        _cropCenter = targetCrop.center;
      });
      return;
    }

    if (_gestureMovesCrop) {
      _moveCrop(details.focalPointDelta, _imageRect(base), base, viewport);
      return;
    }

    final proposed =
        _gestureStartImageOffset +
        (details.localFocalPoint - _gestureStartFocal);
    final nextRect = Rect.fromCenter(
      center: base.center + proposed,
      width: base.width * _imageZoom,
      height: base.height * _imageZoom,
    );
    final visible = nextRect.intersect(Offset.zero & viewport);
    setState(() {
      _imageOffset = _clampImageOffset(
        offset: proposed,
        zoom: _imageZoom,
        base: base,
        crop: crop.intersect(visible),
      );
    });
  }

  Future<Uint8List> _croppedBytes(Rect crop, Rect displayedImageRect) async {
    final x =
        ((crop.left - displayedImageRect.left) /
                displayedImageRect.width *
                _sourceWidth)
            .floor();
    final y =
        ((crop.top - displayedImageRect.top) /
                displayedImageRect.height *
                _sourceHeight)
            .floor();
    final width = (crop.width / displayedImageRect.width * _sourceWidth)
        .round();
    final height = (crop.height / displayedImageRect.height * _sourceHeight)
        .round();
    final side = math.max(1, math.min(width, height));
    return compute<Map<String, Object?>, Uint8List>(
      _cropOriginalInBackground,
      <String, Object?>{
        'bytes': widget.imageBytes,
        'x': x,
        'y': y,
        'side': side,
      },
    );
  }

  Future<void> _finishCrop(Rect crop, Rect imageRect) async {
    setState(() => _cropping = true);
    try {
      final bytes = await _croppedBytes(crop, imageRect);
      if (mounted) Navigator.of(context).pop(bytes);
    } catch (error) {
      if (mounted) {
        showAppNotice(context, '裁剪失败：$error', kind: NoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => _cropping = false);
    }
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
            final base = _baseImageRect(viewport);
            final imageRect = _imageRect(base);
            final crop = _cropRect(imageRect, base, viewport);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                Text(
                  '拖动取景框选择区域；双指缩放或拖动图片查看细节。',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: Colors.black54),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  key: const Key('crop-viewport'),
                  width: viewport.width,
                  height: viewport.height,
                  child: Listener(
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent) {
                        GestureBinding.instance.pointerSignalResolver.register(
                          event,
                          (signal) {
                            if (signal is PointerScrollEvent) {
                              final factor = math.exp(
                                -signal.scrollDelta.dy * .0015,
                              );
                              _setImageZoom(_imageZoom * factor, viewport);
                            }
                          },
                        );
                      }
                    },
                    child: GestureDetector(
                      onScaleStart: (details) =>
                          _handleScaleStart(details, crop, base),
                      onScaleUpdate: (details) =>
                          _handleScaleUpdate(details, crop, viewport),
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        fit: StackFit.expand,
                        children: [
                          Positioned.fromRect(
                            rect: imageRect,
                            child: Image(
                              image: _previewProvider,
                              key: const Key('crop-source-image'),
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.medium,
                              frameBuilder:
                                  (context, child, frame, synchronousCall) {
                                    if (frame != null || synchronousCall) {
                                      return child;
                                    }
                                    final scheme = Theme.of(context)
                                        .colorScheme;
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
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    child: const Center(
                                      child: Icon(Icons.broken_image_outlined),
                                    ),
                                  ),
                            ),
                          ),
                          CustomPaint(painter: _CropOverlayPainter(crop)),
                          Positioned.fromRect(
                            rect: crop,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                key: const Key('crop-selection'),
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
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.zoom_out_rounded),
                    Expanded(
                      child: Slider(
                        key: const Key('crop-image-zoom'),
                        value: _imageZoom,
                        min: _minImageZoom,
                        max: _maxImageZoom,
                        divisions: 16,
                        label: '${_imageZoom.toStringAsFixed(1)}×',
                        onChanged: (value) => _setImageZoom(value, viewport),
                      ),
                    ),
                    Text('${_imageZoom.toStringAsFixed(1)}×'),
                  ],
                ),
                Row(
                  children: [
                    const Icon(Icons.crop_free_rounded),
                    Expanded(
                      child: Slider(
                        key: const Key('crop-window-size'),
                        value: _cropScale,
                        min: .35,
                        max: 1,
                        divisions: 13,
                        label: '${(_cropScale * 100).round()}%',
                        onChanged: (value) =>
                            setState(() => _cropScale = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _cropping
                      ? null
                      : () => _finishCrop(crop, imageRect),
                  icon: _cropping
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text(_cropping ? '正在处理…' : '使用此裁剪'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Uint8List _cropOriginalInBackground(Map<String, Object?> message) {
  final source = img.decodeImage(message['bytes']! as Uint8List);
  if (source == null) throw const FormatException('无法解码原图');
  final x = (message['x']! as int).clamp(0, source.width - 1).toInt();
  final y = (message['y']! as int).clamp(0, source.height - 1).toInt();
  final side = (message['side']! as int)
      .clamp(1, math.min(source.width - x, source.height - y))
      .toInt();
  final cropped = img.copyCrop(source, x: x, y: y, width: side, height: side);
  return Uint8List.fromList(img.encodePng(cropped));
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
