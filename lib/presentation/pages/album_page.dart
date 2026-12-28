import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection.dart';
import '../../domain/entities/album.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/music_repository.dart';
import '../blocs/library/library.dart';

import '../theme/prism_theme.dart';
import 'package:share_plus/share_plus.dart';
import '../../domain/entities/playlist.dart';
import 'artist_page.dart';
import '../widgets/prism/collection_stage.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/prism_sheet.dart';
import '../widgets/prism/prism_skeleton.dart';
import '../widgets/prism/prism_artwork.dart';
import '../widgets/prism/prism_states.dart';

/// Album & Single detail page with hero artwork backdrop, dual transport pills,
/// library capsule toggle, and tracklist matching official streaming designs.
class AlbumPage extends StatefulWidget {
  const AlbumPage({super.key, required this.album});

  final Album album;

  @override
  State<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<AlbumPage> {
  late Album _album;
  bool _loading = false;
  String? _error;
  List<Album> _moreAlbums = const [];

  @override
  void initState() {
    super.initState();
    _album = _linkTracks(widget.album);
    if (_needsLoad) {
      _load();
    } else {
      _loadMoreByArtist();
    }
  }

  Album _linkTracks(Album release) {
    final id = release.id.isEmpty ? release.youtubePlaylistId : release.id;
    return release.copyWith(
      songs: release.songs
          ?.map(
            (song) => song.copyWith(
              album: release.title.isEmpty ? song.album : release.title,
              albumId: id == null || id.isEmpty ? song.albumId : id,
              artist: song.artist.isEmpty || song.artist == 'Unknown Artist'
                  ? release.artist
                  : song.artist,
              thumbnails: song.thumbnailUrl.isEmpty
                  ? release.thumbnails
                  : song.thumbnails,
            ),
          )
          .toList(),
    );
  }

  bool get _needsLoad =>
      _album.songs == null ||
      _album.songs!.isEmpty ||
      _album.songs!.length < (_album.trackCount ?? 1);

  Future<void> _load() async {
    final albumIdToFetch = _album.id.isNotEmpty
        ? _album.id
        : (_album.youtubePlaylistId ?? '');
    if (!_needsLoad) return;
    if (albumIdToFetch.isEmpty) {
      _error = 'This release has no catalog identifier.';
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    final repo = getIt<MusicRepository>();
    try {
      var result = await repo.getAlbumDetails(albumIdToFetch);
      if (result.isLeft() &&
          _album.youtubePlaylistId != null &&
          _album.youtubePlaylistId!.isNotEmpty &&
          _album.youtubePlaylistId != albumIdToFetch) {
        result = await repo.getAlbumDetails(_album.youtubePlaylistId!);
      }
      if (!mounted) return;
      result.fold(
        (failure) => setState(() {
          _error = failure.message;
          _loading = false;
        }),
        (album) {
          setState(() {
            _album = _linkTracks(
              _album.copyWith(
                title: _album.title.isNotEmpty ? _album.title : album.title,
                artist:
                    _album.artist.isNotEmpty &&
                        _album.artist != 'Unknown Artist'
                    ? _album.artist
                    : album.artist,
                thumbnails: _album.thumbnails.best?.isNotEmpty == true
                    ? _album.thumbnails
                    : album.thumbnails,
                songs: album.songs,
                description: album.description,
                artists: album.artists.isEmpty ? _album.artists : album.artists,
                type: album.type,
                trackCount: album.trackCount ?? _album.trackCount,
                youtubePlaylistId:
                    album.youtubePlaylistId ?? _album.youtubePlaylistId,
                year: _album.year ?? album.year,
              ),
            );
            _loading = false;
          });
          _loadMoreByArtist();
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not load album tracks.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMoreByArtist() async {
    if (_album.artist.isEmpty || _album.artist == 'Unknown Artist') return;
    try {
      final repo = getIt<MusicRepository>();
      final res = await repo.searchAlbums(_album.artist, limit: 6);
      if (!mounted) return;
      res.fold((_) {}, (albums) {
        setState(() {
          _moreAlbums = albums
              .where(
                (a) =>
                    a.id != _album.id && matchesArtist(_album.artist, a.artist),
              )
              .take(5)
              .toList();
        });
      });
    } catch (_) {}
  }

  List<Song> get _songs => _album.songs ?? const [];

  String get _key =>
      'album_${_album.id.isEmpty ? _album.youtubePlaylistId : _album.id}';
  void _share() {
    final id = _album.youtubePlaylistId;
    final uri = id != null && id.isNotEmpty && !id.startsWith('MPRE')
        ? Uri.https('music.youtube.com', '/playlist', {'list': id})
        : _album.id.startsWith('MPRE')
        ? Uri.https('music.youtube.com', '/browse/${_album.id}')
        : Uri.https('music.youtube.com', '/search', {
            'q': '${_album.title} ${_album.artist}',
          });
    Share.share('${_album.title} — ${_album.artist}\n$uri');
  }

  @override
  Widget build(BuildContext context) {
    final songs = _songs;
    final theme = Theme.of(context);
    final saved = context.select<LibraryBloc, bool>(
      (b) => b.state.playlists.any((p) => p.id == _key),
    );
    final artist = _album.artist;
    final type = switch (_album.type) {
      AlbumType.ep => 'EP',
      AlbumType.single => 'Single',
      AlbumType.compilation => 'Compilation',
      _ => 'Album',
    };
    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      body: CustomScrollView(
        slivers: [
          SliverLayoutBuilder(
            builder: (context, constraints) => SliverAppBar(
              pinned: true,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              title: constraints.scrollOffset > 210
                  ? Text(
                      _album.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
              actions: [
                if (songs.isNotEmpty)
                  IconButton(
                    tooltip: 'Download All',
                    icon: const Icon(Icons.download_rounded),
                    onPressed: () {
                      final library = context.read<LibraryBloc>();
                      final pending = songs
                          .where(
                            (s) =>
                                !library.state.isSongDownloaded(s.playableId),
                          )
                          .toList();
                      for (final s in pending) {
                        library.add(DownloadSongEvent(s));
                      }
                      showPrismToast(
                        context,
                        pending.isEmpty
                            ? 'Already downloaded'
                            : 'Queued ${pending.length} tracks',
                      );
                    },
                  ),
                IconButton(
                  tooltip: 'Share album',
                  icon: const Icon(Icons.share_rounded),
                  onPressed: _share,
                ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: CollectionStage(
              title: _album.title,
              label: [
                type,
                if (_album.year != null) '${_album.year}',
              ].join('  ·  '),
              album: true,
              artwork: _album.thumbnailUrl,
              songs: songs,
              subtitle: artist,
              onSubtitle: artist.isEmpty || artist == 'Unknown Artist'
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ArtistPage(
                          artistName: artist,
                          artistId: _album.artists
                              .where((a) => a.name == artist)
                              .firstOrNull
                              ?.youtubeChannelId,
                        ),
                      ),
                    ),
              actions: [
                if (songs.isNotEmpty)
                  IconButton(
                    tooltip: saved
                        ? 'Saved in library'
                        : 'Save album to library',
                    icon: Icon(
                      saved
                          ? Icons.bookmark_added_rounded
                          : Icons.bookmark_add_rounded,
                    ),
                    onPressed: saved
                        ? null
                        : () {
                            context.read<LibraryBloc>().add(
                              SavePlaylistEvent(
                                Playlist(
                                  id: _key,
                                  name: _album.title,
                                  author: artist,
                                  description: _album.description,
                                  thumbnails: _album.thumbnails,
                                  trackCount: songs.length,
                                  songs: songs,
                                  isUserCreated: true,
                                  createdAt: DateTime.now(),
                                ),
                              ),
                            );
                          },
                  ),
              ],
            ),
          ),
          if (_loading)
            const SliverToBoxAdapter(child: PrismListSkeleton(count: 6))
          else if (_error != null)
            SliverToBoxAdapter(
              child: PrismErrorState(message: _error, onRetry: _load),
            )
          else if (songs.isEmpty)
            SliverToBoxAdapter(
              child: PrismEmptyState(
                icon: Icons.album_rounded,
                message: 'No tracks in this album',
                actionLabel: 'Retry',
                onAction: _load,
              ),
            ),
          if (songs.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (_, i) => CollectionTrack(songs: songs, index: i),
              ),
            ),
            if ((_album.description ?? '').isNotEmpty)
              SliverToBoxAdapter(
                child: ExpansionTile(
                  title: const Text('About this release'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_album.description!),
                    ),
                  ],
                ),
              ),
            if (_moreAlbums.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'More by $artist',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      ReleaseRail(albums: _moreAlbums),
                    ],
                  ),
                ),
              ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ],
      ),
    );
  }
}

bool matchesArtist(String name, String credit) {
  String norm(String x) =>
      x.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final n = norm(name);
  return n.isNotEmpty &&
      (norm(credit) == n ||
          credit
              .split(RegExp(r', | & | feat\. | with ', caseSensitive: false))
              .any((a) => norm(a) == n));
}

class ReleaseRail extends StatelessWidget {
  const ReleaseRail({super.key, required this.albums});
  final List<Album> albums;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SizedBox(
      height: 160 + MediaQuery.textScalerOf(context).scale(78),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (_, i) {
          final a = albums[i];
          return SizedBox(
            width: 148,
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AlbumPage(album: a)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PrismArtwork(
                    url: a.thumbnailUrl,
                    width: 148,
                    height: 148,
                    type: ArtworkType.album,
                    borderRadius: PrismRadius.md,
                  ),
                  const SizedBox(height: 9),
                  Text(
                    a.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleSmall,
                  ),
                  Text(
                    [if (a.year != null) '${a.year}', a.artist].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
