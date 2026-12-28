import 'package:flutter/material.dart';

import '../../../domain/entities/song.dart';
import '../../theme/prism_theme.dart';
import '../common/bouncing_tap_widget.dart';

/// Descriptor for a single instant-play tile in [HomeQuickAccessGrid].
class QuickAccessItem {
  const QuickAccessItem({
    required this.title,
    required this.onTap,
    this.artworkUrl,
    this.icon,
    this.isActive = false,
  });

  final String title;
  final String? artworkUrl;
  final IconData? icon;
  final bool isActive;
  final VoidCallback onTap;
}

/// Horizontally scrollable shortcuts keep the featured music near the fold.
class HomeQuickAccessGrid extends StatelessWidget {
  const HomeQuickAccessGrid({super.key, required this.items});

  final List<QuickAccessItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context);
    final width = ((MediaQuery.sizeOf(context).width - 64) / 4).clamp(
      68.0,
      120.0,
    );
    return SizedBox(
      height: 26 + scale.scale(30),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.gutter),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: PrismSpacing.sm),
        itemBuilder: (context, index) => SizedBox(
          width: width,
          child: _QuickAccessTile(item: items[index]),
        ),
      ),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({required this.item});

  final QuickAccessItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final spec = context.prismSpec;

    return BouncingTapWidget(
      onTap: () {
        PrismHaptics.selection();
        item.onTap();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PrismRadius.md),
          border: Border.all(
            color: Color.alphaBlend(
              scheme.primary.withValues(alpha: .09),
              spec.hairline,
            ),
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.primary.withValues(alpha: .1), Colors.transparent],
          ),

          color: item.isActive
              ? spec.accentSoft
              : Color.alphaBlend(
                  scheme.primary.withValues(alpha: .045),
                  scheme.surfaceContainer,
                ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              item.icon ?? Icons.music_note_rounded,
              size: PrismIconSize.md,
              color: scheme.primary,
            ),
            const SizedBox(height: PrismSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.xs),
              child: Text(
                item.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: item.isActive ? scheme.primary : scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Builds a concise ordered list of [QuickAccessItem]s from live library state.
List<QuickAccessItem> buildHomeQuickAccessItems({
  required VoidCallback onLiked,
  required VoidCallback onDownloads,
  required VoidCallback onRecent,
  required VoidCallback onPodcasts,
  required List<Song> likedSongs,
  required List<Song> recentlyPlayed,
  required String? activeSongId,
  VoidCallback? onCharts,
  VoidCallback? onMixTap,
  String? mixArtworkUrl,
  String? mixTitle,
  VoidCallback? onTrendingTap,
  String? trendingArtworkUrl,
}) {
  final items = <QuickAccessItem>[
    QuickAccessItem(
      title: 'Liked',
      artworkUrl: likedSongs.firstOrNull?.thumbnailUrl,
      icon: Icons.favorite_rounded,
      onTap: onLiked,
    ),
    QuickAccessItem(
      title: 'Recently Played',
      artworkUrl: recentlyPlayed.firstOrNull?.thumbnailUrl,
      icon: Icons.history_rounded,
      isActive:
          activeSongId != null &&
          recentlyPlayed.firstOrNull?.playableId == activeSongId,
      onTap: onRecent,
    ),
    QuickAccessItem(
      title: 'Downloads',
      icon: Icons.download_done_rounded,
      onTap: onDownloads,
    ),
    QuickAccessItem(
      title: 'Podcasts',
      icon: Icons.podcasts_rounded,
      onTap: onPodcasts,
    ),
  ];

  if (onCharts != null) {
    items.insert(
      3,
      QuickAccessItem(
        title: 'Charts',
        icon: Icons.bar_chart_rounded,
        onTap: onCharts,
      ),
    );
  }
  final recent = items.removeAt(1);
  items.add(recent);

  if (onMixTap != null && mixTitle != null) {
    items.add(
      QuickAccessItem(
        title: mixTitle,
        artworkUrl: mixArtworkUrl,
        icon: Icons.auto_awesome_rounded,
        onTap: onMixTap,
      ),
    );
  }

  if (onTrendingTap != null) {
    items.add(
      QuickAccessItem(
        title: 'Trending Now',
        artworkUrl: trendingArtworkUrl,
        icon: Icons.trending_up_rounded,
        onTap: onTrendingTap,
      ),
    );
  }

  return items;
}
