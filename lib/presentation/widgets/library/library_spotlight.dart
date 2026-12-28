import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/entities/song.dart';
import '../../blocs/player/player.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_artwork.dart';

/// A playable selection from the user's own collection.
class LibrarySpotlight extends StatelessWidget {
  const LibrarySpotlight({
    super.key,
    required this.recent,
    required this.liked,
    required this.action,
    required this.create,
  });
  final List<Song> recent, liked;
  final Widget action;
  final VoidCallback create;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final queue = recent.isEmpty ? liked : recent;
    final song = queue.firstOrNull;
    final covers = queue
        .map((s) => s.thumbnails.best ?? '')
        .where((url) => url.isNotEmpty)
        .toSet()
        .take(3)
        .toList();
    final compact =
        MediaQuery.sizeOf(context).width < 340 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final surface = theme.scaffoldBackgroundColor;
    final ink = theme.colorScheme.onSurface;
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/discovery/twilight_lake.webp',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  surface.withValues(alpha: .96),
                  surface.withValues(alpha: .76),
                  surface.withValues(alpha: .12),
                ],
                stops: const [0, .4, 1],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  surface,
                  surface.withValues(alpha: 0),
                  surface.withValues(alpha: 0),
                  surface,
                ],
                stops: const [0, .35, .65, 1],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            PrismSpacing.gutter,
            0,
            PrismSpacing.md,
            PrismSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Library',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontFamily: 'serif',
                        ),
                      ),
                    ),
                  ),
                  action,
                ],
              ),
              const SizedBox(height: PrismSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (song != null)
                          Text(
                            recent.isEmpty ? 'FROM YOUR LIKES' : 'PLAY AGAIN',
                            style: PrismText.overline(
                              context,
                            )?.copyWith(color: ink),
                          ),
                        Text(
                          song?.title ?? 'Make a playlist',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            height: 1.12,
                          ),
                        ),
                        if (song != null)
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: ink,
                            ),
                          ),
                        const SizedBox(height: PrismSpacing.xs),
                        FilledButton.icon(
                          onPressed: song == null
                              ? create
                              : () => context.read<PlayerBloc>().add(
                                  PlaySongEvent(
                                    song: song,
                                    queue: queue,
                                    queueIndex: 0,
                                  ),
                                ),
                          icon: Icon(
                            song == null
                                ? Icons.add_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(song == null ? 'Start' : 'Play'),
                        ),
                      ],
                    ),
                  ),
                  if (covers.isNotEmpty)
                    SizedBox(
                      width: compact ? 98 : 146,
                      height: compact ? 94 : 122,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (int i = covers.length - 1; i >= 0; i--)
                            Positioned(
                              left: 6 + i * (compact ? 8.0 : 16.0),
                              child: Transform.rotate(
                                angle: -.105 + i * .17,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      PrismRadius.md,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: PrismColors.ink.withValues(
                                          alpha: .45,
                                        ),
                                        blurRadius: 12,
                                        offset: const Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  child: PrismArtwork(
                                    url: covers[i],
                                    width: compact ? 72 : 102,
                                    height: compact ? 72 : 102,
                                    borderRadius: PrismRadius.md,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
