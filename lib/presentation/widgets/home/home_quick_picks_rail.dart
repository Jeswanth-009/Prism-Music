import 'package:flutter/material.dart';

import '../../../domain/entities/song.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_artwork.dart';
import '../prism/prism_song_actions.dart';
import '../prism/prism_song_tile.dart';

/// Artwork-led horizontal track rail with direct play and song actions.
class HomeQuickPicksRail extends StatelessWidget {
  const HomeQuickPicksRail({
    super.key,
    required this.songs,
    required this.onSongTap,
    this.activeSongId,
    this.isPlayingPaused = false,
  });

  final List<Song> songs;
  final void Function(Song song, int index) onSongTap;
  final String? activeSongId;
  final bool isPlayingPaused;

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final width = ((MediaQuery.sizeOf(context).width - 56) / 3).clamp(
      88.0,
      156.0,
    );
    final textHeight = MediaQuery.textScalerOf(context).scale(44);
    final artHeight = width * .69;
    return SizedBox(
      height: artHeight + textHeight,
      child: ListView.separated(
        key: const PageStorageKey('home.quick-picks'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.gutter),
        itemCount: songs.length,
        separatorBuilder: (_, __) => const SizedBox(width: PrismSpacing.sm),
        itemBuilder: (context, index) {
          final song = songs[index];
          final active = song.playableId == activeSongId;
          return SizedBox(
            width: width,
            child: InkWell(
              borderRadius: BorderRadius.circular(PrismRadius.md),
              onTap: () => onSongTap(song, index),
              onLongPress: () => showPrismSongActions(context, song),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      PrismArtwork(
                        url: song.thumbnails.best ?? song.thumbnailUrl,
                        width: width,
                        height: artHeight,
                        borderRadius: PrismRadius.md,
                      ),
                      Positioned(
                        bottom: PrismSpacing.sm,
                        right: PrismSpacing.sm,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            color: PrismColors.scrim,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(PrismSpacing.xs),
                            child: Icon(
                              active && !isPlayingPaused
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: PrismColors.onScrim,
                              size: PrismIconSize.md,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PrismSpacing.xs),
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: active ? theme.colorScheme.primary : null,
                    ),
                  ),
                  Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Recent and recommended tracks scroll in short columns with full metadata.
class HomeTrackColumns extends StatelessWidget {
  const HomeTrackColumns({
    super.key,
    required this.songs,
    required this.rows,
    required this.onPlay,
  });
  final List<Song> songs;
  final int rows;
  final ValueChanged<int> onPlay;
  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) return const SizedBox.shrink();
    final count = songs.length.clamp(1, rows);
    final height = 20 + MediaQuery.textScalerOf(context).scale(40);
    return SizedBox(
      height: height * count,
      child: GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.sm),
        scrollDirection: Axis.horizontal,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: count,
          mainAxisExtent:
              (MediaQuery.sizeOf(context).width -
                      (songs.length > rows ? 48 : 16))
                  .clamp(252.0, 380.0),
        ),
        itemCount: songs.length,
        itemBuilder: (context, index) => PrismSongTile(
          song: songs[index],
          artSize: 44,
          onTap: () => onPlay(index),
        ),
      ),
    );
  }
}
