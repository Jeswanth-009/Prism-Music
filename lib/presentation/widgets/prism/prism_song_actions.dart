import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/di/injection.dart';
import '../../../core/utils/media_share_helper.dart';
import '../../../domain/entities/song.dart';
import '../../../domain/entities/album.dart';
import '../../../domain/repositories/music_repository.dart';
import '../../pages/artist_page.dart';
import '../../pages/album_page.dart';
import '../../../domain/repositories/library_repository.dart';
import '../../blocs/library/library.dart';
import '../../blocs/player/player.dart' hide DownloadSongEvent;
import '../../theme/prism_theme.dart';
import '../dialogs/media_share_modal.dart';
import 'prism_sheet.dart';
import 'prism_artwork.dart';

/// Standard context menu for a song: play next, queue, playlists, like,
/// download, share. Opened by long-pressing any [PrismSongTile] or via the
/// player's options menu.
Future<void> showPrismSongActions(BuildContext context, Song song) {
  return showPrismSheet(
    context: context,
    builder: (sheetContext) => _SongActionsSheet(song: song),
  );
}

/// Playlist chooser for [showPrismSongActions] — exposed separately so the
/// player's own menu can link straight to it.
Future<void> showPrismPlaylistPicker(BuildContext context, Song song) {
  return showPrismSheet(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _PlaylistPickerSheet(song: song),
  );
}

class _SongActionsSheet extends StatelessWidget {
  const _SongActionsSheet({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: BlocBuilder<LibraryBloc, LibraryState>(
        builder: (context, library) {
          final isLiked = library.isSongLiked(song.id);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                child: Row(
                  children: [
                    PrismArtwork(
                      url: song.thumbnailUrl,
                      width: 56,
                      height: 56,
                      borderRadius: PrismRadius.sm,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.share_rounded, size: 20),
                      tooltip: 'Share Card',
                      onPressed: () {
                        Navigator.pop(context);
                        showMediaShareModal(context, song);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // 4-Pill Colored Transport Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildTransportPill(
                      context: context,
                      icon: Icons.play_arrow_rounded,
                      label: 'Play',
                      color: PrismColors.dataOrange,
                      onTap: () {
                        Navigator.pop(context);
                        context.read<PlayerBloc>().add(
                          PlaySongEvent(song: song, queue: [song]),
                        );
                      },
                    ),
                    _buildTransportPill(
                      context: context,
                      icon: Icons.shuffle_rounded,
                      label: 'Shuffle',
                      color: PrismColors.dataAmber,
                      onTap: () {
                        Navigator.pop(context);
                        context.read<PlayerBloc>().add(
                          PlaySongEvent(song: song, queue: [song]),
                        );
                      },
                    ),
                    _buildTransportPill(
                      context: context,
                      icon: Icons.low_priority_rounded,
                      label: 'Play Next',
                      color: PrismColors.dataTeal,
                      onTap: () {
                        Navigator.pop(context);
                        context.read<PlayerBloc>().add(
                          AddToQueueEvent(song: song, playNext: true),
                        );
                        showPrismToast(context, 'Playing next');
                      },
                    ),
                    _buildTransportPill(
                      context: context,
                      icon: Icons.queue_music_rounded,
                      label: 'Add Queue',
                      color: PrismColors.dataViolet,
                      onTap: () {
                        Navigator.pop(context);
                        context.read<PlayerBloc>().add(
                          AddToQueueEvent(song: song),
                        );
                        showPrismToast(context, 'Added to queue');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, indent: 16, endIndent: 16),
              const SizedBox(height: 4),
              RecordingLinks(song: song),
              PrismSheetAction(
                icon: Icons.radio_rounded,
                label: 'Start song radio',
                onTap: () {
                  Navigator.pop(context);
                  context.read<PlayerBloc>().add(StartSongRadioEvent(song));
                  showPrismToast(context, 'Starting radio for "${song.title}"');
                },
              ),
              PrismSheetAction(
                icon: Icons.playlist_add_rounded,
                label: 'Save as radio playlist',
                onTap: () {
                  Navigator.pop(context);
                  context.read<LibraryBloc>().add(
                    CreateSongRadioPlaylistEvent(
                      song,
                      onCreated: (name) =>
                          showPrismToast(context, 'Created playlist "$name"'),
                    ),
                  );
                },
              ),
              PrismSheetAction(
                icon: Icons.playlist_add_rounded,
                label: 'Add to playlist',
                onTap: () {
                  Navigator.pop(context);
                  showPrismPlaylistPicker(context, song);
                },
              ),
              PrismSheetAction(
                icon: isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_outline_rounded,
                label: isLiked ? 'Remove from liked' : 'Add to liked songs',
                onTap: () {
                  Navigator.pop(context);
                  context.read<LibraryBloc>().add(ToggleLikeSongEvent(song));
                },
              ),
              PrismSheetAction(
                icon: Icons.download_rounded,
                label: 'Download',
                onTap: () {
                  Navigator.pop(context);
                  context.read<LibraryBloc>().add(DownloadSongEvent(song));
                  showPrismToast(context, 'Downloading "${song.title}"…');
                },
              ),
              PrismSheetAction(
                icon: Icons.share_rounded,
                label: 'Share song & card',
                onTap: () {
                  Navigator.pop(context);
                  showMediaShareModal(context, song);
                },
              ),
              const SizedBox(height: 6),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTransportPill({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistPickerSheet extends StatelessWidget {
  const _PlaylistPickerSheet({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: BlocBuilder<LibraryBloc, LibraryState>(
        builder: (context, state) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Add to playlist',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (state.playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                child: Text(
                  'You have no playlists yet — create one below.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: state.playlists.length,
                  itemBuilder: (context, index) {
                    final playlist = state.playlists[index];
                    return ListTile(
                      leading: const Icon(Icons.queue_music_rounded),
                      title: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('${playlist.trackCount} songs'),
                      onTap: () {
                        Navigator.pop(context);
                        context.read<LibraryBloc>().add(
                          AddToPlaylistEvent(
                            playlistId: playlist.id,
                            song: song,
                          ),
                        );
                        showPrismToast(context, 'Added to ${playlist.name}');
                      },
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
              child: OutlinedButton.icon(
                onPressed: () => _createAndAdd(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('New playlist'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createAndAdd(BuildContext context) async {
    final controller = TextEditingController();
    final String? name;
    try {
      name = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('New playlist'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Playlist name',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (value) =>
                Navigator.of(dialogContext).pop(value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Create'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }

    if (name == null || name.isEmpty || !context.mounted) return;

    // Create via the repository so we get the new playlist's id back and
    // can add the song in the same breath; then refresh the bloc.
    final result = await getIt<LibraryRepository>().createPlaylist(
      name,
      description: null,
    );
    if (!context.mounted) return;
    result.fold(
      (failure) => showPrismToast(context, 'Could not create playlist'),
      (playlist) {
        context.read<LibraryBloc>().add(const LoadLibraryEvent());
        context.read<LibraryBloc>().add(
          AddToPlaylistEvent(playlistId: playlist.id, song: song),
        );
        Navigator.pop(context);
        showPrismToast(context, 'Added to $name');
      },
    );
  }
}

/// Share helper kept out of the widget tree for reuse.
abstract final class ShareSong {
  /// Shares a song with reliable URL verification and rich metadata formatting.
  static void shareSong(Song song) {
    Share.share(MediaShareHelper.formatShareableSongText(song));
  }

  /// Legacy helper for raw text/URL sharing.
  static void share(String title, String artist, String url) {
    Share.share('$title - $artist\n$url');
  }
}

/// Use the current sheet's navigator before closing it. Never pass a foreign
/// catalog identifier to YouTube Music's album endpoint.
class RecordingLinks extends StatelessWidget {
  const RecordingLinks({super.key, required this.song});
  final Song song;
  @override
  Widget build(BuildContext context) {
    final album = song.album?.trim() ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final credit
            in (song.artists.isNotEmpty ? song.artists : [song.artist])
                .toSet()
                .where((s) => s.trim().isNotEmpty && s != 'Unknown Artist'))
          PrismSheetAction(
            icon: Icons.person_rounded,
            label: 'View artist',
            subtitle: credit,
            onTap: () {
              final nav = Navigator.of(context);
              nav.pop();
              nav.push(
                MaterialPageRoute(
                  builder: (_) => ArtistPage(artistName: credit),
                ),
              );
            },
          ),
        if (album.isNotEmpty && album != 'Unknown Album')
          PrismSheetAction(
            icon: Icons.album_rounded,
            label: 'View album',
            subtitle: album,
            onTap: () async {
              final nav = Navigator.of(context);
              final target = await resolveRecordingAlbum(
                getIt<MusicRepository>(),
                song,
              );
              if (!context.mounted ||
                  ModalRoute.of(context)?.isCurrent != true) {
                return;
              }
              final release = target;
              if (release == null) {
                showPrismToast(context, 'This album could not be verified.');
                return;
              }
              nav.pop();
              await nav.push(
                MaterialPageRoute(builder: (_) => AlbumPage(album: release)),
              );
            },
          ),
      ],
    );
  }
}

/// Album artists and performing artists often differ on soundtracks.
Future<Album?> resolveRecordingAlbum(MusicRepository repo, Song song) async {
  final title = song.album?.trim() ?? '';
  if (title.isEmpty) return null;
  final id = song.albumId ?? '';
  if (id.startsWith('MPRE') || id.startsWith('OLAK') || id.startsWith('VLPL')) {
    return Album(
      id: id,
      title: title,
      artist: song.artist,
      thumbnails: song.thumbnails,
    );
  }
  Future<Album?> details(String key) async {
    try {
      final result = await repo
          .getAlbumDetails(key)
          .timeout(const Duration(seconds: 5));
      return result.fold((_) => null, (album) => album);
    } catch (_) {
      return null;
    }
  }

  String normalized(String value) =>
      value.trim().toLowerCase().split(RegExp(r'\s*\(from\s')).first;
  if (id.startsWith('jiosaavn:') ||
      (song.source == MusicSource.jiosaavn && RegExp(r'^\d+$').hasMatch(id))) {
    final native = await details(
      id.startsWith('jiosaavn:') ? id : 'jiosaavn:$id',
    );
    if (native != null && normalized(native.title) == normalized(title)) {
      return native;
    }
  }
  try {
    final result = await repo
        .searchAlbums(title, limit: 12)
        .timeout(const Duration(seconds: 6));
    final candidates = result.fold<List<Album>>(
      (_) => [],
      (items) =>
          items.where((a) => normalized(a.title) == normalized(title)).toList(),
    );
    for (final a in candidates) {
      if (matchesArtist(song.artist, a.artist) ||
          (song.thumbnailUrl.isNotEmpty && a.thumbnailUrl == song.thumbnailUrl)) {
        return a;
      }
    }
    for (final a in candidates.take(2)) {
      final full = (a.songs?.isNotEmpty ?? false) ? a : await details(a.id);
      if (full?.songs?.any(
            (track) =>
                track.playableId == song.playableId ||
                normalized(track.title) == normalized(song.title),
          ) ??
          false) {
        return a.copyWith(songs: full!.songs, trackCount: full.songs!.length);
      }
    }
  } catch (_) {}
  return null;
}
