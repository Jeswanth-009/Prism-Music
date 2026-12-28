import '../../prism/prism_artwork.dart';
import 'package:flutter/material.dart';
import '../../../../domain/entities/song.dart';
import '../../../blocs/player/player_state.dart';
import '../player_action_bar.dart';
import '../player_controls_section.dart';
import '../player_lyrics_sheet.dart';
import '../player_metadata_row.dart';
import '../waveform_scrubber.dart';

/// Full-bleed player layout displaying edge-to-edge album artwork with gradient scrim
/// and full lyrics toggle parity.
class FullBleedPlayerLayout extends StatelessWidget {
  final Song song;
  final PlayerState state;
  final Color? dominantColor;
  final bool showLyrics;
  final VoidCallback onToggleLyrics;
  final ValueChanged<String> onArtistTap;
  final VoidCallback onProvenanceTap;

  const FullBleedPlayerLayout({
    super.key,
    required this.song,
    required this.state,
    this.dominantColor,
    required this.showLyrics,
    required this.onToggleLyrics,
    required this.onArtistTap,
    required this.onProvenanceTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = dominantColor ?? theme.colorScheme.primary;

    return Stack(
      children: [
        // Background Artwork
        Positioned.fill(
          child: PrismArtwork(url: song.thumbnailUrl, borderRadius: 0),
        ),
        // Gradient Scrim
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  theme.scaffoldBackgroundColor.withValues(
                    alpha: showLyrics ? .84 : .04,
                  ),
                  theme.scaffoldBackgroundColor.withValues(
                    alpha: showLyrics ? .9 : .14,
                  ),
                  theme.scaffoldBackgroundColor.withValues(alpha: .96),
                  theme.scaffoldBackgroundColor,
                ],
                stops: const [0.0, 0.35, 0.7, 1.0],
              ),
            ),
          ),
        ),

        Positioned.fill(
          child: SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 12.0,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (showLyrics)
                    Expanded(
                      child: PlayerLyricsView(
                        key: ValueKey('full_bleed_lyrics_${song.id}'),
                        song: song,
                      ),
                    )
                  else
                    const Spacer(),
                  PlayerMetadataRow(
                    editorial: true,
                    song: song,
                    streamInfo: state.currentStreamInfo,
                    onArtistTap: onArtistTap,
                    onProvenanceTap: onProvenanceTap,
                  ),
                  const SizedBox(height: 16),
                  WaveformScrubber(dominantColor: accent),
                  const SizedBox(height: 12),
                  PlayerControlsSection(state: state),
                  const SizedBox(height: 8),
                  PlayerActionBar(
                    song: song,
                    state: state,
                    showLyrics: showLyrics,
                    onToggleLyrics: onToggleLyrics,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
