import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../blocs/library/library.dart';
import '../blocs/player/player_bloc.dart';
import '../blocs/player/player_event.dart' hide DownloadSongEvent;
import '../blocs/player/player_state.dart';
import '../theme/prism_theme.dart';
import '../widgets/library/import/playlist_sync_sheet.dart';
import '../widgets/library/cover_maker_sheet.dart';
import '../widgets/player/mini_player.dart';

import '../widgets/playlist/playlist_share_sheet.dart';
import '../../core/services/settings_service.dart';
import '../widgets/prism/prism_artwork.dart';
import '../widgets/prism/collection_stage.dart';
import '../widgets/prism/prism_dialog.dart';
import '../widgets/prism/prism_sheet.dart';
import '../widgets/prism/prism_song_actions.dart';
import '../widgets/prism/prism_song_tile.dart';
import '../widgets/prism/prism_states.dart';

class PlaylistDetailPage extends StatefulWidget {
  const PlaylistDetailPage({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<PlaylistDetailPage> createState() => _PlaylistDetailPageState();
}

class _PlaylistDetailPageState extends State<PlaylistDetailPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Song>? _pending;
  String _order = 'Playlist order';
  final _selected = <int>{};
  bool _selecting = false;
  bool _isReordering = false;
  bool _showSearch = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showRenameDialog(BuildContext context, Playlist playlist) {
    final nameController = TextEditingController(text: playlist.name);
    final descController = TextEditingController(
      text: playlist.description ?? '',
    );
    showPrismDialog(
      context: context,
      title: 'Edit Playlist Details',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Playlist name',
              hintText: 'e.g. Chill Beats',
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHigh,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PrismRadius.lg),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: descController,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Description (optional)',
              hintText: 'Add an optional description',
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHigh,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PrismRadius.lg),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final newName = nameController.text.trim();
            final newDesc = descController.text.trim();
            if (newName.isNotEmpty) {
              context.read<LibraryBloc>().add(
                RenamePlaylistEvent(
                  playlistId: playlist.id,
                  name: newName,
                  description: newDesc.isEmpty ? null : newDesc,
                ),
              );
              Navigator.of(context).pop();
            }
          },
          child: const Text('Save'),
        ),
      ],
    ).whenComplete(() {
      nameController.dispose();
      descController.dispose();
    });
  }

  void _confirmDelete(BuildContext context, Playlist playlist) {
    showPrismConfirmDialog(
      context: context,
      title: 'Delete "${playlist.name}"?',
      message:
          'This cannot be undone. All songs will be removed from this playlist.',
      confirmLabel: 'Delete playlist',
      isDestructive: true,
      onConfirm: () {
        context.read<LibraryBloc>().add(DeletePlaylistEvent(playlist.id));
      },
    );
  }

  void _refreshFromSource(BuildContext context, Playlist playlist) {
    PlaylistSyncSheet.show(context, playlist);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LibraryBloc, LibraryState>(
      listenWhen: (previous, current) {
        final before = previous.playlists
            .where((p) => p.id == widget.playlist.id)
            .firstOrNull;
        final after = current.playlists
            .where((p) => p.id == widget.playlist.id)
            .firstOrNull;
        return before != null && after == null ||
            !listEquals(before?.songs, after?.songs);
      },
      listener: (context, state) {
        if (!state.playlists.any((p) => p.id == widget.playlist.id)) {
          Navigator.of(context).maybePop();
        } else if (_selecting) {
          setState(() {
            _selecting = false;
            _selected.clear();
          });
          showPrismToast(context, 'Playlist changed. Select tracks again.');
        }
      },
      builder: (context, libraryState) {
        final current =
            libraryState.playlists
                .where((p) => p.id == widget.playlist.id)
                .firstOrNull ??
            widget.playlist;
        final isPinned =
            SettingsService.instance.isPlaylistPinned(current.id) ||
            current.isPinned;

        final songs = _pending ?? current.songs ?? const <Song>[];
        final query = _searchCtrl.text.trim().toLowerCase();
        final indices = songs
            .asMap()
            .keys
            .where(
              (i) =>
                  songs[i].title.toLowerCase().contains(query) ||
                  songs[i].artist.toLowerCase().contains(query),
            )
            .toList();
        if (_order != 'Playlist order') {
          String key(Song s) => switch (_order) {
            'Artist' => s.artist,
            'Duration' => s.duration.inMilliseconds.toString().padLeft(12, '0'),
            _ => s.title,
          };
          indices.sort((a, b) {
            final diff = key(
              songs[a],
            ).toLowerCase().compareTo(key(songs[b]).toLowerCase());
            return diff == 0 ? a.compareTo(b) : diff;
          });
        }
        final displaySongs = [for (final i in indices) songs[i]];
        return Scaffold(
          bottomNavigationBar: const PrismPersistentMiniPlayer(),
          appBar: _selecting
              ? AppBar(
                  leading: IconButton(
                    tooltip: 'Cancel selection',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _selecting = false;
                      _selected.clear();
                    }),
                  ),
                  title: Text('${_selected.length} selected'),
                  actions: [
                    IconButton(
                      tooltip: 'Select all',
                      icon: const Icon(Icons.select_all_rounded),
                      onPressed: () => setState(
                        () => _selected.addAll(displaySongs.asMap().keys),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Download selected',
                      icon: const Icon(Icons.download_rounded),
                      onPressed: _selected.isEmpty
                          ? null
                          : () {
                              for (final i in _selected.where(
                                (i) => i < displaySongs.length,
                              )) {
                                context.read<LibraryBloc>().add(
                                  DownloadSongEvent(displaySongs[i]),
                                );
                              }
                              setState(() {
                                _selecting = false;
                                _selected.clear();
                              });
                            },
                    ),
                    if (current.isUserCreated)
                      IconButton(
                        tooltip: 'Remove selected',
                        icon: const Icon(Icons.delete_rounded),
                        onPressed: _selected.isEmpty
                            ? null
                            : () async {
                                final chosen = _selected
                                    .where((i) => i < displaySongs.length)
                                    .map((i) => indices[i])
                                    .toList();
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: Text(
                                      'Remove ${chosen.length} tracks?',
                                    ),
                                    content: Text(current.name),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('Remove'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true || !context.mounted) return;
                                final latest = context
                                    .read<LibraryBloc>()
                                    .state
                                    .playlists
                                    .where((pl) => pl.id == current.id)
                                    .firstOrNull;
                                if (latest == null || !listEquals(latest.songs,current.songs)) {
                                  showPrismToast(
                                    context,
                                    'Playlist changed. Select tracks again.',
                                  );
                                  setState(() {
                                    _selecting = false;
                                    _selected.clear();
                                  });
                                  return;
                                }
                                final kept = List<Song>.of(current.songs ?? []);
                                for (final i
                                    in (chosen
                                      ..sort((a, b) => b.compareTo(a)))) {
                                  kept.removeAt(i);
                                }
                                context.read<LibraryBloc>().add(
                                  SyncPlaylistSongsEvent(
                                    playlistId: current.id,
                                    songs: kept,
                                  ),
                                );
                                setState(() {
                                  _selecting = false;
                                  _selected.clear();
                                });
                              },
                      ),
                  ],
                )
              : AppBar(
                  leading: IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  actions: [
                    if (songs.isNotEmpty)
                      IconButton(
                        tooltip: _showSearch
                            ? 'Close search'
                            : 'Search in playlist',
                        icon: Icon(
                          _showSearch
                              ? Icons.close_rounded
                              : Icons.search_rounded,
                        ),
                        onPressed: () {
                          setState(() {
                            _showSearch = !_showSearch;
                            if (!_showSearch) _searchCtrl.clear();
                          });
                        },
                      ),
                    IconButton(
                      tooltip: isPinned ? 'Unpin from Home' : 'Pin to Home',
                      icon: Icon(
                        isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        color: isPinned
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                      onPressed: () {
                        final willPin = !isPinned;
                        context.read<LibraryBloc>().add(
                          TogglePinPlaylistEvent(current.id),
                        );
                        showPrismToast(
                          context,
                          willPin
                              ? 'Pinned to Home feed'
                              : 'Unpinned from Home feed',
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Share playlist',
                      icon: const Icon(Icons.share_rounded),
                      onPressed: () =>
                          PlaylistShareSheet.show(context, current),
                    ),
                    if (current.spotifyPlaylistId != null ||
                        current.youtubePlaylistId != null ||
                        current.appleMusicPlaylistId != null)
                      IconButton(
                        tooltip: 'Refresh from source',
                        icon: const Icon(Icons.sync_rounded),
                        onPressed: () => _refreshFromSource(context, current),
                      ),
                    if (current.isUserCreated &&
                        songs.length > 1 &&
                        MediaQuery.sizeOf(context).width >= 370)
                      IconButton(
                        tooltip: _isReordering
                            ? 'Done reordering'
                            : 'Reorder songs',
                        icon: Icon(
                          _isReordering
                              ? Icons.check_rounded
                              : Icons.reorder_rounded,
                        ),
                        onPressed: () {
                          setState(() {
                            _isReordering = !_isReordering;
                            _order = 'Playlist order';
                          });
                        },
                      ),
                    PopupMenuButton<String>(
                      tooltip: 'Playlist options',
                      icon: const Icon(Icons.more_vert_rounded),
                      onSelected: (val) {
                        if (val == 'cover') {
                          CoverMakerSheet.show(context, current);
                        } else if (val == 'reorder') {
                          setState(() {
                            _isReordering = !_isReordering;
                            _order = 'Playlist order';
                          });
                        } else if (val == 'select') {
                          setState(() {
                            _selected.clear();
                            _selecting = true;
                          });
                        } else if (val == 'sort') {
                          showPrismSheet(
                            context: context,
                            builder: (ctx) => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final order in [
                                  'Playlist order',
                                  'Title',
                                  'Artist',
                                  'Duration',
                                ])
                                  ListTile(
                                    title: Text(order),
                                    trailing: order == _order
                                        ? const Icon(Icons.check_rounded)
                                        : null,
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      setState(() => _order = order);
                                    },
                                  ),
                              ],
                            ),
                          );
                        } else if (val == 'share' || val == 'export') {
                          PlaylistShareSheet.show(context, current);
                        } else if (val == 'rename') {
                          _showRenameDialog(context, current);
                        } else if (val == 'delete') {
                          _confirmDelete(context, current);
                        } else if (val == 'refresh') {
                          _refreshFromSource(context, current);
                        }
                      },
                      itemBuilder: (_) => [
                        if (current.isUserCreated)
                          const PopupMenuItem(
                            value: 'cover',
                            child: Text('Edit cover'),
                          ),
                        if (displaySongs.isNotEmpty && !_isReordering && _pending == null)
                          const PopupMenuItem(
                            value: 'select',
                            child: Text('Select tracks'),
                          ),
                        if (songs.length > 1)
                          const PopupMenuItem(
                            value: 'sort',
                            child: Text('Sort tracks'),
                          ),
                        if (current.isUserCreated &&
                            songs.length > 1 &&
                            MediaQuery.sizeOf(context).width < 370)
                          PopupMenuItem(
                            value: 'reorder',
                            child: Text(
                              _isReordering
                                  ? 'Done reordering'
                                  : 'Reorder songs',
                            ),
                          ),
                        if (songs.isNotEmpty)
                          const PopupMenuItem(
                            value: 'share',
                            child: Row(
                              children: [
                                Icon(Icons.share_rounded, size: 18),
                                SizedBox(width: 12),
                                Text('Share & Export'),
                              ],
                            ),
                          ),
                        if (current.spotifyPlaylistId != null ||
                            current.youtubePlaylistId != null ||
                            current.appleMusicPlaylistId != null)
                          const PopupMenuItem(
                            value: 'refresh',
                            child: Row(
                              children: [
                                Icon(Icons.sync_rounded, size: 18),
                                SizedBox(width: 12),
                                Text('Refresh from source'),
                              ],
                            ),
                          ),
                        if (current.isUserCreated)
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
                        if (current.isUserCreated)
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
                  ],
                ),
          body: _isReordering
              ? _buildReorderList(context, current, songs)
              : _buildPlaylistView(context, current, displaySongs, indices),
        );
      },
    );
  }

  Widget _buildReorderList(
    BuildContext context,
    Playlist playlist,
    List<Song> songs,
  ) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: theme.colorScheme.surfaceContainerHigh,
          child: Text(
            'Drag songs to change playlist order',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 32),
            itemCount: songs.length,
            onReorder: (oldIndex, newIndex) {
              if (oldIndex < newIndex) newIndex -= 1;
              context.read<LibraryBloc>().add(
                ReorderPlaylistSongsEvent(
                  playlistId: playlist.id,
                  oldIndex: oldIndex,
                  newIndex: newIndex,
                ),
              );
            },
            itemBuilder: (context, index) {
              final song = songs[index];
              return ListTile(
                key: ValueKey('reorder_${song.id}_$index'),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(PrismRadius.xs),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: PrismArtwork(url: song.thumbnailUrl),
                  ),
                ),
                title: Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.drag_handle_rounded),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistView(
    BuildContext context,
    Playlist playlist,
    List<Song> displaySongs,
    List<int> indices,
  ) {
    final theme = Theme.of(context);
    final allSongs = playlist.songs ?? const [];

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CollectionStage(
                title: playlist.name,
                label: playlist.appleMusicPlaylistId != null
                    ? 'Apple Music Import'
                    : playlist.spotifyPlaylistId != null
                    ? 'Spotify Import'
                    : playlist.youtubePlaylistId != null
                    ? 'YouTube Import'
                    : playlist.id.startsWith('album_')
                    ? 'Saved album'
                    : playlist.isUserCreated
                    ? 'Playlist'
                    : 'Featured',
                subtitle: [
                  playlist.author,
                  playlist.description,
                ].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                artwork: playlist.thumbnailUrl,
                covers: playlist.customCoverUrl == null
                    ? playlist.collageThumbnails
                    : const [],
                songs: displaySongs,
                meta: trackSummary(displaySongs),
              ),
              if (_showSearch && !_selecting)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Filter tracks by title or artist…',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: theme.colorScheme.surfaceContainerHigh
                              .withValues(alpha: 0.5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(PrismRadius.lg),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      if (_searchCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'Showing ${displaySongs.length} of ${allSongs.length} tracks',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (allSongs.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: PrismEmptyState(
              icon: Icons.queue_music_rounded,
              message: 'This playlist has no available songs yet.',
            ),
          )
        else if (displaySongs.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: PrismEmptyState(
              icon: Icons.search_off_rounded,
              message: 'No matching songs found',
              hint: 'Try a different filter term.',
              actionLabel: 'Clear filter',
              onAction: () => setState(() => _searchCtrl.clear()),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 32),
            sliver: SliverList.builder(
              itemCount: displaySongs.length,
              itemBuilder: (context, index) {
                final song = displaySongs[index];
                if (_selecting) {
                  return CheckboxListTile(
                    value: _selected.contains(index),
                    title: Text(song.title),
                    subtitle: Text(song.artist),
                    onChanged: (checked) => setState(() {
                      if (checked == true) {
                        _selected.add(index);
                      } else {
                        _selected.remove(index);
                      }
                    }),
                  );
                }
                final tile = BlocBuilder<PlayerBloc, PlayerState>(
                  buildWhen: (prev, curr) =>
                      (prev.currentSong?.id == song.id) !=
                          (curr.currentSong?.id == song.id) ||
                      (prev.isPlaying != curr.isPlaying &&
                          curr.currentSong?.id == song.id),
                  builder: (context, playerState) => PrismSongTile(
                    song: song,
                    isPlaying: playerState.currentSong?.id == song.id,
                    isPlayingPaused: !playerState.isPlaying,
                    onTap: () => _play(context, displaySongs, index),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (playlist.isUserCreated)
                          IconButton(
                            tooltip: 'Remove from playlist',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: _pending != null
                                ? null
                                : () => _remove(playlist, indices[index]),
                          ),
                        IconButton(
                          icon: const Icon(Icons.more_vert_rounded, size: 18),
                          tooltip: 'More options for ${song.title}',
                          onPressed: () => showPrismSongActions(context, song),
                        ),
                      ],
                    ),
                  ),
                );

                if (playlist.isUserCreated) {
                  return Dismissible(
                    key: ValueKey('dismiss_${song.id}_$index'),
                    direction: _pending == null
                        ? DismissDirection.endToStart
                        : DismissDirection.none,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      color: theme.colorScheme.errorContainer,
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                    onDismissed: (_) => _remove(playlist, indices[index]),
                    child: tile,
                  );
                }

                return tile;
              },
            ),
          ),
      ],
    );
  }

  void _play(BuildContext context, List<Song> queue, int index) {
    if (queue.isEmpty) return;
    context.read<PlayerBloc>().add(
      PlaySongEvent(song: queue[index], queue: queue, queueIndex: index),
    );
  }

  void _remove(Playlist playlist, int index) {
    if (_pending != null) return;
    final bloc = context.read<LibraryBloc>();
    final kept = List<Song>.of(playlist.songs!);
    final removed = kept.removeAt(index);
    setState(() => _pending = kept);
    bloc.add(
      SyncPlaylistSongsEvent(
        playlistId: playlist.id,
        songs: kept,
        onDone: (error) {
          if (!mounted) return;
          setState(() => _pending = null);
          if (error != null) {
            showPrismToast(context, error);
            return;
          }
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text('Removed "${removed.title}"'),
                action: SnackBarAction(
                  label: 'Undo',
                  onPressed: () {
                    if (!mounted) return;
                    final latest = bloc.state.playlists
                        .where((p) => p.id == playlist.id)
                        .firstOrNull;
                    if (!listEquals(latest?.songs, kept) || _pending != null) {
                      showPrismToast(
                        context,
                        'Playlist changed. Cannot undo safely.',
                      );
                      return;
                    }
                    bloc.add(
                      SyncPlaylistSongsEvent(
                        playlistId: playlist.id,
                        songs: [...kept]..insert(index, removed),
                      ),
                    );
                  },
                ),
              ),
            );
        },
      ),
    );
  }
}
