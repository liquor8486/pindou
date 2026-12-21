import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/pattern_record.dart';
import '../../services/pattern_thumbnail_cache.dart';
import '../../theme.dart';
import '../../widgets/transparency_checkerboard.dart';

class PatternThumbnail extends StatefulWidget {
  const PatternThumbnail({required this.record, this.cache, super.key});

  final PatternRecord record;
  final PatternThumbnailCache? cache;

  @override
  State<PatternThumbnail> createState() => _PatternThumbnailState();
}

class _PatternThumbnailState extends State<PatternThumbnail> {
  late Future<Uint8List?> _thumbnail = _load();

  Future<Uint8List?> _load() =>
      (widget.cache ?? PatternThumbnailCache.shared).load(widget.record);

  @override
  void didUpdateWidget(covariant PatternThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cache != oldWidget.cache ||
        PatternThumbnailCache.keyFor(widget.record) !=
            PatternThumbnailCache.keyFor(oldWidget.record)) {
      _thumbnail = _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(Icons.grid_4x4_rounded, color: PinDouTheme.forest);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox.square(
        dimension: 50,
        child: TransparencyCheckerboard(
          child: FutureBuilder<Uint8List?>(
            future: _thumbnail,
            builder: (context, snapshot) {
              final bytes = snapshot.data;
              if (snapshot.connectionState != ConnectionState.done ||
                  bytes == null) {
                return fallback;
              }
              return Image.memory(
                bytes,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.none,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stackTrace) => fallback,
              );
            },
          ),
        ),
      ),
    );
  }
}
