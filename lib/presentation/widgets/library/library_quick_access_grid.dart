import 'package:flutter/material.dart';

import '../../blocs/library/library_state.dart';
import '../../pages/downloads_page.dart';
import '../../pages/liked_songs_page.dart';
import '../../pages/recently_played_page.dart';
import '../../pages/stats_page.dart';
import '../../theme/prism_theme.dart';
import '../common/bouncing_tap_widget.dart';
import '../prism/prism_artwork.dart';

/// Compact tonal 2×2 quick-access grid with semantic counts so user playlists
/// remain immediately visible above the fold on the Library tab.
class LibraryQuickAccessGrid extends StatelessWidget {
  const LibraryQuickAccessGrid({
    super.key,
    required this.state,
    required this.onCreatePlaylist,
  });

  final LibraryState state;
  final VoidCallback onCreatePlaylist;

  @override
  Widget build(BuildContext context) {
    final playCount = state.historyEntries.isNotEmpty
        ? state.historyEntries.length
        : state.recentlyPlayed.length;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.gutter),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.sizeOf(context).width >= 680 ? 4 : 2,
          mainAxisExtent: MediaQuery.textScalerOf(
            context,
          ).scale(64).clamp(66.0, 146.0),
          crossAxisSpacing: PrismSpacing.sm + 2,
          mainAxisSpacing: PrismSpacing.sm + 2,
        ),
        delegate: SliverChildListDelegate([
          _CompactLibraryShortcut(
            icon: Icons.favorite_rounded,
            label: 'Liked songs',
            artwork: state.likedSongs.firstOrNull?.thumbnailUrl,
            meta:
                '${state.likedSongs.length} ${state.likedSongs.length == 1 ? 'song' : 'songs'}',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const LikedSongsPage())),
          ),
          _CompactLibraryShortcut(
            icon: Icons.download_done_rounded,
            label: 'Downloads',
            meta: '${state.downloads.length} offline',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const DownloadsPage())),
          ),
          _CompactLibraryShortcut(
            icon: Icons.history_rounded,
            label: 'History',
            artwork: state.recentlyPlayed.firstOrNull?.thumbnailUrl,
            meta: '$playCount ${playCount == 1 ? 'play' : 'plays'}',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RecentlyPlayedPage()),
            ),
          ),
          _CompactLibraryShortcut(
            icon: Icons.bar_chart_rounded,
            label: 'Stats',
            meta: 'This month',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const StatsPage())),
          ),
        ]),
      ),
    );
  }
}

class _CompactLibraryShortcut extends StatelessWidget {
  const _CompactLibraryShortcut({
    this.artwork,
    required this.icon,
    required this.label,
    required this.meta,
    required this.onTap,
  });

  final String? artwork;
  final IconData icon;
  final String label;
  final String meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final spec = context.prismSpec;

    return BouncingTapWidget(
      onTap: () {
        PrismHaptics.selection();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.sm),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.alphaBlend(
                scheme.primary.withValues(alpha: .12),
                scheme.surfaceContainer,
              ),
              scheme.surfaceContainerHigh,
            ],
          ),
          borderRadius: BorderRadius.circular(PrismRadius.md - 2),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: spec.accentSoft,
                borderRadius: BorderRadius.circular(PrismRadius.sm),
              ),
              child: artwork?.isNotEmpty == true
                  ? Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PrismArtwork(url: artwork!, width: 36, height: 36),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: CircleAvatar(
                            radius: 10,
                            backgroundColor: scheme.primary,
                            child: Icon(
                              icon,
                              size: 13,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Icon(icon, size: PrismIconSize.md, color: scheme.primary),
            ),
            const SizedBox(width: PrismSpacing.sm + 2),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: PrismSpacing.xxs),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PrismText.tabular(
                      theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
