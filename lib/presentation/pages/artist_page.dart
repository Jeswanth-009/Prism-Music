import '../widgets/prism/collection_stage.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/di/injection.dart';
import '../../core/utils/logger.dart';
import '../../domain/entities/album.dart';
import '../../domain/entities/artist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/music_repository.dart';
import '../blocs/library/library_bloc.dart';
import '../blocs/library/library_event.dart';

import '../blocs/player/player_bloc.dart';
import '../blocs/player/player_event.dart';

import '../widgets/player/mini_player.dart';

import '../widgets/prism/prism_sheet.dart';

import '../widgets/prism/prism_states.dart';
import 'album_page.dart';

class ArtistPage extends StatefulWidget {
  final String artistName;
  final String? artistId;
  final String? heroTag;
  final String? thumbnailUrl;

  const ArtistPage({
    super.key,
    required this.artistName,
    this.artistId,
    this.heroTag,
    this.thumbnailUrl,
  });

  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  final MusicRepository _musicRepository = getIt<MusicRepository>();

  bool _loading = true;
  String? _error;
  Artist? _artist;
  List<Song> _topSongs = const [];
  List<Album> _albums = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Returns true if the string looks like a YouTube channel ID rather than a name
  bool _isChannelId(String? value) {
    if (value == null || value.isEmpty) return true;
    // YouTube channel IDs start with UC and are 24 characters
    if (value.startsWith('UC') && value.length >= 20 && !value.contains(' ')) {
      return true;
    }
    return false;
  }

  Artist _mergeArtist({
    Artist? base,
    Artist? details,
    Thumbnails? fallbackThumbnail,
  }) {
    final primary = details ?? base;
    final thumbnail =
        details?.thumbnails ?? base?.thumbnails ?? fallbackThumbnail;

    // Pick the best name: prefer one that is NOT a channel ID
    String resolvedName = widget.artistName;
    if (!_isChannelId(details?.name)) {
      resolvedName = details!.name;
    } else if (!_isChannelId(base?.name)) {
      resolvedName = base!.name;
    }

    final resolved =
        primary ??
        Artist(
          id: widget.artistId ?? widget.artistName,
          name: resolvedName,
          thumbnails: fallbackThumbnail,
        );

    return resolved.copyWith(name: resolvedName, thumbnails: thumbnail);
  }

  bool _expanded = false;
  bool _searchMatches = false;
  String _filter = 'All';
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _filter = 'All';
      _expanded = false;
      _searchMatches = false;
    });
    final name = widget.artistName.trim();
    final thumb = widget.thumbnailUrl == null
        ? null
        : Thumbnails.fromUrl(widget.thumbnailUrl!);
    Artist? artist;
    var songs = <Song>[];
    var albums = <Album>[];
    try {
      final id = widget.artistId;
      if (id != null && id.isNotEmpty) {
        artist = Artist(id: id, name: name, thumbnails: thumb);
      } else {
        final artists = await _musicRepository
            .searchArtists(name, limit: 8)
            .timeout(const Duration(seconds: 5));
        artist = artists.fold(
          (_) => null,
          (list) => list
              .where((a) => a.name.trim().toLowerCase() == name.toLowerCase())
              .firstOrNull,
        );
      }
      if (artist != null) {
        final details = await _musicRepository
            .getArtistDetails(artist.id)
            .timeout(const Duration(seconds: 7));
        details.fold((_) {}, (d) {
          if (!_isChannelId(d.artist.name) &&
              !matchesArtist(name, d.artist.name) &&
              !_isChannelId(name)) {
            return;
          }
          artist = _mergeArtist(
            base: artist,
            details: d.artist,
            fallbackThumbnail: thumb,
          );
          songs = d.topSongs.where((s) => s.playableId.isNotEmpty).toList();
          albums = d.albums;
        });
      }
    } catch (e) {
      logError('Artist details unavailable', e);
    }
    if (!mounted) return;
    final resolved = _mergeArtist(base: artist, fallbackThumbnail: thumb);
    final target = resolved.name;
    await Future.wait([
      if (songs.isEmpty)
        () async {
          try {
            final result = await _musicRepository
                .searchSongs(target, limit: 20, filter: 'songs')
                .timeout(const Duration(seconds: 8));
            songs = result.fold(
              (_) => [],
              (list) => list
                  .where(
                    (s) =>
                        matchesArtist(target, s.artist) ||
                        s.artists.any((n) => matchesArtist(target, n)),
                  )
                  .toList(),
            );
            _searchMatches = true;
          } catch (e) {
            logError('Artist tracks unavailable', e);
          }
        }(),
      if (albums.isEmpty)
        () async {
          try {
            final result = await _musicRepository
                .searchAlbums(target, limit: 18)
                .timeout(const Duration(seconds: 6));
            albums = result.fold(
              (_) => [],
              (list) =>
                  list.where((a) => matchesArtist(target, a.artist)).toList(),
            );
          } catch (e) {
            logError('Artist albums unavailable', e);
          }
        }(),
    ]);
    if (!mounted) return;
    setState(() {
      _artist = resolved;
      _topSongs = songs;
      _albums = albums
          .map((a) => a.artist.isEmpty ? a.copyWith(artist: target) : a)
          .toList();
      if (songs.isEmpty && albums.isEmpty && artist == null) {
        _error = 'No verified music found for $name. Try again.';
      }
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final artist = _artist;
    final name = artist?.name ?? widget.artistName;
    final library = context.watch<LibraryBloc>().state;
    final liked = library.likedSongs
        .where((s) => matchesArtist(name, s.artist))
        .toList();
    final favorite = artist != null && library.isArtistFavorite(artist.id);
    final collaborators = _topSongs
        .expand((s) => s.artists)
        .where(
          (a) =>
              a.trim().isNotEmpty &&
              !matchesArtist(name, a) &&
              a != 'Unknown Artist',
        )
        .toSet()
        .take(8);
    final groups = <String, List<Album>>{
      'All': _albums,
      'Albums': _albums.where((a) => a.type == AlbumType.album).toList(),
      'Singles & EPs': _albums
          .where((a) => a.type == AlbumType.single || a.type == AlbumType.ep)
          .toList(),
    };
    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverLayoutBuilder(
              builder: (context, constraints) => SliverAppBar(
                pinned: true,
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                title: constraints.scrollOffset > 210
                    ? Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)
                    : null,
                actions: [
                  IconButton(
                    tooltip: 'Share artist',
                    icon: const Icon(Icons.share_rounded),
                    onPressed: () {
                      final id = artist?.youtubeChannelId ?? artist?.id ?? '';
                      final url = _isChannelId(id) && id.isNotEmpty
                          ? Uri.https('music.youtube.com', '/channel/$id')
                          : Uri.https('music.youtube.com', '/search', {
                              'q': name,
                            });
                      Share.share('$name\n$url');
                    },
                  ),
                ],
              ),
            ),
            if (_error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: PrismErrorState(message: _error, onRetry: _load),
              )
            else ...[
              SliverToBoxAdapter(
                child: CollectionStage(
                  title: name,
                  label: 'Artist',
                  songs: _topSongs,
                  portrait: true,
                  heroTag: widget.heroTag,
                  artwork: artist?.thumbnailUrl ?? widget.thumbnailUrl,
                  meta: _loading
                      ? 'Loading discography…'
                      : [
                          if (_topSongs.isNotEmpty)
                            '${_topSongs.length} tracks',
                          if (_albums.isNotEmpty) '${_albums.length} releases',
                          if (liked.isNotEmpty) '${liked.length} liked',
                        ].join('  ·  '),
                  playLabel: 'Play',
                  actions: [
                    if (_topSongs.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.radio_rounded),
                        tooltip: 'Start radio from top track',
                        onPressed: () => context.read<PlayerBloc>().add(
                          StartSongRadioEvent(_topSongs.first),
                        ),
                      ),
                    if (artist != null)
                      IconButton(
                        icon: Icon(
                          favorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                        ),
                        tooltip: favorite
                            ? 'Remove from favorites'
                            : 'Add to favorites',
                        onPressed: () {
                          context.read<LibraryBloc>().add(
                            ToggleFavoriteArtistEvent(artist),
                          );
                          showPrismToast(
                            context,
                            favorite
                                ? 'Removed $name from favorites'
                                : 'Added $name to favorites',
                          );
                        },
                      ),
                  ],
                ),
              ),
              if (_loading)
                const SliverToBoxAdapter(
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                if (_topSongs.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 12, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _searchMatches ? 'Songs by $name' : 'Top Songs',
                              style: t.titleLarge,
                            ),
                          ),
                          if (_topSongs.length > 5)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _expanded = !_expanded),
                              child: Text(_expanded ? 'Show less' : 'See all'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverList.builder(
                      itemCount: _expanded
                          ? _topSongs.length
                          : _topSongs.take(5).length,
                      itemBuilder: (_, i) =>
                          CollectionTrack(songs: _topSongs, index: i),
                    ),
                  ),
                ] else
                  SliverToBoxAdapter(
                    child: TextButton(
                      onPressed: _load,
                      child: const Text('Retry loading tracks'),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_albums.isNotEmpty) ...[
                          Text('Discography', style: t.headlineSmall),
                          if (groups.values.every((a) => a.isNotEmpty))
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final label in groups.keys)
                                  ChoiceChip(
                                    label: Text(label),
                                    selected: _filter == label,
                                    onSelected: (_) =>
                                        setState(() => _filter = label),
                                  ),
                              ],
                            ),
                          const SizedBox(height: 12),
                          ReleaseRail(albums: groups[_filter]!),
                        ],
                        if (liked.isNotEmpty)
                          ExpansionTile(
                            title: const Text('In your library'),
                            children: [
                              for (var i = 0; i < liked.length; i++)
                                CollectionTrack(songs: liked, index: i),
                            ],
                          ),
                        if (collaborators.isNotEmpty) ...[
                          Text('Collaborators', style: t.titleLarge),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final a in collaborators)
                                ActionChip(
                                  label: Text(a),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ArtistPage(artistName: a),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (artist?.description?.isNotEmpty == true) ...[
                          Text('About $name', style: t.titleLarge),
                          const SizedBox(height: 10),
                          SelectableText(artist!.description!),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
