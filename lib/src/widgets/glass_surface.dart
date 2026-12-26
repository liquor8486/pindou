import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// Frost only the clipped control, never the pattern preview beneath the page.
class GlassSurface extends StatelessWidget {
  const GlassSurface({required this.child, this.radius = 32, super.key});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final solid = MediaQuery.highContrastOf(context);
    final corners = BorderRadius.circular(radius);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(
              scheme.surface,
              Colors.white,
              solid ? 0 : (dark ? .14 : .55),
            )!.withValues(alpha: solid ? 1 : .83),
            scheme.surface.withValues(alpha: solid ? 1 : .48),
          ],
        ),
        border: Border.all(
          color: dark ? Colors.white30 : Colors.white.withValues(alpha: .93),
        ),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: const [
          BoxShadow(
            color: Color(0x190E231B),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: solid
            ? panel
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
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
    super.key,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GlassSurface(
    child: TextButton.icon(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      label: Text(label),
    ),
  );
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
