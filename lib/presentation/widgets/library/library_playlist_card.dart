import 'package:flutter/material.dart';

import '../../../domain/entities/playlist.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_artwork.dart';
import '../prism/record_landscape.dart';

/// Cover-art grid card for a library playlist.
class LibraryPlaylistCard extends StatelessWidget {
  const LibraryPlaylistCard({
    super.key,
    required this.playlist,
    required this.onTap,
    required this.onPlay,
    required this.onRename,
    required this.onExport,
    required this.onDelete,
  });

  final Playlist playlist;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final VoidCallback onRename;
  final VoidCallback onExport;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PrismRadius.md),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LibraryPlaylistArtwork(playlist: playlist),
                  if (_sourceLabel != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: _badge(
                        context,
                        icon: _sourceLabel!.$2,
                        label: _sourceLabel!.$1,
                      ),
                    ),
                  if (playlist.trackCount > 0)
                    Positioned(
                      right: PrismSpacing.xs,
                      bottom: PrismSpacing.xs,
                      child: Material(
                        color: PrismColors.scrimHeavy,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Play playlist',
                          icon: const Icon(
                            Icons.play_arrow_rounded,
                            color: PrismColors.onScrim,
                          ),
                          onPressed: onPlay,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          playlist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      LibraryCardMenuButton(
                        playlist: playlist,
                        onPlay: onPlay,
                        onRename: onRename,
                        onExport: onExport,
                        onDelete: onDelete,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${playlist.trackCount} songs',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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

  /// (label, icon) for imported playlists, null for user-created ones.
  (String, IconData)? get _sourceLabel {
    if (playlist.spotifyPlaylistId != null) {
      return ('Spotify', Icons.graphic_eq_rounded);
    }
    if (playlist.youtubePlaylistId != null) {
      return ('YouTube', Icons.play_circle_outline_rounded);
    }
    return null;
  }

  Widget _badge(
    BuildContext context, {
    required IconData icon,
    required String label,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: .88),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: theme.colorScheme.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Overflow menu for playlist card actions (play, edit details, export, delete).
class LibraryCardMenuButton extends StatelessWidget {
  const LibraryCardMenuButton({
    super.key,
    required this.playlist,
    required this.onPlay,
    required this.onRename,
    required this.onExport,
    required this.onDelete,
  });

  final Playlist playlist;
  final VoidCallback onPlay;
  final VoidCallback onRename;
  final VoidCallback onExport;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = playlist.trackCount;

    return Theme(
      data: theme.copyWith(splashFactory: NoSplash.splashFactory),
      child: PopupMenuButton<String>(
        tooltip: 'Playlist options',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        icon: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface.withValues(alpha: .88),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.more_vert_rounded,
            size: 15,
            color: theme.colorScheme.onSurface,
          ),
        ),
        onSelected: (val) {
          if (val == 'play') {
            onPlay();
          } else if (val == 'rename') {
            onRename();
          } else if (val == 'export') {
            onExport();
          } else if (val == 'delete') {
            onDelete();
          }
        },
        itemBuilder: (_) => [
          if (count > 0)
            const PopupMenuItem(
              value: 'play',
              child: Row(
                children: [
                  Icon(Icons.play_arrow_rounded, size: 18),
                  SizedBox(width: 12),
                  Text('Play'),
                ],
              ),
            ),
          if (playlist.isUserCreated)
            const PopupMenuItem(
              value: 'rename',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 18),
                  SizedBox(width: 12),
                  Text('Edit details'),
                ],
              ),
            ),
          const PopupMenuItem(
            value: 'export',
            child: Row(
              children: [
                Icon(Icons.ios_share_rounded, size: 18),
                SizedBox(width: 12),
                Text('Export playlist'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline_rounded, size: 18),
                SizedBox(width: 12),
                Text('Delete playlist'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Identical cover selection in the grid and compact list.
class LibraryPlaylistArtwork extends StatelessWidget {
  const LibraryPlaylistArtwork({super.key, required this.playlist});
  final Playlist playlist;
  @override
  Widget build(BuildContext context) {
    final covers = playlist.collageThumbnails;
    final hue = PrismColors
        .dataHues[playlist.name.hashCode.abs() % PrismColors.dataHues.length];
    if (playlist.thumbnailUrl?.isNotEmpty != true) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(PrismRadius.md),
        child: RecordLandscape(seed: playlist.name.hashCode, hue: hue),
      );
    }
    if (covers.length >= 4 && playlist.thumbnailUrl == covers.first) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(PrismRadius.md),
        child: Column(
          children: [
            for (int i = 0; i < 4; i += 2)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int j = i; j < i + 2; j++)
                      Expanded(
                        child: PrismArtwork(url: covers[j], borderRadius: 0),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    return PrismArtwork(
      url: playlist.thumbnailUrl!,
      borderRadius: PrismRadius.md,
    );
  }
}
