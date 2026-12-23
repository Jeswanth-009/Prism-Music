import 'package:flutter/material.dart';

import '../../../domain/entities/song.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_song_tile.dart';

/// YouTube-Music-inspired horizontally paged 4-row track deck.
///
/// Surfaces up to 12–16 playable songs in a single thumb swipe without
/// bloated cards or wasted vertical height.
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

  static const int _rowsPerColumn = 4;

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) return const SizedBox.shrink();

    final columnCount = (songs.length / _rowsPerColumn).ceil();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final columnWidth = (screenWidth * 0.86).clamp(280.0, 380.0);

    return SizedBox(
      height: _rowsPerColumn * 66.0,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.sm),
        itemCount: columnCount,
        separatorBuilder: (_, __) => const SizedBox(width: PrismSpacing.xs),
        itemBuilder: (context, colIndex) {
          final start = colIndex * _rowsPerColumn;
          final end = (start + _rowsPerColumn).clamp(0, songs.length);
          return SizedBox(
            width: columnWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = start; i < end; i++)
                  PrismSongTile(
                    song: songs[i],
                    artSize: 48,
                    isPlaying: activeSongId != null &&
                        songs[i].playableId == activeSongId,
                    isPlayingPaused: isPlayingPaused,
                    onTap: () => onSongTap(songs[i], i),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
