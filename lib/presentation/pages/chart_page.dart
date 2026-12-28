import 'dart:async';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/services/chart_service.dart';
import '../../core/services/chart_metadata.dart';
import '../../domain/entities/song.dart';
import '../blocs/player/player.dart';
import '../theme/prism_theme.dart';

import '../widgets/player/mini_player.dart';
import '../widgets/prism/record_landscape.dart';
import '../widgets/prism/prism_artwork.dart';
import '../widgets/prism/prism_chart_chip.dart';
import '../widgets/prism/prism_skeleton.dart';
import '../widgets/prism/prism_song_tile.dart';
import '../widgets/prism/prism_states.dart';
import '../widgets/prism/prism_song_actions.dart';

/// Full-fidelity Chart page featuring an atmospheric hero header, real
/// freshness/date metadata, Top-3 podium, in-chart search, and ranked tracks.
class ChartPage extends StatefulWidget {
  const ChartPage({super.key, required this.chart});
  final ChartDefinition chart;

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> {
  List<Song> _songs = const [];
  DateTime? _fetchedAt;
  String? _chartDate;
  String? _sourceLabel;
  bool _isStale = false;
  bool _loading = true;
  String? _error;

  bool _searchVisible = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  StreamSubscription<String>? _updatesSub;

  bool get _isFiltering => _searchQuery.trim().isNotEmpty;
  bool get _hasPodium =>
      !_isFiltering &&
      _songs.length >= 3 &&
      [0, 1, 2].every((i) => chartRank(_songs[i], i + 1) == i + 1);
  int get _listRankOffset => _hasPodium ? 3 : 0;

  List<({int rank, Song song})> get _visibleListEntries {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) {
      return [
        for (var i = _listRankOffset; i < _songs.length; i++)
          (rank: i + 1, song: _songs[i]),
      ];
    }
    return [
      for (var i = 0; i < _songs.length; i++)
        if (_songs[i].title.toLowerCase().contains(q) ||
            _songs[i].artist.toLowerCase().contains(q))
          (rank: i + 1, song: _songs[i]),
    ];
  }

  Color _getPlatformAccent(ChartSource source) {
    return switch (source) {
      ChartSource.appleMusic => PrismColors.brandApple,
      ChartSource.spotify => PrismColors.brandSpotify,
      ChartSource.youtube => PrismColors.brandYouTube,
      ChartSource.billboard => PrismColors.brandBillboard,
      ChartSource.kworb => PrismColors.dataTeal,
    };
  }

  @override
  void initState() {
    super.initState();
    _load();
    _updatesSub = ChartService.instance.updates.listen((id) {
      if (id == widget.chart.id && mounted) {
        final cached = ChartService.instance.peekCachedChart(widget.chart);
        if (cached != null) {
          unawaited(ChartService.instance.enrichSpotifyRanks(widget.chart));
          setState(() {
            _songs = cached.songs;
            _fetchedAt = cached.fetchedAt;
            _chartDate = cached.chartDate;
            _sourceLabel = cached.sourceLabel;
            _isStale = cached.isStale;
            _loading = false;
            _error = null;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _updatesSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    if (_songs.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await ChartService.instance.getChartResult(
        widget.chart,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      unawaited(ChartService.instance.enrichSpotifyRanks(widget.chart));
      setState(() {
        _songs = result.songs;
        _fetchedAt = result.fetchedAt;
        _chartDate = result.chartDate;
        _sourceLabel = result.sourceLabel;
        _isStale = result.isStale;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _play(int songIndex) {
    if (songIndex < 0 || songIndex >= _songs.length) return;
    context.read<PlayerBloc>().add(
      PlaySongEvent(
        song: _songs[songIndex],
        queue: _songs,
        queueIndex: songIndex,
      ),
    );
  }

  void _playShuffled() {
    if (_songs.isEmpty) return;
    final shuffled = [..._songs]..shuffle();
    context.read<PlayerBloc>().add(
      PlaySongEvent(song: shuffled.first, queue: shuffled, queueIndex: 0),
    );
  }

  String _formatFreshness() {
    final parts = <String>[];
    if (_isStale) {
      parts.add('Cached (Offline)');
    } else if (_fetchedAt != null) {
      final diff = DateTime.now().difference(_fetchedAt!);
      if (diff.inMinutes < 1) {
        parts.add('Updated just now');
      } else if (diff.inHours < 1) {
        parts.add('Updated ${diff.inMinutes}m ago');
      } else {
        parts.add('Updated ${diff.inHours}h ago');
      }
    }
    if (_chartDate != null && _chartDate!.isNotEmpty) {
      // RSS feeds often include a UTC timestamp and zone.
      final date = RegExp(
        r'^[A-Za-z]{3}, (\d{1,2} [A-Za-z]{3} \d{4}) ',
      ).firstMatch(_chartDate!);
      parts.add(date?.group(1) ?? _chartDate!);
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spec = context.prismSpec;
    final platformAccent = _getPlatformAccent(widget.chart.source);
    final entries = _visibleListEntries;
    final cover = _songs.isEmpty ? null : chartCover(_songs.first);

    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      appBar: AppBar(
        title: Text(
          chartSourceLabel(widget.chart.source),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          if (_songs.isNotEmpty)
            IconButton(
              tooltip: 'Rank changes',
              icon: const Icon(Icons.trending_up_rounded),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Rank changes'),
                  content: const Text(
                    '▲ Up   ▼ Down   → Unchanged\nNEW Entered   RE Re-entered\n— No previous rank yet\n\nChanges come from the provider or the last different chart saved on this device. Pull down to refresh.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
          if (_songs.isNotEmpty)
            IconButton(
              tooltip: 'Filter chart',
              onPressed: () {
                setState(() {
                  _searchVisible = !_searchVisible;
                  if (!_searchVisible) {
                    _searchQuery = '';
                    _searchController.clear();
                  }
                });
              },
              icon: Icon(
                _searchVisible ? Icons.close_rounded : Icons.search_rounded,
              ),
            ),
        ],
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: PrismListSkeleton(count: 8),
            )
          : _error != null
          ? PrismErrorState(
              message: _error,
              onRetry: () => _load(forceRefresh: true),
            )
          : _songs.isEmpty
          ? const PrismEmptyState(
              icon: Icons.bar_chart_rounded,
              message: 'No chart songs are available right now.',
            )
          : RefreshIndicator(
              onRefresh: () => _load(forceRefresh: true),
              color: platformAccent,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // ── Atmospheric Hero Header ─────────────────────
                  SliverToBoxAdapter(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  platformAccent.withValues(alpha: .19),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          width: 240,
                          height: 156,
                          child: IgnorePointer(
                            child: ShaderMask(
                              blendMode: BlendMode.dstIn,
                              shaderCallback: (rect) => LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: [
                                  PrismColors.onScrim.withValues(alpha: .68),
                                  Colors.transparent,
                                ],
                                stops: const [0, .65],
                              ).createShader(rect),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  RecordLandscape(
                                    seed: widget.chart.source.index,
                                    hue: platformAccent,
                                  ),
                                  if (cover != null && cover.isNotEmpty)
                                    ShaderMask(
                                      blendMode: BlendMode.dstIn,
                                      shaderCallback: (rect) =>
                                          const LinearGradient(
                                            colors: [
                                              Colors.transparent,
                                              PrismColors.onScrim,
                                            ],
                                            stops: [.35, 1],
                                          ).createShader(rect),
                                      child: PrismArtwork(
                                        url: cover,
                                        borderRadius: 0,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            PrismSpacing.gutter,
                            PrismSpacing.md,
                            PrismSpacing.gutter,
                            PrismSpacing.sm,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.chart.name,
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontFamily: 'serif',
                                  height: 1.08,
                                ),
                              ),
                              const SizedBox(height: PrismSpacing.xs),
                              Text(
                                widget.chart.description,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: PrismSpacing.sm),
                              Row(
                                children: [
                                  Icon(
                                    _isStale
                                        ? Icons.offline_pin_rounded
                                        : Icons.schedule_rounded,
                                    color: _isStale
                                        ? spec.warning
                                        : theme.colorScheme.primary,
                                    size: PrismIconSize.sm,
                                  ),
                                  const SizedBox(width: PrismSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      [
                                        '${_songs.length} songs',
                                        if (_formatFreshness().isNotEmpty)
                                          _formatFreshness(),
                                      ].join(' · '),
                                      style: theme.textTheme.labelMedium,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                _sourceLabel ??
                                    widget.chart.provenance ??
                                    chartSourceLabel(widget.chart.source),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: PrismSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: () => _play(0),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                      ),
                                      label: const Text('Play all'),
                                    ),
                                  ),
                                  const SizedBox(width: PrismSpacing.sm),
                                  IconButton.filledTonal(
                                    tooltip: 'Shuffle Play',
                                    onPressed: _playShuffled,
                                    icon: const Icon(Icons.shuffle_rounded),
                                  ),
                                ],
                              ),
                              if (_searchVisible)
                                TextField(
                                  controller: _searchController,
                                  autofocus: true,
                                  decoration: const InputDecoration(
                                    hintText: 'Filter songs or artists...',
                                  ),
                                  onChanged: (v) =>
                                      setState(() => _searchQuery = v),
                                ),
                              if (_isFiltering && entries.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(PrismSpacing.lg),
                                  child: Text('No matching tracks'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_hasPodium)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PrismSpacing.gutter,
                          vertical: PrismSpacing.sm,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: BlocBuilder<PlayerBloc, PlayerState>(
                              buildWhen: (a, b) =>
                                  a.currentSong?.playableId !=
                                      b.currentSong?.playableId ||
                                  a.isPlaying != b.isPlaying,
                              builder: (context, player) => Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final index in [1, 0, 2])
                                    Expanded(
                                      flex: index == 0 ? 12 : 10,
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          PrismSpacing.xs,
                                          index == 0 ? 0 : 20,
                                          PrismSpacing.xs,
                                          0,
                                        ),
                                        child: _PodiumCard(
                                          chart: widget.chart,
                                          song: _songs[index],
                                          rank: index + 1,
                                          accent: theme.colorScheme.primary,
                                          isPlaying:
                                              player.isPlaying &&
                                              player.currentSong?.playableId ==
                                                  _songs[index].playableId,
                                          onTap: () => _play(index),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // ── Ranked List (#4..#100 or Filtered) ──────────
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                    sliver: SliverList.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final song = entry.song;
                        final songIndex = entry.rank - 1;
                        final rank = chartRank(song, entry.rank);

                        return BlocBuilder<PlayerBloc, PlayerState>(
                          buildWhen: (prev, curr) =>
                              (prev.currentSong?.id == song.id) !=
                                  (curr.currentSong?.id == song.id) ||
                              (prev.isPlaying != curr.isPlaying &&
                                  curr.currentSong?.id == song.id),
                          builder: (context, playerState) {
                            return Row(
                              children: [
                                _buildRankBadge(
                                  theme,
                                  rank,
                                  platformAccent,
                                  song,
                                ),
                                Expanded(
                                  child: PrismSongTile(
                                    artwork: _ChartArtwork(
                                      chart: widget.chart,
                                      song: song,
                                    ),
                                    song: song,
                                    numbered: false,
                                    showOverflowAction: true,
                                    isPlaying:
                                        playerState.currentSong?.id == song.id,
                                    isPlayingPaused: !playerState.isPlaying,
                                    onTap: () => _play(songIndex),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildRankBadge(ThemeData theme, int rank, Color accent, Song song) {
    Color badgeColor;
    Color textColor;

    if (rank == 1) {
      badgeColor = PrismColors.medalGold;
      textColor = PrismColors.onColor(badgeColor);
    } else if (rank == 2) {
      badgeColor = PrismColors.medalSilver;
      textColor = PrismColors.onColor(badgeColor);
    } else if (rank == 3) {
      badgeColor = PrismColors.medalBronze;
      textColor = PrismColors.onColor(badgeColor);
    } else {
      badgeColor = Colors.transparent;
      textColor = theme.colorScheme.onSurfaceVariant;
    }

    return Container(
      width: 44,
      padding: const EdgeInsets.only(left: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          rank <= 3
              ? Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: badgeColor.withValues(alpha: 0.35),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      '$rank',
                      style: PrismText.tabular(
                        PrismText.overline(
                          context,
                        )?.copyWith(fontSize: 11, color: textColor),
                      ),
                    ),
                  ),
                )
              : Text(
                  '$rank',
                  textAlign: TextAlign.center,
                  style: PrismText.tabular(
                    theme.textTheme.labelMedium?.copyWith(color: textColor),
                  ),
                ),
          _Movement(song),
        ],
      ),
    );
  }
}

/// Top-3 card: big artwork, medal overlay, active-playing ring, title & artist.
class _PodiumCard extends StatelessWidget {
  const _PodiumCard({
    required this.chart,
    required this.song,
    required this.rank,
    required this.accent,
    required this.isPlaying,
    required this.onTap,
  });

  final Song song;
  final ChartDefinition chart;
  final int rank;
  final Color accent;
  final bool isPlaying;
  final VoidCallback onTap;

  Color get _medalColor => switch (rank) {
    1 => PrismColors.medalGold,
    2 => PrismColors.medalSilver,
    _ => PrismColors.medalBronze,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final medalColor = _medalColor;
    return InkWell(
      onTap: onTap,
      onLongPress: () => showPrismSongActions(context, song),
      child: SizedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: isPlaying
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(PrismRadius.lg),
                      border: Border.all(color: accent, width: 2),
                    )
                  : null,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PrismRadius.lg),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _ChartArtwork(chart: chart, song: song),
                    ),
                  ),
                  Positioned(
                    bottom: 4,
                    left: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: PrismColors.ink.withValues(alpha: .88),
                        borderRadius: BorderRadius.circular(PrismRadius.sm),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        child: _Movement(song, overlay: true),
                      ),
                    ),
                  ),
                  Positioned(
                    left: PrismSpacing.sm,
                    top: PrismSpacing.sm,
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: medalColor,
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(
                            color: PrismColors.scrim,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        '$rank',
                        style: PrismText.overline(context)?.copyWith(
                          fontSize: 12,
                          color: PrismColors.onColor(medalColor),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: PrismSpacing.sm,
                    top: PrismSpacing.sm,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PrismSpacing.xs + 2,
                        vertical: PrismSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: isPlaying ? accent : PrismColors.scrim,
                        borderRadius: BorderRadius.circular(PrismRadius.xs),
                      ),
                      child: Icon(
                        isPlaying
                            ? Icons.graphic_eq_rounded
                            : Icons.play_arrow_rounded,
                        size: PrismIconSize.sm,
                        color: isPlaying
                            ? PrismColors.onColor(accent)
                            : PrismColors.onScrim,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: PrismSpacing.sm + 2),
            Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: isPlaying ? accent : null,
              ),
            ),
            const SizedBox(height: PrismSpacing.xxs + 1),
            Row(
              children: [
                Icon(
                  Icons.verified_rounded,
                  size: PrismIconSize.xs - 2,
                  color: accent,
                ),
                const SizedBox(width: PrismSpacing.xs),
                Expanded(
                  child: Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Movement extends StatelessWidget {
  const _Movement(this.song, {this.overlay = false});
  final Song song;
  final bool overlay;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = chartMovement(song)?.replaceFirst('● ', '') ?? '—';
    final color = overlay
        ? PrismColors.onScrim
        : value.startsWith('▲')
        ? context.prismSpec.success
        : value.startsWith('▼')
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    return Tooltip(
      message: value == '—'
          ? 'No previous chart available'
          : 'Rank change $value',
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          style: theme.textTheme.labelSmall?.copyWith(color: color),
        ),
      ),
    );
  }
}

class _ChartArtwork extends StatefulWidget {
  const _ChartArtwork({required this.chart, required this.song});
  final Song song;
  final ChartDefinition chart;
  @override
  State<_ChartArtwork> createState() => _ChartArtworkState();
}

class _ChartArtworkState extends State<_ChartArtwork> {
  Timer? _delay;
  bool _retried = false;
  void _resolve([String? failed]) {
    _delay?.cancel();
    if (failed == null && chartCover(widget.song) != null) return;
    _delay = Timer(const Duration(milliseconds: 180), () {
      unawaited(
        ChartService.instance.resolveArtwork(
          widget.chart,
          widget.song,
          rejected: failed,
        ),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(_ChartArtwork old) {
    super.didUpdateWidget(old);
    if (old.song != widget.song || old.chart.id != widget.chart.id) {
      if (chartTrackKey(old.song) != chartTrackKey(widget.song)) {
        _retried = false;
      }
      _resolve();
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = chartCover(widget.song);
    if (url == null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(PrismRadius.sm),
        child: RecordLandscape(
          seed: chartTrackKey(widget.song).hashCode,
          hue: Theme.of(context).colorScheme.primary,
        ),
      );
    }
    return PrismArtwork(
      url: url,
      onLoadError: () {
        if (mounted && !_retried && chartCover(widget.song) == url) {
          _retried = true;
          _resolve(url);
        }
      },
    );
  }
}
