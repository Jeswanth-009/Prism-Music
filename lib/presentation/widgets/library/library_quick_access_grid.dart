import 'package:flutter/material.dart';

import '../../blocs/library/library_state.dart';
import '../../pages/downloads_page.dart';
import '../../pages/liked_songs_page.dart';
import '../../pages/recently_played_page.dart';
import '../../pages/stats_page.dart';
import '../../theme/prism_theme.dart';
import '../common/bouncing_tap_widget.dart';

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
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisExtent: MediaQuery.textScalerOf(
            context,
          ).scale(56).clamp(56.0, 124.0),
          crossAxisSpacing: PrismSpacing.sm + 2,
          mainAxisSpacing: PrismSpacing.sm + 2,
        ),
        delegate: SliverChildListDelegate([
          _CompactLibraryShortcut(
            icon: Icons.favorite_rounded,
            label: 'Liked songs',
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
    required this.icon,
    required this.label,
    required this.meta,
    required this.onTap,
  });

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
        padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.md),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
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
              child: Icon(icon, size: PrismIconSize.md, color: scheme.primary),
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
                    style: theme.textTheme.titleSmall,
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
