import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection.dart';
import '../../core/services/curated_playlists.dart';

import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/music_repository.dart';
import '../blocs/library/library.dart';

import '../theme/prism_theme.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/collection_stage.dart';
import '../widgets/prism/prism_sheet.dart';
import '../widgets/prism/prism_skeleton.dart';

import '../widgets/prism/prism_states.dart';

/// Page that displays songs from a curated YouTube playlist.
class CuratedPlaylistPage extends StatefulWidget {
  const CuratedPlaylistPage({super.key, required this.playlist});

  final CuratedPlaylist playlist;

  @override
  State<CuratedPlaylistPage> createState() => _CuratedPlaylistPageState();
}

class _CuratedPlaylistPageState extends State<CuratedPlaylistPage> {
  List<Song> _songs = [];
  bool _isLoading = true;
  bool _isFallback = false;
  String? _error;
  Duration? _totalDuration;

  @override
  void initState() {
    super.initState();
    _loadPlaylist();
  }

  bool _canSuggest = false;
  Future<void> _loadPlaylist() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _canSuggest = false;
    });
    try {
      final result = await getIt<MusicRepository>()
          .getPlaylistDetails(widget.playlist.playlistId)
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      final playlist = result.fold<Playlist?>((_) => null, (p) => p);
      if (playlist != null && playlist.songs?.isNotEmpty == true) {
        setState(() {
          _songs = playlist.songs!;
          _totalDuration = playlist.totalDuration;
          _isLoading = false;
          _isFallback = false;
        });
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _canSuggest = true;
      _error = 'The original playlist is currently unavailable.';
    });
  }

  Future<void> _fallbackSearch() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _canSuggest = false;
      _totalDuration = null;
    });
    try {
      final repo = getIt<MusicRepository>();

      final query = widget.playlist.name;

      final result = await repo.searchSongs(query, limit: 30);

      if (!mounted) return;
      result.fold(
        (failure) => setState(() {
          _error = failure.message;
          _isLoading = false;
        }),
        (songs) {
          // Only show songs when the API found a real playlist worth of
          // them; 1-2 results are probably unrelated.
          if (songs.length < 3) {
            setState(() {
              _error = 'No suggestions available.';
              _isLoading = false;
            });
          } else {
            setState(() {
              _songs = songs;
              _isFallback = true;
              _isLoading = false;
            });
          }
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      appBar: AppBar(
        title: const Text('Curated playlist'),
        actions: [
          if (!_isLoading && _error == null && _songs.isNotEmpty) ...[
            BlocBuilder<LibraryBloc, LibraryState>(
              builder: (context, libState) {
                final playlistId = _isFallback
                    ? 'suggested_${widget.playlist.id}'
                    : 'curated_${widget.playlist.playlistId}';
                final isSaved = libState.playlists.any(
                  (p) => p.id == playlistId,
                );
                return IconButton(
                  tooltip: isSaved ? 'Saved in library' : 'Save to library',
                  icon: Icon(
                    isSaved
                        ? Icons.bookmark_added_rounded
                        : Icons.bookmark_add_outlined,
                  ),
                  onPressed: isSaved
                      ? null
                      : () {
                          final toSave = Playlist(
                            id: playlistId,
                            name: _isFallback
                                ? 'Suggestions for ${widget.playlist.name}'
                                : widget.playlist.name,
                            description: widget.playlist.category,
                            author: 'Prism Discovery',
                            isUserCreated: true,
                            songs: _songs,
                            trackCount: _songs.length,
                            totalDuration: _totalDuration,
                          );
                          context.read<LibraryBloc>().add(
                            SavePlaylistEvent(toSave),
                          );
                          showPrismToast(
                            context,
                            'Saved "${widget.playlist.name}" to library',
                          );
                        },
                );
              },
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: PrismListSkeleton(count: 8),
            )
          : _error != null
          ? ListView(
              children: [
                PrismErrorState(message: _error, onRetry: _loadPlaylist),
                if (_canSuggest)
                  TextButton(
                    onPressed: _fallbackSearch,
                    child: const Text('Explore suggested songs instead'),
                  ),
              ],
            )
          : _songs.isEmpty
          ? const PrismEmptyState(
              icon: Icons.music_note_rounded,
              message: 'No songs found',
            )
          : RefreshIndicator(
              onRefresh: _loadPlaylist,
              color: theme.colorScheme.primary,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: CollectionStage(
                      title: widget.playlist.name,
                      label: _isFallback
                          ? 'Suggested songs'
                          : widget.playlist.category,
                      tint: widget.playlist.gradient.first,
                      songs: _songs,
                      covers: _songs
                          .take(12)
                          .map((s) => s.thumbnailUrl)
                          .toList(),
                      subtitle: _isFallback
                          ? 'Generated suggestions · Official feed unavailable'
                          : null,
                    ),
                  ),
                  if (!_isFallback)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(PrismRadius.md),
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant
                                  .withValues(alpha: 0.3),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.verified_outlined,
                                size: 18,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            widget.playlist.provenance,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        ),
                                        if (widget.playlist.seasonalTag != null)
                                          Container(
                                            margin: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.primary
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              widget.playlist.seasonalTag!,
                                              style: PrismText.overline(context)
                                                  ?.copyWith(
                                                    color: theme
                                                        .colorScheme
                                                        .primary,
                                                  ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.playlist.maintenance,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 32),
                    sliver: SliverList.builder(
                      itemCount: _songs.length,
                      itemBuilder: (_, i) =>
                          CollectionTrack(songs: _songs, index: i),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
