import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../domain/entities/song.dart';
import '../../../blocs/player/player_state.dart';
import '../../lyrics/word_synced_lyrics_view.dart';
import '../player_controls_section.dart';
import '../../prism/prism_artwork.dart';
import '../player_slider_widget.dart';
import '../player_queue_sheet.dart';
import '../player_lyrics_sheet.dart';
import '../../../theme/prism_theme.dart';

/// Dedicated Karaoke "Sing" layout with 85% vertical lyric viewport and real-time syllable sweep.
class KaraokePlayerLayout extends StatelessWidget {
  final Song song;
  final PlayerState state;
  final Color? dominantColor;
  final String? lyricsText;
  final VoidCallback onExitKaraoke;

  const KaraokePlayerLayout({
    super.key,
    required this.song,
    required this.state,
    this.dominantColor,
    this.lyricsText,
    required this.onExitKaraoke,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = dominantColor ?? theme.colorScheme.primary;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PrismSpacing.gutter,
            vertical: PrismSpacing.sm,
          ),
          child: Row(
            children: [
              PrismArtwork(url: song.thumbnailUrl, width: 52, height: 52),
              const SizedBox(width: PrismSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      song.title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      song.artist,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Queue',
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const PlayerQueueSheet(),
                ),
                icon: const Icon(Icons.queue_music_rounded),
              ),
              IconButton(
                tooltip: 'Exit Karaoke View',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onExitKaraoke();
                },
                icon: const Icon(Icons.close_fullscreen_rounded),
              ),
            ],
          ),
        ),
        // 80-85% Screen Space Lyrics: use caller-provided raw text when given,
        // otherwise load real multi-provider synced/plain lyrics via PlayerLyricsView.
        Expanded(
          child: (lyricsText != null && lyricsText!.trim().isNotEmpty)
              ? WordSyncedLyricsView(
                  rawLyrics: lyricsText!,
                  dominantColor: accent,
                  isKaraokeMode: true,
                  fontSize: 26.0,
                )
              : PlayerLyricsView(
                  key: ValueKey('karaoke_lyrics_${song.id}'),
                  song: song,
                ),
        ),

        const PlayerSliderWidget(),
        PlayerControlsSection(state: state, showModes: true),
        const SizedBox(height: PrismSpacing.sm),
      ],
    );
  }
}
