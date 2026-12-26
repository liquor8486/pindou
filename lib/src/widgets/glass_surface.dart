import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Ambient misty-sage to alabaster-peach light field inspired by the 2A icon.
/// Pure vector gradient & radial glow (never blurs pattern previews).
class StudioBackdrop extends StatelessWidget {
  const StudioBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.52, 1.0],
          colors: dark
              ? const [Color(0xFF171514), Color(0xFF121110), Color(0xFF1C1715)]
              : const [Color(0xFFF5F0E8), Color(0xFFFAF8F4), Color(0xFFF4E7DD)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: CustomPaint(painter: _StudioAuraPainter(dark: dark)),
          ),
          child,
        ],
      ),
    );
  }
}

class _StudioAuraPainter extends CustomPainter {
  const _StudioAuraPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final topRightCenter = Offset(size.width * 0.88, size.height * 0.10);
    final topRightRadius = size.shortestSide * 0.62;
    final coralGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              (dark ? const Color(0xFFDF7959) : const Color(0xFFF3C8B6))
                  .withValues(alpha: dark ? 0.10 : 0.34),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: topRightCenter, radius: topRightRadius),
          );
    canvas.drawCircle(topRightCenter, topRightRadius, coralGlow);

    final topLeftCenter = Offset(size.width * 0.12, size.height * 0.18);
    final topLeftRadius = size.shortestSide * 0.68;
    final pearlGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              (dark ? const Color(0xFF9C8978) : const Color(0xFFECE2D4))
                  .withValues(alpha: dark ? 0.09 : 0.42),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: topLeftCenter, radius: topLeftRadius),
          );
    canvas.drawCircle(topLeftCenter, topLeftRadius, pearlGlow);
  }

  @override
  bool shouldRepaint(covariant _StudioAuraPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

/// Frost only the clipped control, never the pattern preview beneath the page.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.radius = 32,
    this.tint,
    super.key,
  });

  final Widget child;
  final double radius;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final solid = MediaQuery.highContrastOf(context);
    final corners = BorderRadius.circular(radius);

    final opaqueTint = tint?.withValues(alpha: 1);
    final lightBase = opaqueTint == null
        ? Colors.white
        : Color.lerp(Colors.white, opaqueTint, .13)!;
    final lightEnd = opaqueTint == null
        ? const Color(0xFFF6F2EC)
        : Color.lerp(const Color(0xFFF8F4EE), opaqueTint, .19)!;
    final darkBase = opaqueTint == null
        ? Color.lerp(scheme.surface, Colors.white, .14)!
        : Color.lerp(scheme.surface, opaqueTint, .18)!;
    final darkEnd = opaqueTint == null
        ? Color.lerp(scheme.surface, Colors.white, .07)!
        : Color.lerp(scheme.surface, opaqueTint, .10)!;

    final baseStart = solid ? scheme.surface : (dark ? darkBase : lightBase);
    final baseEnd = solid ? scheme.surface : (dark ? darkEnd : lightEnd);

    final panel = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            baseStart.withValues(alpha: solid ? 1 : (dark ? .80 : .86)),
            baseEnd.withValues(alpha: solid ? 1 : (dark ? .62 : .70)),
          ],
        ),
        border: Border.all(
          width: 1.15,
          color: dark
              ? Colors.white.withValues(alpha: solid ? .42 : .20)
              : Colors.white.withValues(alpha: .94),
        ),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: dark ? const Color(0x38050404) : const Color(0x112E241C),
            blurRadius: 20,
            offset: const Offset(0, 7),
          ),
          if (!dark)
            const BoxShadow(
              color: Color(0x0AC97B60),
              blurRadius: 26,
              offset: Offset(0, 10),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: solid
            ? panel
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: panel,
              ),
      ),
    );
  }
}

class GlassAction extends StatelessWidget {
  const GlassAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = accent ?? scheme.onSurface;
    return GlassSurface(
      tint: accent?.withValues(alpha: .22),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          foregroundColor: fg,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            fontFamilyFallback: PinDouTheme.fontFallbacks,
          ),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 20, color: accent ?? scheme.primary),
        label: Text(label),
      ),
    );
  }
}

/// Circular frosted toolbar control with a full-size touch target.
class GlassIconAction extends StatelessWidget {
  const GlassIconAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: GlassSurface(
      child: IconButton(
        icon: Icon(icon, size: 20),
        tooltip: tooltip,
        onPressed: onPressed,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      ),
    ),
  );
}

/// Tactile hollow cylindrical perler-bead swatch matching the 2A icon beads.
class PerlerBeadSwatch extends StatelessWidget {
  const PerlerBeadSwatch({
    required this.color,
    this.size = 28,
    this.selected = false,
    this.elevated = false,
    super.key,
  });

  final Color color;
  final double size;
  final bool selected;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final holeSize = size * 0.40;
    final highlight = Color.lerp(color, Colors.white, 0.24)!;
    final shade = Color.lerp(color, Colors.black, 0.14)!;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      transform: Matrix4.translationValues(
        0,
        (selected || elevated) ? -2.0 : 0,
        0,
      ),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [highlight, color, shade],
        ),
        border: Border.all(
          width: selected ? 2.0 : 1.0,
          color: selected
              ? (dark ? Colors.white : PinDouTheme.ink)
              : Colors.white.withValues(alpha: dark ? .28 : .65),
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: (selected || elevated) ? .38 : .20),
            blurRadius: (selected || elevated) ? 8 : 4,
            offset: Offset(0, (selected || elevated) ? 3.5 : 1.5),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: holeSize,
          height: holeSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: dark ? const Color(0xFF1F1C1A) : const Color(0xFFEDEAE2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x28000000),
                blurRadius: 1.5,
                offset: Offset(0, 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
