import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:flutter/material.dart';

/// Inline independent loading/error/empty panel used inside a Home section.
class HomeStatusPanel extends StatelessWidget {
  const HomeStatusPanel({
    super.key,
    required this.message,
    this.icon,
    this.isLoading = false,
    this.actionLabel = 'Try again',
    this.onAction,
    this.isWarning = false,
  });

  final String message;
  final IconData? icon;
  final bool isLoading;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final accent = isWarning ? palette.amber : palette.primaryPurple;
    final action = onAction;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.glassSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color:
              isWarning
                  ? palette.amber.withValues(alpha: .38)
                  : palette.hairline,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.primaryPurple,
              ),
            )
          else
            Icon(icon ?? Icons.info_outline_rounded, size: 22, color: accent),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: HomeTypography.body(
              fontSize: 12,
              color: palette.textMuted,
              height: 1.4,
            ),
          ),
          if (action != null && actionLabel != null) ...[
            const SizedBox(height: 12),
            _PanelAction(label: actionLabel!, onPressed: action),
          ],
        ],
      ),
    );
  }
}

class _PanelAction extends StatelessWidget {
  const _PanelAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    return Material(
      color: palette.primaryPurple,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: HomeTypography.body(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.onImageText,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact inline notice used when a section has usable data but one of its
/// dependencies is stale, partial, provisional, or temporarily unavailable.
class HomeInlineNotice extends StatelessWidget {
  const HomeInlineNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.color,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final Color? color;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final accent = color ?? palette.amber;
    final action = onAction;
    final hasAction = action != null && actionLabel != null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: .32)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: HomeTypography.body(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: accent,
                height: 1.35,
              ),
            ),
          ),
          if (hasAction) ...[
            const SizedBox(width: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: action,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Text(
                    actionLabel!,
                    style: HomeTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
