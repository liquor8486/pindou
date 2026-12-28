import 'package:material_ui/material_ui.dart';

import '../theme.dart';

enum NoticeKind { success, error, info }

enum AppNoticePlacement { standard, aboveBottomNavigation }

typedef AppNoticeAction = ({String label, VoidCallback onPressed});

/// Shows the app-wide themed floating notice used by every feature.
void showAppNotice(
  BuildContext context,
  String message, {
  NoticeKind kind = NoticeKind.success,
  AppNoticeAction? action,
  AppNoticePlacement placement = AppNoticePlacement.standard,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final isError = kind == NoticeKind.error;
  final bottomMargin = switch (placement) {
    AppNoticePlacement.standard => 16 + MediaQuery.paddingOf(context).bottom,
    AppNoticePlacement.aboveBottomNavigation => 4.0,
  };
  final accent = isError ? colors.error : colors.primary;
  final icon = switch (kind) {
    NoticeKind.success => Icons.check_circle_outline,
    NoticeKind.error => Icons.error_outline,
    NoticeKind.info => Icons.info_outline,
  };
  final background = theme.brightness == Brightness.dark
      ? colors.surfaceContainerHigh
      : Color.alphaBlend(accent.withAlpha(18), PinDouTheme.cream);

  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 2500),
        persist: false,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        backgroundColor: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant.withAlpha(90)),
        ),
        margin: EdgeInsets.fromLTRB(16, 0, 16, bottomMargin),
        content: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, progress, child) => Opacity(
            opacity: progress,
            child: Transform.translate(
              offset: Offset(0, (1 - progress) * 8),
              child: child,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(message, style: TextStyle(color: colors.onSurface)),
              ),
            ],
          ),
        ),
        action: action == null
            ? null
            : SnackBarAction(
                label: action.label,
                onPressed: action.onPressed,
                textColor: colors.primary,
              ),
      ),
    );
}
