import 'package:flutter/material.dart';

import '../../../core/services/smart_playlist_service.dart';
import '../../pages/smart_playlist_page.dart';
import '../../theme/prism_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/player/player_bloc.dart';
import '../../blocs/player/player_event.dart';
import '../prism/prism_artwork.dart';

/// Card tile representing a computed dynamic smart playlist.
///
/// The playlist's hue tints a quiet card — loud gradient fills pulled the
/// whole rail off-palette; the hue still identifies the mix.
class SmartPlaylistCard extends StatelessWidget {
  final SmartPlaylist smartPlaylist;

  const SmartPlaylistCard({super.key, required this.smartPlaylist});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hue = smartPlaylist.gradientColors.first;

    final songs = smartPlaylist.songs;
    final covers = songs
        .map((s) => s.thumbnails.best ?? '')
        .where((url) => url.isNotEmpty)
        .toSet()
        .take(4)
        .toList();
    final radius = BorderRadius.circular(PrismRadius.md);
    return Padding(
      padding: const EdgeInsets.only(bottom: PrismSpacing.sm),
      child: Material(
        borderRadius: radius,
        color: theme.colorScheme.surfaceContainer,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [hue.withValues(alpha: .2), Colors.transparent],
            ),
          ),
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SmartPlaylistPage(smartPlaylist: smartPlaylist),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.sm,
                vertical: PrismSpacing.sm,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    height: 62,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (covers.isEmpty)
                          Icon(
                            smartPlaylist.icon,
                            color: theme.colorScheme.primary,
                            size: PrismIconSize.xl,
                          ),
                        if (covers.length == 4)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(PrismRadius.sm),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int row = 0; row < 2; row++)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (int col = 0; col < 2; col++)
                                        PrismArtwork(
                                          url: covers[row * 2 + col],
                                          width: 31,
                                          height: 31,
                                          borderRadius: 0,
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          )
                        else
                          for (int i = covers.length - 1; i >= 0; i--)
                            Positioned(
                              left: i * 9.0 + 3,
                              top: 11 - i * 4.0,
                              child: Transform.rotate(
                                angle: i == 0 ? -.08 : .1,
                                child: PrismArtwork(
                                  url: covers[i],
                                  width: 48,
                                  height: 48,
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(width: PrismSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          smartPlaylist.title,
                          style: theme.textTheme.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          smartPlaylist.subtitle,
                          style: theme.textTheme.bodySmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${songs.length} ${songs.length == 1 ? "track" : "tracks"}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (songs.isNotEmpty)
                    IconButton.filledTonal(
                      tooltip: 'Play ${smartPlaylist.title}',
                      onPressed: () => context.read<PlayerBloc>().add(
                        PlaySongEvent(
                          song: songs.first,
                          queue: songs,
                          queueIndex: 0,
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
