import 'dart:async';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection.dart';
import '../../core/services/app_update_service.dart';
import '../../core/services/chart_service.dart';
import '../../core/services/curated_playlists.dart';
import '../../core/services/daily_mix_service.dart';
import '../../core/services/recommendation_service.dart';
import '../../core/services/settings_service.dart';
import '../../domain/entities/album.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/music_repository.dart';
import '../blocs/library/library.dart';
import '../blocs/player/player.dart';
import '../theme/prism_theme.dart';
import '../widgets/common/shell_insets.dart';
import '../widgets/home/home_discovery_tiles.dart';
import '../widgets/home/home_hero_card.dart';
import '../widgets/home/home_feed_selection.dart';
import 'artist_page.dart';
import '../widgets/home/home_mood_filter_bar.dart';
import '../widgets/home/home_mood_matcher.dart';
import '../widgets/home/home_pinned_playlists_rail.dart';
import '../widgets/home/home_quick_access_grid.dart';
import '../widgets/home/home_quick_picks_rail.dart';
import '../widgets/home/home_sections_sheet.dart';
import '../widgets/home/home_smart_rules_rail.dart';
import '../widgets/home/home_top_bar.dart';
import '../widgets/home/prism_update_capsule.dart';
import '../widgets/prism/prism_daily_mix_card.dart';
import '../widgets/prism/prism_media_card.dart';
import '../widgets/prism/prism_section_header.dart';
import '../widgets/prism/prism_skeleton.dart';
import '../widgets/prism/prism_song_tile.dart';
import '../widgets/prism/prism_artwork.dart';
import 'album_page.dart';
import 'chart_page.dart';
import 'charts_hub_page.dart';
import 'curated_playlist_page.dart';
import 'daily_mix_page.dart';
import 'downloads_page.dart';
import 'genre_browse_page.dart';
import 'liked_songs_page.dart';
import 'podcasts_page.dart';
import 'recently_played_page.dart';
import 'settings_page.dart';

/// Artwork-led Home surface: calm chrome, artwork carries the colour.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> with AutomaticKeepAliveClientMixin {
  final _settings = SettingsService.instance;
  HomeMoodFilter _activeMood = HomeMoodFilter.all;
  List<Song> _songs = const [];
  List<Song> _recommended = const [];
  List<Album> _newAlbums = const [];
  int _featuredMixIndex = 0;
  bool _expandedTrending = false;
  bool _loading = true;
  bool _loadingRecs = false;
  String? _error;
  AppUpdateInfo? _updateInfo;

  (List<Song>, List<Song>, List<Song>, List<Song>)? _dailyMixCacheKey;
  StreamSubscription<String>? _chartUpdates;
  ChartDefinition? _regional;
  bool _cachedRanking = false;

  ChartDefinition get _regionChart =>
      ChartService.getAvailableCharts(
        _settings.countryCode,
        _settings.selectedCountry.name,
        preferredLanguages: _settings.preferredLanguages,
      ).firstWhere(
        (c) =>
            c.source == ChartSource.appleMusic &&
            c.region == _settings.countryCode.toUpperCase(),
      );

  bool _useRegionalChart() {
    final chart = _regionChart;
    final result = ChartService.instance.peekCachedChart(chart);
    if (result == null || result.songs.isEmpty) return false;
    setState(() {
      _regional = chart;
      _cachedRanking = result.isStale;
      _songs = result.songs.take(24).toList();
      _loading = false;
      _error = null;
    });
    return true;
  }

  @override
  void dispose() {
    unawaited(_chartUpdates?.cancel());
    super.dispose();
  }

  List<DailyMix> _cachedDailyMixes = const [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _chartUpdates = ChartService.instance.updates.listen((id) {
      if (mounted && id == _regionChart.id && _useRegionalChart()) {
        ++_trendingGen;
      }
    });
    unawaited(_load());
    unawaited(_loadRecommendations());
    unawaited(_loadNewAlbums());
    unawaited(_checkAppUpdate());
  }

  Future<void> _checkAppUpdate({bool force = false}) async {
    try {
      final info = await AppUpdateService.instance.checkForUpdate(force: force);
      if (mounted) {
        setState(() {
          _updateInfo =
              (info != null &&
                  info.hasUpdate &&
                  !AppUpdateService.instance.isDismissed(info.latestVersion))
              ? info
              : null;
        });
      }
    } catch (_) {}
  }

  int _trendingGen = 0;
  int _recsGen = 0;
  int _albumsGen = 0;

  Future<void> _refreshAll() => Future.wait([
    _load(refresh: true),
    _loadRecommendations(),
    _loadNewAlbums(),
    _checkAppUpdate(force: true),
  ]);

  Future<void> _load({bool refresh = false}) async {
    final gen = ++_trendingGen;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      await _settings.initialize();
      if (!mounted || gen != _trendingGen) return;
      if (refresh && _regional != null) {
        try {
          await ChartService.instance
              .getChartResult(_regionChart, forceRefresh: true)
              .timeout(const Duration(seconds: 8));
        } catch (_) {
          // The existing regional cache remains usable offline.
        }
      }
      if (!mounted || gen != _trendingGen || _useRegionalChart()) return;
      final result = await getIt<MusicRepository>().getTrending(
        limit: 24,
        region: _settings.countryCode,
      );
      if (!mounted || gen != _trendingGen || _useRegionalChart()) return;
      result.fold(
        (failure) => setState(() {
          _error = failure.message;
          _loading = false;
        }),
        (songs) => setState(() {
          _regional = null;
          _songs = songs
              .where(
                (song) =>
                    song.duration == Duration.zero ||
                    song.duration.inSeconds >= 60,
              )
              .toList();
          if (_songs.isEmpty) _error = "Empty feed";
          // Keep long mixes available, but lead discovery with individual tracks.
          _songs = [
            ..._songs.where((song) => song.duration.inMinutes < 15),
            ..._songs.where((song) => song.duration.inMinutes >= 15),
          ];
          _loading = false;
        }),
      );
    } catch (error) {
      if (mounted && gen == _trendingGen) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  /// Personalised picks. Loads independently of trending so a slow
  /// recommendation fetch never blocks the main feed; empty on failure.
  Future<void> _loadRecommendations() async {
    final gen = ++_recsGen;
    if (mounted) {
      setState(() => _loadingRecs = true);
    }
    try {
      final songs = await getIt<RecommendationService>().getRecommendations(
        limit: 12,
      );
      if (!mounted || gen != _recsGen) return;
      setState(() {
        _recommended = songs;
        _loadingRecs = false;
      });
    } catch (_) {
      if (mounted && gen == _recsGen) setState(() => _loadingRecs = false);
    }
  }

  Future<void> _loadNewAlbums() async {
    final gen = ++_albumsGen;
    try {
      final result = await getIt<MusicRepository>().getNewReleases(limit: 12);
      if (!mounted || gen != _albumsGen) return;
      result.fold(
        (_) {}, // Albums are a bonus rail; silently omit on failure.
        (albums) => setState(() => _newAlbums = albums),
      );
    } catch (_) {}
  }

  void _play(Song song, {int index = 0, List<Song>? queue}) {
    context.read<PlayerBloc>().add(
      PlaySongEvent(song: song, queue: queue ?? _songs, queueIndex: index),
    );
  }

  List<DailyMix> _dailyMixesFor(LibraryState library) {
    final key = (
      library.recentlyPlayed,
      library.likedSongs,
      _songs,
      _recommended,
    );
    if (_dailyMixCacheKey == key) {
      return _cachedDailyMixes;
    }
    _dailyMixCacheKey = key;
    _cachedDailyMixes = DailyMixService.instance.generateDailyMixes(
      history: library.recentlyPlayed,
      likedSongs: library.likedSongs,
      seedTracks: [..._recommended, ..._songs],
    );
    return _cachedDailyMixes;
  }

  String get _recommendationSubtitle =>
      getIt<RecommendationService>().mode == RecommendationMode.discover
      ? 'Discover something new'
      : 'Because of what you play';

  @override
  Widget build(BuildContext context) {
    super.build(context);
    context.select<PlayerBloc, (String?, bool)>(
      (bloc) => (
        bloc.state.currentSong?.playableId,
        bloc.state.isPlaying || bloc.state.isBuffering,
      ),
    );
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refreshAll,
        child: CustomScrollView(
          key: const PageStorageKey('prism_home'),
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            BlocBuilder<LibraryBloc, LibraryState>(
              buildWhen: (prev, curr) =>
                  prev.recentlyPlayed != curr.recentlyPlayed ||
                  prev.likedSongs != curr.likedSongs ||
                  prev.downloads != curr.downloads ||
                  prev.playlists != curr.playlists,
              builder: (context, library) {
                final sectionOrder = _settings.homeSectionsOrder.where(
                  (id) =>
                      id != HomeSectionId.livingPhase &&
                      _settings.isHomeSectionEnabled(id),
                );
                final selection = HomeFeedSelection.build(
                  recommended: _recommended,
                  ranked: _songs,
                  recent: library.recentlyPlayed,
                  liked: library.likedSongs,
                  showPicks: sectionOrder.contains(HomeSectionId.hero),
                );
                final integrated =
                    sectionOrder.firstOrNull == HomeSectionId.hero &&
                    (_loading ||
                        _songs.isNotEmpty ||
                        _recommended.isNotEmpty ||
                        _dailyMixesFor(library).isNotEmpty);
                final sectionSlivers = <Widget>[
                  if (!integrated)
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          _masthead(),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: PrismSpacing.gutter,
                            ),
                            child: HomeGreetingHeader(
                              showPhase: _settings.isHomeSectionEnabled(
                                HomeSectionId.livingPhase,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: ValueListenableBuilder<AppUpdateInfo?>(
                      valueListenable: AppUpdateService.instance.latestUpdate,
                      builder: (context, notifierInfo, _) {
                        final effectiveUpdate = notifierInfo ?? _updateInfo;
                        if (effectiveUpdate == null ||
                            !effectiveUpdate.hasUpdate ||
                            AppUpdateService.instance.isDismissed(
                              effectiveUpdate.latestVersion,
                            )) {
                          return const SizedBox.shrink();
                        }
                        return PrismUpdateCapsule(
                          updateInfo: effectiveUpdate,
                          onDismiss: () {
                            AppUpdateService.instance.dismissVersion(
                              effectiveUpdate.latestVersion,
                            );
                            setState(() => _updateInfo = null);
                          },
                        );
                      },
                    ),
                  ),
                ];

                for (final sectionId in sectionOrder) {
                  final sliver = _buildSectionSliver(
                    sectionId,
                    library,
                    integrated,
                    selection,
                  );
                  if (sliver != null) {
                    sectionSlivers.add(sliver);
                  }
                }

                return SliverMainAxisGroup(
                  slivers: [
                    ...sectionSlivers,
                    SliverPadding(
                      padding: EdgeInsets.only(
                        bottom: ShellInsets.mainShellBottomPadding(context),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _masthead() => Padding(
    padding: const EdgeInsets.only(
      left: PrismSpacing.gutter,
      right: PrismSpacing.sm,
      top: PrismSpacing.xs,
    ),
    child: HomeTopBar(
      onSettings: _openSettings,
      onCustomize: _openCustomizeSections,
    ),
  );

  String _mixName(DailyMix mix) {
    final lead = mix.topArtists.firstOrNull;
    if (lead != null && lead.length <= 16) {
      return lead.length <= 10 ? '$lead Mix' : lead;
    }
    return mix.title;
  }

  Widget _moodPreview() {
    if (_activeMood == HomeMoodFilter.all ||
        !_settings.isHomeSectionEnabled(HomeSectionId.curatedMoods)) {
      return const SizedBox.shrink();
    }
    final matches = filterCuratedPlaylistsByMood(
      CuratedPlaylists.all,
      _activeMood,
    );
    if (matches.isEmpty || matches.length == CuratedPlaylists.all.length) {
      return const SizedBox.shrink();
    }
    final pick = matches.first;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.gutter),
      child: ListTile(
        tileColor: Theme.of(context).colorScheme.surfaceContainerHigh,
        leading: Icon(pick.icon, color: Theme.of(context).colorScheme.primary),
        title: Text(pick.name),
        subtitle: Text('${_activeMood.label} · ${pick.category}'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CuratedPlaylistPage(playlist: pick),
          ),
        ),
      ),
    );
  }

  Widget? _buildSectionSliver(
    HomeSectionId sectionId,
    LibraryState library,
    bool integrated,
    HomeFeedSelection selection,
  ) {
    switch (sectionId) {
      case HomeSectionId.moodChips:
        return SliverPadding(
          padding: const EdgeInsets.only(
            top: PrismSpacing.md,
            bottom: PrismSpacing.xs,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                HomeMoodFilterBar(
                  selected: _activeMood,
                  onSelect: (mood) => setState(() => _activeMood = mood),
                ),
                _moodPreview(),
              ],
            ),
          ),
        );

      case HomeSectionId.hero:
        final mixes = _dailyMixesFor(library);
        final selectedMixIndex = mixes.isEmpty
            ? 0
            : _featuredMixIndex % mixes.length;
        final firstMix = mixes.isNotEmpty ? mixes[selectedMixIndex] : null;
        final featuredTracks =
            firstMix?.songs ?? (_songs.isNotEmpty ? _songs : _recommended);
        final activeSong = context.read<PlayerBloc>().state.currentSong;
        final playback = context.read<PlayerBloc>().state;
        final isPlayingPaused = !playback.isPlaying && !playback.isBuffering;
        final quickPicks = selection.picks;
        final quickItems = buildHomeQuickAccessItems(
          likedSongs: library.likedSongs,
          recentlyPlayed: library.recentlyPlayed,
          activeSongId: activeSong?.playableId,
          onCharts: _openCharts,
          onLiked: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const LikedSongsPage())),
          onDownloads: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const DownloadsPage())),
          onRecent: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const RecentlyPlayedPage())),
          onPodcasts: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const PodcastsPage())),
          onMixTap: firstMix == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DailyMixPage(mix: firstMix),
                  ),
                ),
          mixArtworkUrl: firstMix?.artworkUrls.firstOrNull,
          mixTitle: firstMix?.title,
          onTrendingTap: _songs.isEmpty
              ? null
              : () => _play(_songs.first, queue: _songs, index: 0),
          trendingArtworkUrl: _songs.firstOrNull?.thumbnailUrl,
        );
        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (firstMix != null ||
                  _songs.isNotEmpty ||
                  _recommended.isNotEmpty ||
                  _loading)
                HomeHeroCard(
                  masthead: integrated ? _masthead() : null,
                  song:
                      firstMix?.songs.firstOrNull ??
                      _songs.firstOrNull ??
                      _recommended.firstOrNull,
                  eyebrow: HomeGreetingHeader(
                    showPhase: _settings.isHomeSectionEnabled(
                      HomeSectionId.livingPhase,
                    ),
                    mixIndex: firstMix == null ? null : selectedMixIndex,
                  ),
                  featureTitle: firstMix == null ? null : _mixName(firstMix),
                  onOpenMix: firstMix == null
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DailyMixPage(mix: firstMix),
                          ),
                        ),
                  covers: featuredTracks
                      .map((s) => s.thumbnails.best ?? s.thumbnailUrl)
                      .where((url) => url.isNotEmpty)
                      .take(4)
                      .toList(),
                  featureArtwork: 'assets/discovery/twilight_lake.webp',
                  mixCount: mixes.length,
                  mixIndex: selectedMixIndex,
                  onMixChanged: (index) =>
                      setState(() => _featuredMixIndex = index),
                  isLoading:
                      _loading &&
                      firstMix == null &&
                      _songs.isEmpty &&
                      _recommended.isEmpty,
                  featureSubtitle: firstMix == null
                      ? null
                      : firstMix.topArtists.length > 1
                      ? 'With ${firstMix.topArtists.skip(1).take(2).join(' & ')}'
                      : '${featuredTracks.length} ${featuredTracks.length == 1 ? "track" : "tracks"} · Made for you',
                  onPlay: featuredTracks.isEmpty
                      ? null
                      : () => _play(
                          featuredTracks.first,
                          queue: featuredTracks,
                          index: 0,
                        ),
                  onShuffle: featuredTracks.isEmpty
                      ? null
                      : () {
                          final tracks = [...featuredTracks]..shuffle();
                          _play(tracks.first, queue: tracks, index: 0);
                        },
                ),
              HomeQuickAccessGrid(items: quickItems),
              if (quickPicks.isEmpty && (_loading || _loadingRecs)) ...[
                const PrismSectionHeader(title: 'Quick picks'),
                PrismSkeletonGroup(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: PrismSpacing.gutter,
                    ),
                    child: Row(
                      children: [
                        for (int i = 0; i < 3; i++)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.all(PrismSpacing.xs),
                              child: PrismSkeleton(
                                height: 110,
                                borderRadius: PrismRadius.md,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ] else if (quickPicks.isNotEmpty) ...[
                PrismSectionHeader(
                  title: 'Quick picks',
                  actionLabel: 'Play all',
                  onAction: () =>
                      _play(quickPicks.first, queue: quickPicks, index: 0),
                  padding: const EdgeInsets.fromLTRB(
                    PrismSpacing.gutter,
                    PrismSpacing.xs,
                    PrismSpacing.gutter,
                    PrismSpacing.xs,
                  ),
                ),
                HomeQuickPicksRail(
                  songs: quickPicks,
                  activeSongId: activeSong?.playableId,
                  isPlayingPaused: isPlayingPaused,
                  onSongTap: (song, idx) {
                    final player = context.read<PlayerBloc>();
                    if (player.state.currentSong?.playableId ==
                            song.playableId &&
                        (player.state.isPlaying || player.state.isBuffering)) {
                      player.add(const PauseEvent());
                    } else {
                      _play(song, queue: quickPicks, index: idx);
                    }
                  },
                ),
              ],
            ],
          ),
        );

      case HomeSectionId.livingPhase:
        // Rendered by the greeting header at the top of the page.
        return null;

      case HomeSectionId.dailyMixes:
        final mixes = _dailyMixesFor(library);
        if (mixes.isEmpty) return null;
        return _sliverSection(
          title: 'Made for you',
          subtitle: 'Daily mixes from your library and discovery',
          child: SizedBox(
            height: MediaQuery.textScalerOf(context).scale(76) + 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              scrollDirection: Axis.horizontal,
              itemCount: mixes.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: PrismSpacing.railGap),
              itemBuilder: (context, index) {
                final mix = mixes[index];
                return PrismDailyMixCard(
                  mix: mix,
                  width: (MediaQuery.sizeOf(context).width * .82).clamp(
                    252.0,
                    350.0,
                  ),
                  onPlay: () =>
                      _play(mix.songs.first, queue: mix.songs, index: 0),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => DailyMixPage(mix: mix)),
                  ),
                );
              },
            ),
          ),
        );

      case HomeSectionId.pinnedPlaylists:
        final pinnedPlaylists = library.playlists
            .where((p) => _settings.pinnedPlaylistIds.contains(p.id))
            .toList();
        if (pinnedPlaylists.isEmpty) return null;
        return SliverToBoxAdapter(
          child: HomePinnedPlaylistsRail(
            pinnedIds: _settings.pinnedPlaylistIds,
          ),
        );

      case HomeSectionId.jumpBackIn:
        final seen = <String>{};
        final recent = library.recentlyPlayed
            .where((song) => seen.add(song.playableId))
            .take(10)
            .toList();
        if (recent.isEmpty) return null;
        return _sliverSection(
          title: 'Jump back in',
          actionLabel: 'History',
          onAction: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const RecentlyPlayedPage())),
          child: HomeTrackColumns(
            songs: recent,
            rows: 2,
            onPlay: (index) =>
                _play(recent[index], index: index, queue: recent),
          ),
        );

      case HomeSectionId.recommended:
        if (_loadingRecs && _recommended.isEmpty) {
          return const SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: PrismSectionHeader(title: 'Recommended for you'),
              ),
              SliverToBoxAdapter(child: PrismRailSkeleton()),
            ],
          );
        }
        final displayRecs = filterSongsByMood(
          _activeMood == HomeMoodFilter.all
              ? selection.recommendations
              : _recommended,
          _activeMood,
        );
        if (displayRecs.isEmpty) return null;
        return _sliverSection(
          title: 'Recommended for you',
          subtitle: _activeMood != HomeMoodFilter.all
              ? '${_activeMood.label} picks · $_recommendationSubtitle'
              : _recommendationSubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeTrackColumns(
                songs: displayRecs,
                rows: 3,
                onPlay: (index) =>
                    _play(displayRecs[index], index: index, queue: displayRecs),
              ),
              _artistRail(displayRecs),
            ],
          ),
        );

      case HomeSectionId.newAlbums:
        if (_newAlbums.isEmpty) return null;
        return _sliverSection(
          title: 'New releases',

          child: SizedBox(
            height: MediaQuery.textScalerOf(context).scale(48) + 138,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              scrollDirection: Axis.horizontal,
              itemCount: _newAlbums.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: PrismSpacing.railGap),
              itemBuilder: (_, index) {
                final album = _newAlbums[index];
                return PrismMediaCard(
                  width: 144,
                  url: album.thumbnails.high ?? album.thumbnails.medium ?? '',
                  title: album.title,
                  subtitle: album.artist,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => AlbumPage(album: album)),
                  ),
                );
              },
            ),
          ),
        );

      case HomeSectionId.trending:
        final displayTrending = _songs
            .take(_expandedTrending ? _songs.length : 3)
            .toList();
        if (displayTrending.isEmpty) {
          if (_loading) {
            return _sliverSection(
              title: 'Trending now',
              child: const PrismListSkeleton(count: 3),
            );
          }
          if (_error == null) return null;
          return _sliverSection(
            title: 'Trending now',
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(PrismRadius.md),
                child: ListTile(
                  leading: const Icon(Icons.cloud_off_rounded),
                  title: const Text('Trending is temporarily unavailable'),
                  subtitle: const Text('Your other music is still available'),
                  trailing: IconButton(
                    tooltip: 'Retry trending',
                    onPressed: () => _load(refresh: true),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ),
              ),
            ),
          );
        }
        return _sliverSection(
          title: 'Trending now',
          compact: true,
          subtitle: _regional == null
              ? null
              : 'Apple Music · ${_regional!.region}${_cachedRanking ? " · Cached" : ""}',
          actionLabel: _songs.length > 3
              ? (_expandedTrending ? 'Show less' : 'See all')
              : 'Refresh',
          onAction: _songs.length > 3
              ? () => setState(() => _expandedTrending = !_expandedTrending)
              : () => _load(refresh: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.md),
            child: Column(
              children: [
                for (var i = 0; i < displayTrending.length; i++)
                  PrismSongTile(
                    song: displayTrending[i],
                    index: i,
                    numbered: true,
                    artSize: 40,
                    isPlaying:
                        context
                            .read<PlayerBloc>()
                            .state
                            .currentSong
                            ?.playableId ==
                        displayTrending[i].playableId,
                    isPlayingPaused: !context
                        .read<PlayerBloc>()
                        .state
                        .isPlaying,
                    onTap: () => _play(displayTrending[i], index: i),
                  ),
                if (_expandedTrending && _regional != null)
                  TextButton(
                    onPressed: () => _pushChart(_regional!),
                    child: Text(_regional!.name),
                  ),
                if (_expandedTrending)
                  TextButton.icon(
                    onPressed: () => _load(refresh: true),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text('Refresh · ${_settings.selectedCountry.name}'),
                  ),
              ],
            ),
          ),
        );

      case HomeSectionId.charts:
        final charts = ChartService.getAvailableCharts(
          _settings.countryCode,
          _settings.selectedCountry.name,
          preferredLanguages: _settings.preferredLanguages,
        );
        final featuredCharts = <ChartDefinition>[];
        for (final source in ChartSource.values) {
          final provider = charts.where((c) => c.source == source);
          final match =
              provider
                  .where((c) => c.region == _settings.countryCode.toUpperCase())
                  .firstOrNull ??
              provider.firstOrNull;
          if (match != null) featuredCharts.add(match);
        }
        return _sliverSection(
          title: 'Top charts',
          subtitle: '${_settings.selectedCountry.name} and worldwide',
          actionLabel: 'See all',
          onAction: _openCharts,
          child: SizedBox(
            height: 160,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              scrollDirection: Axis.horizontal,
              itemCount: featuredCharts.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: PrismSpacing.railGap),
              itemBuilder: (context, index) {
                final chart = featuredCharts[index];
                return HomeChartCoverTile(
                  chart: chart,
                  accent: switch (chart.source) {
                    ChartSource.appleMusic => PrismColors.brandApple,
                    ChartSource.spotify => PrismColors.brandSpotify,
                    ChartSource.youtube => PrismColors.brandYouTube,
                    ChartSource.billboard => PrismColors.brandBillboard,
                    ChartSource.kworb => PrismColors.dataTeal,
                  },
                  onTap: () => _pushChart(chart),
                );
              },
            ),
          ),
        );

      case HomeSectionId.likedThisMonth:
        return const SliverToBoxAdapter(child: HomeLikedThisMonthRail());

      case HomeSectionId.unplayedDownloads:
        return const SliverToBoxAdapter(child: HomeUnplayedDownloadsRail());

      case HomeSectionId.curatedMoods:
        final curated = filterCuratedPlaylistsByMood(
          CuratedPlaylists.all,
          _activeMood,
        );
        if (curated.isEmpty) return null;
        return _sliverSection(
          title: 'Made for your mood',
          subtitle: _activeMood != HomeMoodFilter.all
              ? '${_activeMood.label} mixes'
              : null,
          actionLabel: 'Browse all',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const GenreBrowsePage()),
          ),
          child: SizedBox(
            height: 64 + MediaQuery.textScalerOf(context).scale(64),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              scrollDirection: Axis.horizontal,
              itemCount: curated.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: PrismSpacing.railGap),
              itemBuilder: (context, index) {
                final playlist = curated[index];
                return HomeCuratedMixTile(
                  playlist: playlist,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CuratedPlaylistPage(playlist: playlist),
                    ),
                  ),
                );
              },
            ),
          ),
        );

      case HomeSectionId.historyPrompt:
        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            PrismSpacing.gutter,
            PrismSpacing.xl,
            PrismSpacing.gutter,
            PrismSpacing.xxxl,
          ),
          sliver: SliverToBoxAdapter(
            child: HomeHistoryPrompt(
              hasHistory: library.recentlyPlayed.isNotEmpty,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RecentlyPlayedPage()),
              ),
            ),
          ),
        );
    }
  }

  Widget _artistRail(List<Song> songs) {
    final unique = <String>{};
    final artists = songs
        .where((s) => s.artist.isNotEmpty && unique.add(s.artist.toLowerCase()))
        .take(8)
        .toList();
    if (artists.length < 2) return const SizedBox.shrink();
    return Column(
      children: [
        const PrismSectionHeader(title: 'Explore artists'),
        SizedBox(
          height: 82 + MediaQuery.textScalerOf(context).scale(36),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: PrismSpacing.gutter,
            ),
            itemCount: artists.length,
            separatorBuilder: (_, __) => const SizedBox(width: PrismSpacing.sm),
            itemBuilder: (context, i) {
              final song = artists[i];
              return InkWell(
                borderRadius: BorderRadius.circular(PrismRadius.md),
                child: SizedBox(
                  width: 84,
                  child: Column(
                    children: [
                      PrismArtwork(
                        url: song.thumbnails.best ?? song.thumbnailUrl,
                        width: 72,
                        height: 72,
                        isCircular: true,
                      ),
                      const SizedBox(height: PrismSpacing.sm),
                      Text(
                        song.artist,
                        style: Theme.of(context).textTheme.labelMedium,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ArtistPage(artistName: song.artist),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _pushChart(ChartDefinition chart) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ChartPage(chart: chart)));
  }

  void _openCharts() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ChartsHubPage()));
  }

  SliverPadding _sliverSection({
    required String title,
    required Widget child,
    String? subtitle,
    String? actionLabel,
    bool compact = false,
    VoidCallback? onAction,
  }) => SliverPadding(
    padding: EdgeInsets.only(top: compact ? 0 : PrismSpacing.sm),
    sliver: SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: PrismSectionHeader(
            padding: EdgeInsets.fromLTRB(
              PrismSpacing.gutter,
              compact ? PrismSpacing.xs : PrismSpacing.sm,
              PrismSpacing.gutter,
              PrismSpacing.xs,
            ),
            title: title,
            subtitle: subtitle,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
        ),
        SliverToBoxAdapter(child: child),
      ],
    ),
  );

  Future<void> _openSettings() async {
    final prevCountry = _settings.countryCode;
    final prevLangs = List<String>.from(_settings.preferredLanguages);
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
    if (!mounted) return;
    final regionChanged =
        _settings.countryCode != prevCountry ||
        prevLangs.join(',') != _settings.preferredLanguages.join(',');
    setState(() {});
    if (regionChanged) {
      _regional = null;
      _songs = const [];
      _expandedTrending = false;
      unawaited(_load());
    }
  }

  void _openCustomizeSections() {
    HomeSectionsCustomizerSheet.show(context, onChanged: () => setState(() {}));
  }
}
