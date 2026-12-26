import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../services/user_facing_error.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';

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
  double _imageZoom = _minImageZoom;
  Rect? _selectionRect;
  Offset _imageOffset = Offset.zero;
  double _gestureStartZoom = _minImageZoom;
  Offset _gestureStartImageOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
  Offset _gestureStartImagePoint = Offset.zero;
  Rect? _gestureStartCrop;
  bool _gestureMovesCrop = false;
  String? _activeCropHandle;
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
    final selected = _selectionRect;
    if (selected == null) return visible;
    final intersection = selected.intersect(visible);
    return intersection.width < 2 || intersection.height < 2
        ? visible
        : intersection;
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
    setState(() {
      _selectionRect = Rect.fromCenter(
        center: nextCenter,
        width: current.width,
        height: current.height,
      );
    });
  }

  void _resizeCrop(String handle, Offset delta, Rect imageRect, Size viewport) {
    final visible = imageRect.intersect(Offset.zero & viewport);
    final current = _cropRect(imageRect, _baseImageRect(viewport), viewport);
    var left = current.left;
    var top = current.top;
    var right = current.right;
    var bottom = current.bottom;
    const minimum = 24.0;
    if (handle.contains('l')) {
      left = (left + delta.dx).clamp(visible.left, right - minimum);
    }
    if (handle.contains('r')) {
      right = (right + delta.dx).clamp(left + minimum, visible.right);
    }
    if (handle.contains('t')) {
      top = (top + delta.dy).clamp(visible.top, bottom - minimum);
    }
    if (handle.contains('b')) {
      bottom = (bottom + delta.dy).clamp(top + minimum, visible.bottom);
    }
    setState(() => _selectionRect = Rect.fromLTRB(left, top, right, bottom));
  }

  Widget _handle(String id, Rect crop, Rect imageRect, Size viewport) {
    final center = switch (id) {
      'tl' => crop.topLeft,
      't' => Offset(crop.center.dx, crop.top),
      'tr' => crop.topRight,
      'r' => Offset(crop.right, crop.center.dy),
      'br' => crop.bottomRight,
      'b' => Offset(crop.center.dx, crop.bottom),
      'bl' => crop.bottomLeft,
      _ => Offset(crop.left, crop.center.dy),
    };
    return Positioned(
      left: (center.dx - 8).clamp(0.0, math.max(0, viewport.width - 16)),
      top: (center.dy - 8).clamp(0.0, math.max(0, viewport.height - 16)),
      child: Listener(
        key: Key('crop-handle-$id'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _activeCropHandle = id,
        onPointerMove: (event) =>
            _resizeCrop(id, event.delta, imageRect, viewport),
        onPointerUp: (_) => _activeCropHandle = null,
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: PinDouTheme.forest, width: 2),
            borderRadius: BorderRadius.circular(5),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
          ),
        ),
      ),
    );
  }

  void _handleScaleStart(ScaleStartDetails details, Rect crop, Rect base) {
    _gestureStartZoom = _imageZoom;
    _gestureStartImageOffset = _imageOffset;
    _gestureStartFocal = details.localFocalPoint;
    _gestureStartImagePoint =
        (details.localFocalPoint - base.center - _imageOffset) / _imageZoom;
    _gestureStartCrop = crop;
    const edgeDistance = 24.0;
    final point = details.localFocalPoint;
    final horizontal = (point.dx - crop.left).abs() <= edgeDistance
        ? 'l'
        : (point.dx - crop.right).abs() <= edgeDistance
        ? 'r'
        : '';
    final vertical = (point.dy - crop.top).abs() <= edgeDistance
        ? 't'
        : (point.dy - crop.bottom).abs() <= edgeDistance
        ? 'b'
        : '';
    _activeCropHandle =
        details.pointerCount == 1 &&
            (horizontal.isNotEmpty || vertical.isNotEmpty)
        ? '$vertical$horizontal'
        : null;
    _gestureMovesCrop =
        _activeCropHandle == null && crop.contains(details.localFocalPoint);
  }

  void _handleScaleUpdate(
    ScaleUpdateDetails details,
    Rect crop,
    Size viewport,
  ) {
    final base = _baseImageRect(viewport);
    if (details.pointerCount > 1 || (details.scale - 1).abs() > .005) {
      _activeCropHandle = null;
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
      final intersection = targetCrop.intersect(visible);
      final safeCrop = intersection.width > 2 && intersection.height > 2
          ? intersection
          : visible;
      final safeOffset = _clampImageOffset(
        offset: proposed,
        zoom: nextZoom,
        base: base,
        crop: safeCrop,
      );
      setState(() {
        _imageZoom = nextZoom;
        _imageOffset = safeOffset;
        _selectionRect = safeCrop.width > 2 && safeCrop.height > 2
            ? safeCrop
            : visible;
      });
      return;
    }

    final activeHandle = _activeCropHandle;
    if (activeHandle != null) {
      _resizeCrop(
        activeHandle,
        details.focalPointDelta,
        _imageRect(base),
        viewport,
      );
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
      _selectionRect = crop.intersect(visible);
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
    // Full-frame confirmation and automatic generation use identical bytes.
    if (x == 0 && y == 0 && width == _sourceWidth && height == _sourceHeight) {
      return widget.imageBytes;
    }
    return compute<Map<String, Object?>, Uint8List>(
      _cropOriginalInBackground,
      <String, Object?>{
        'bytes': widget.imageBytes,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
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
        showAppNotice(
          context,
          '裁剪失败：${userFacingError(error, fallback: '请重新选择图片后重试。')}',
          kind: NoticeKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _cropping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtle = PinDouTheme.subtleInk(context);
    return StudioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                    '默认使用整张图；拖动取景框或边缘手柄，可自由调整宽高比例。',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: subtle),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    key: const Key('crop-viewport'),
                    width: viewport.width,
                    height: viewport.height,
                    child: Listener(
                      onPointerSignal: (event) {
                        if (event is PointerScrollEvent) {
                          GestureBinding.instance.pointerSignalResolver
                              .register(event, (signal) {
                                if (signal is PointerScrollEvent) {
                                  final factor = math.exp(
                                    -signal.scrollDelta.dy * .0015,
                                  );
                                  _setImageZoom(_imageZoom * factor, viewport);
                                }
                              });
                        }
                      },
                      child: GestureDetector(
                        onScaleStart: (details) =>
                            _handleScaleStart(details, crop, base),
                        onScaleUpdate: (details) =>
                            _handleScaleUpdate(details, crop, viewport),
                        onScaleEnd: (_) => _activeCropHandle = null,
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
                                        child: Icon(
                                          Icons.broken_image_outlined,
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
                            for (final handle in const [
                              'tl',
                              't',
                              'tr',
                              'r',
                              'br',
                              'b',
                              'bl',
                              'l',
                            ])
                              _handle(handle, crop, imageRect, viewport),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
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
      ),
    );
  }
}

Uint8List _cropOriginalInBackground(Map<String, Object?> message) {
  final source = img.decodeImage(message['bytes']! as Uint8List);
  if (source == null) throw const FormatException('无法解码原图');
  final x = (message['x']! as int).clamp(0, source.width - 1).toInt();
  final y = (message['y']! as int).clamp(0, source.height - 1).toInt();
  final width = (message['width']! as int).clamp(1, source.width - x).toInt();
  final height = (message['height']! as int)
      .clamp(1, source.height - y)
      .toInt();
  final cropped = img.copyCrop(
    source,
    x: x,
    y: y,
    width: width,
    height: height,
  );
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
