import 'package:flutter/material.dart';

import '../../../core/services/daily_mix_service.dart';
import '../../theme/prism_theme.dart';
import '../home/home_hero_card.dart';

class PrismDailyMixCard extends StatelessWidget {
  const PrismDailyMixCard({
    super.key,
    required this.mix,
    required this.onTap,
    required this.onPlay,
    required this.width,
  });

  final DailyMix mix;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(PrismRadius.lg);
    final art = mix.artworkUrls.toSet().take(3).toList();
    return SizedBox(
      width: width,
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                mix.primaryAccent.withValues(alpha: .32),
                mix.secondaryAccent.withValues(alpha: .09),
              ],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Row(
              children: [
                const SizedBox(width: PrismSpacing.md),
                SizedBox(
                  width: width * .31,
                  child: art.isEmpty
                      ? const Icon(Icons.album_rounded, size: 48)
                      : MixSleeves(urls: art),
                ),
                const SizedBox(width: PrismSpacing.md),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mix.title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: PrismSpacing.xs),
                      Text(
                        mix.topArtists.isEmpty
                            ? mix.subtitle
                            : mix.topArtists.take(3).join(' · '),
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Play ${mix.title}',
                  onPressed: onPlay,
                  icon: const Icon(Icons.play_arrow_rounded),
                ),
                const SizedBox(width: PrismSpacing.xs),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
