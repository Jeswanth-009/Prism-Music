import 'package:flutter/material.dart';
import '../common/bouncing_tap_widget.dart';

class SettingRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const SettingRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final stacked =
        trailing is ButtonStyleButton &&
        (MediaQuery.sizeOf(context).width < 420 ||
            MediaQuery.textScalerOf(context).scale(14) > 17);
    Widget content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: Row(
        children: [
          if (leading != null) ...[
            if (leading is Icon)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: IconTheme(
                  data: IconThemeData(
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                  child: leading!,
                ),
              )
            else
              leading!,
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: stacked ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (stacked) ...[const SizedBox(height: 4), trailing!],
              ],
            ),
          ),
          if (trailing != null && !stacked) ...[
            const SizedBox(width: 12),
            Flexible(child: trailing!),
          ],
        ],
      ),
    );

    if (onTap != null) {
      return BouncingTapWidget(
        onTap: onTap!,
        scaleFactor: 0.98,
        child: content,
      );
    }

    return content;
  }
}
