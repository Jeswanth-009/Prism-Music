import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection.dart';

import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/music_repository.dart';
import '../blocs/library/library.dart';

import '../widgets/player/mini_player.dart';
import '../widgets/prism/collection_stage.dart';
import '../widgets/prism/prism_sheet.dart';
import '../widgets/prism/prism_skeleton.dart';

import '../widgets/prism/prism_states.dart';

/// Detail view for a remote (YouTube/Spotify) playlist discovered via
/// search. Loads full track data through [MusicRepository].
class RemotePlaylistPage extends StatefulWidget {
  const RemotePlaylistPage({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<RemotePlaylistPage> createState() => _RemotePlaylistPageState();
}

class _RemotePlaylistPageState extends State<RemotePlaylistPage> {
  final ScrollController _scrollController = ScrollController();
  List<Song> _songs = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  int _revision = 0;
  int? _total;
  bool _retryPage = false;
  final _pages = <List<Song>>[];
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (maxScroll - currentScroll <= 250) {
      if (!_loading && !_loadingMore && _hasMore && !_retryPage) {
        _loadMore();
      }
    }
  }

  Future<void> _load() async {
    final revision = ++_revision;
    _loadingMore = false;
    _retryPage = false;
    _pages.clear();
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });

    try {
      final result = await getIt<MusicRepository>().getPlaylistDetails(
        widget.playlist.id,
        page: 1,
      );
      if (!mounted || revision != _revision) return;
      result.fold(
        (failure) => setState(() {
          _error = failure.message;
          _loading = false;
        }),
        (playlist) {
          final songs = playlist.songs ?? const <Song>[];
          setState(() {
            _songs = songs;
            _error = songs.isEmpty
                ? 'No tracks could be loaded for this playlist.'
                : null;
            _loading = false;
            _pages.add(songs);
            final total = widget.playlist.trackCount > playlist.trackCount
                ? widget.playlist.trackCount
                : playlist.trackCount;
            _total = total > songs.length ? total : null;
            _hasMore = _total != null || songs.length >= 20;
          });
        },
      );
    } catch (e) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final revision = _revision;
    setState(() {
      _loadingMore = true;
      _retryPage = false;
    });
    try {
      final next = await getIt<MusicRepository>()
          .getPlaylistDetails(widget.playlist.id, page: _page + 1)
          .timeout(const Duration(seconds: 12));
      if (!mounted || revision != _revision) return;
      next.fold((_) => setState(() => _retryPage = true), (page) {
        final incoming = page.songs ?? const <Song>[];
        final nextSongs = appendPlaylistPage(_songs, incoming, _pages);
        setState(() {
          if (nextSongs.length == _songs.length) {
            _retryPage = _total != null && _songs.length < _total!;
            _hasMore = _retryPage;
            return;
          }
          _songs = nextSongs;
          _pages.add(incoming);
          _page++;
          _hasMore = _total == null
              ? incoming.length >= 20
              : _songs.length < _total!;
        });
      });
    } catch (_) {
      if (mounted && revision == _revision) setState(() => _retryPage = true);
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _loadingMore = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      appBar: AppBar(
        title: const Text('Online playlist'),
        actions: [
          if (_songs.isNotEmpty) ...[
            BlocBuilder<LibraryBloc, LibraryState>(
              builder: (context, libState) {
                final isSaved = libState.playlists.any(
                  (p) => p.id == widget.playlist.id,
                );
                return IconButton(
                  tooltip: isSaved ? 'Saved in library' : 'Save to library',
                  icon: Icon(
                    isSaved
                        ? Icons.bookmark_added_rounded
                        : Icons.bookmark_add_outlined,
                  ),
                  onPressed: () {
                    if (isSaved) {
                      context.read<LibraryBloc>().add(
                        DeletePlaylistEvent(widget.playlist.id),
                      );
                      showPrismToast(
                        context,
                        'Removed "${widget.playlist.name}" from library',
                      );
                    } else {
                      final toSave = widget.playlist.copyWith(
                        isUserCreated: true,
                        songs: List.of(_songs),
                        trackCount: _songs.length,
                      );
                      context.read<LibraryBloc>().add(
                        SavePlaylistEvent(toSave),
                      );
                      showPrismToast(
                        context,
                        'Saved "${widget.playlist.name}" to library',
                      );
                    }
                  },
                );
              },
            ),
          ],
        ],
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: PrismListSkeleton(count: 8),
            )
          : _error != null
          ? PrismErrorState(message: _error, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              color: theme.colorScheme.primary,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: CollectionStage(
                      title: widget.playlist.name,
                      label: 'Remote Playlist',
                      subtitle: widget.playlist.author,
                      artwork: widget.playlist.thumbnailUrl,
                      covers: _songs
                          .take(10)
                          .map((s) => s.thumbnailUrl)
                          .toList(),
                      songs: _songs,
                      meta: _total != null
                          ? '${_songs.length} of $_total tracks loaded'
                          : _hasMore
                          ? '${_songs.length} tracks loaded'
                          : trackSummary(_songs),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverList.builder(
                      itemCount: _songs.length,
                      itemBuilder: (_, i) =>
                          CollectionTrack(songs: _songs, index: i),
                    ),
                  ),
                  if (!_loadingMore && _hasMore)
                    SliverToBoxAdapter(
                      child: TextButton(
                        onPressed: _loadMore,
                        child: Text(
                          _retryPage
                              ? 'Could not load more tracks · Retry'
                              : 'Load more tracks',
                        ),
                      ),
                    ),
                  if (_loadingMore)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

/// Suppress repeated provider pages and overlapping boundaries. A set of song
/// IDs would also erase intentional repeats elsewhere in a playlist.
List<Song> appendPlaylistPage(
  List<Song> current,
  List<Song> incoming,
  List<List<Song>> pages,
) {
  if (incoming.isEmpty) return current;
  bool match(List<Song> a, int start, int n) {
    for (var i = 0; i < n; i++) {
      if (a[start + i].playableId != incoming[i].playableId) return false;
    }
    return true;
  }

  if (pages.any((p) => p.length == incoming.length && match(p, 0, p.length))) {
    return current;
  }
  for (
    var overlap = current.length < incoming.length
        ? current.length
        : incoming.length;
    overlap >= 2;
    overlap--
  ) {
    if (match(current, current.length - overlap, overlap)) {
      return [...current, ...incoming.skip(overlap)];
    }
  }
  return [...current, ...incoming];
}
