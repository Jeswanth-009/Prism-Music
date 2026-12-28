import 'package:flutter/material.dart';
import '../../theme/prism_theme.dart';

/// Available Home feed mood filters.
enum HomeMoodFilter {
  all('All', Icons.auto_awesome_rounded),
  focus('Focus', Icons.lightbulb_outline_rounded),
  chill('Chill', Icons.nightlight_round),
  workout('Workout', Icons.fitness_center_rounded),
  energy('Energy', Icons.bolt_rounded),
  relax('Relax', Icons.spa_rounded),
  commute('Commute', Icons.directions_car_rounded);

  final String label;
  final IconData icon;
  const HomeMoodFilter(this.label, this.icon);
}

/// Sticky / pinned horizontal pill bar for instant in-feed mood filtering.
/// Pure vector iconography with zero emojis.
class HomeMoodFilterBar extends StatelessWidget {
  const HomeMoodFilterBar({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final HomeMoodFilter selected;
  final ValueChanged<HomeMoodFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.gutter),
          child: Text('Choose a mood', style: theme.textTheme.titleMedium),
        ),
        SizedBox(
          height: 52,
          child: ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [
                Colors.transparent,
                PrismColors.ink,
                PrismColors.ink,
                Colors.transparent,
              ],
              stops: [0.0, 0.03, 0.93, 1.0],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              itemCount: HomeMoodFilter.values.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: PrismSpacing.sm),
              itemBuilder: (context, index) {
                final mood = HomeMoodFilter.values[index];
                final isSelected = mood == selected;

                return Center(
                  child: FilterChip(
                    avatar: Icon(
                      mood.icon,
                      size: PrismIconSize.xs + 1,
                      color: isSelected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    label: Text(mood.label),
                    labelStyle: theme.textTheme.labelMedium?.copyWith(
                      color: isSelected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    selected: isSelected,
                    selectedColor: theme.colorScheme.primary,
                    backgroundColor: theme.colorScheme.surfaceContainerHigh,
                    showCheckmark: false,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) {
                      PrismHaptics.selection();
                      onSelect(mood);
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
