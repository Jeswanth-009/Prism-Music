import 'package:flutter/material.dart';

import '../../theme/prism_theme.dart';

/// Borderless tonal search bar header with integrated clear and Find-a-Song actions.
class SearchHeaderBar extends StatelessWidget {
  const SearchHeaderBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onRecognizeTap,
    this.embedded = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onRecognizeTap;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasText = controller.text.isNotEmpty;

    return Row(
      children: [
        if (!embedded) ...[
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back',
          ),
          const SizedBox(width: PrismSpacing.xs),
        ],
        Expanded(
          child: Container(
            height: MediaQuery.textScalerOf(
              context,
            ).scale(52).clamp(52.0, 90.0),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(PrismRadius.md),
              border: Border.all(
                color: focusNode.hasFocus
                    ? scheme.primary
                    : context.prismSpec.hairline,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: PrismSpacing.md + 2),
                Icon(
                  Icons.search_rounded,
                  size: PrismIconSize.md + 1,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: PrismSpacing.sm + 2),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    textInputAction: TextInputAction.search,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Songs, artists, lyrics…',
                      hintStyle: theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                  ),
                ),
                if (hasText)
                  IconButton(
                    onPressed: onClear,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: PrismIconSize.md,
                    ),
                    tooltip: 'Clear',
                    visualDensity: VisualDensity.compact,
                  ),
                IconButton.filledTonal(
                  onPressed: onRecognizeTap,
                  icon: const Icon(
                    Icons.graphic_eq_rounded,
                    size: PrismIconSize.md,
                  ),
                  tooltip: 'Identify song',
                  visualDensity: VisualDensity.compact,
                  color: scheme.primary,
                ),
                const SizedBox(width: PrismSpacing.xs + 2),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
