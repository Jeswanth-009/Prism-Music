import 'package:flutter/material.dart';

import '../../../domain/entities/song.dart';
import '../../theme/prism_theme.dart';
import '../common/bouncing_tap_widget.dart';
import '../prism/prism_artwork.dart';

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

/// Spotify-inspired compact 2-column × 3-row Quick Access Grid (`56dp` rows)
/// giving users 6 instant-play destinations right above the first fold.
///
/// Uses pure tonal surface separation (zero card borders or neon glows).
class HomeQuickAccessGrid extends StatelessWidget {
  const HomeQuickAccessGrid({
    super.key,
    required this.items,
  });

  final List<QuickAccessItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final visible = items.take(6).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.gutter),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: visible.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisExtent: 56,
          crossAxisSpacing: PrismSpacing.sm,
          mainAxisSpacing: PrismSpacing.sm,
        ),
        itemBuilder: (context, index) =>
            _QuickAccessTile(item: visible[index]),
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PrismRadius.sm - 2),
        child: ColoredBox(
          color: item.isActive
              ? spec.accentSoft
              : scheme.surfaceContainerHigh,
          child: Row(
            children: [
              SizedBox.square(
                dimension: 56,
                child: (item.artworkUrl != null && item.artworkUrl!.isNotEmpty)
                    ? PrismArtwork(
                        url: item.artworkUrl!,
                        width: 56,
                        height: 56,
                      )
                    : ColoredBox(
                        color: item.isActive
                            ? scheme.primary.withValues(alpha: 0.22)
                            : scheme.surfaceContainerHighest,
                        child: Icon(
                          item.icon ?? Icons.music_note_rounded,
                          size: PrismIconSize.md + 2,
                          color: item.isActive
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(width: PrismSpacing.sm + 2),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: PrismSpacing.sm),
                  child: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: item.isActive ? scheme.primary : scheme.onSurface,
                    ),
                  ),
                ),
              ),
              if (item.isActive)
                Padding(
                  padding: const EdgeInsets.only(right: PrismSpacing.sm),
                  child: Icon(
                    Icons.graphic_eq_rounded,
                    size: PrismIconSize.sm,
                    color: scheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Builds a concise ordered list of up to 6 [QuickAccessItem]s from live library state.
List<QuickAccessItem> buildHomeQuickAccessItems({
  required VoidCallback onLiked,
  required VoidCallback onDownloads,
  required VoidCallback onRecent,
  required VoidCallback onPodcasts,
  required List<Song> likedSongs,
  required List<Song> recentlyPlayed,
  required String? activeSongId,
  VoidCallback? onMixTap,
  String? mixArtworkUrl,
  String? mixTitle,
  VoidCallback? onTrendingTap,
  String? trendingArtworkUrl,
}) {
  final items = <QuickAccessItem>[
    QuickAccessItem(
      title: 'Liked Songs',
      artworkUrl: likedSongs.firstOrNull?.thumbnailUrl,
      icon: Icons.favorite_rounded,
      onTap: onLiked,
    ),
    QuickAccessItem(
      title: 'Recently Played',
      artworkUrl: recentlyPlayed.firstOrNull?.thumbnailUrl,
      icon: Icons.history_rounded,
      isActive: activeSongId != null &&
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

  return items.take(6).toList();
}
