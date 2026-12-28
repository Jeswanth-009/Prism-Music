import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/services/chart_cover_resolver.dart';
import '../../../core/services/chart_service.dart';
import '../../../core/services/curated_playlists.dart';
import '../../theme/prism_theme.dart';
import '../common/bouncing_tap_widget.dart';
import '../prism/prism_chart_chip.dart';

/// Lead artwork with a provider-coloured chart behind it while loading or offline.
class HomeChartCoverTile extends StatefulWidget {
  const HomeChartCoverTile({
    super.key,
    required this.chart,
    required this.accent,
    required this.onTap,
  });

  final ChartDefinition chart;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<HomeChartCoverTile> createState() => _HomeChartCoverTileState();
}

class _HomeChartCoverTileState extends State<HomeChartCoverTile> {
  String? _cover;
  ChartResult? _cached;
  bool _started = false;
  StreamSubscription<String>? _updateSub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _refreshLocal();
    _updateSub = ChartService.instance.updates.listen((id) {
      if (id == widget.chart.id && mounted) {
        _refreshLocal();
      }
    });
    if (_cover == null) {
      _resolveCover();
    }
  }

  @override
  void didUpdateWidget(covariant HomeChartCoverTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chart.id != oldWidget.chart.id) {
      _cover = null;
      _cached = null;
      _refreshLocal();
      if (_cover == null) {
        _resolveCover();
      }
    }
  }

  void _resolveCover() {
    final targetId = widget.chart.id;
    unawaited(
      ChartCoverResolver.resolve(widget.chart)
          .then((url) {
            if (!mounted || widget.chart.id != targetId) return;
            if (url == null || url == _cover) return;
            setState(() {
              _cover = url;
              _cached = ChartService.instance.peekCachedChart(widget.chart);
            });
          })
          .catchError((_) {}),
    );
  }

  void _refreshLocal() {
    final cover = ChartCoverResolver.peek(widget.chart);
    final cached = ChartService.instance.peekCachedChart(widget.chart);
    if (mounted) {
      setState(() {
        _cover = cover ?? _cover;
        _cached = cached;
      });
    }
  }

  @override
  void dispose() {
    if (_updateSub != null) unawaited(_updateSub!.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spec = context.prismSpec;
    final leader = _cached?.songs.firstOrNull;
    final artwork = leader?.thumbnails.best ?? leader?.thumbnailUrl;
    final cover = artwork != null && artwork.isNotEmpty ? artwork : _cover;
    return BouncingTapWidget(
      onTap: widget.onTap,
      child: Container(
        width: (MediaQuery.sizeOf(context).width - 72).clamp(244.0, 360.0),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            widget.accent.withValues(alpha: 0.14),
            theme.colorScheme.surfaceContainer,
          ),
          borderRadius: BorderRadius.circular(PrismRadius.lg),
          border: Border.all(color: spec.hairline),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PrismRadius.lg),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [widget.accent, PrismColors.ink],
                  ),
                ),
              ),
              Positioned(
                top: PrismSpacing.md,
                right: PrismSpacing.gutter,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final bar in [
                      22.0,
                      38.0,
                      30.0,
                      48.0,
                      62.0,
                      52.0,
                      74.0,
                    ])
                      Container(
                        width: 14,
                        height: bar,
                        margin: const EdgeInsets.only(left: PrismSpacing.xs),
                        decoration: BoxDecoration(
                          color: PrismColors.onScrim.withValues(alpha: .42),
                          borderRadius: BorderRadius.circular(PrismRadius.sm),
                        ),
                      ),
                  ],
                ),
              ),
              if (cover != null)
                CachedNetworkImage(
                  imageUrl: cover,
                  fit: BoxFit.cover,
                  memCacheWidth: 512,
                  fadeInDuration: PrismMotion.baseOf(context),
                  errorWidget: (_, __, ___) => const SizedBox.shrink(),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      PrismColors.ink,
                      PrismColors.ink.withValues(alpha: .94),
                      Colors.transparent,
                    ],
                    stops: const [0, .39, .78],
                  ),
                ),
              ),
              Positioned(
                left: PrismSpacing.md,
                right: PrismSpacing.md,
                bottom: PrismSpacing.md,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: widget.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: PrismSpacing.xs + 1),
                        Expanded(
                          child: Text(
                            chartSourceLabel(widget.chart.source).toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PrismText.overline(context)?.copyWith(
                              color: PrismColors.onScrim.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: PrismColors.onScrim,
                        ),
                      ],
                    ),
                    const SizedBox(height: PrismSpacing.xxs + 1),
                    Text(
                      widget.chart.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: PrismColors.onScrim,
                      ),
                    ),
                    if (_cached != null && _cached!.songs.isNotEmpty) ...[
                      const SizedBox(height: PrismSpacing.xxs),
                      Text(
                        '#1 · ${_cached!.songs.first.title} — ${_cached!.songs.first.artist}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: PrismColors.onScrim.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flat mix tile for curated playlists.
class HomeCuratedMixTile extends StatelessWidget {
  const HomeCuratedMixTile({
    super.key,
    required this.playlist,
    required this.onTap,
  });

  final CuratedPlaylist playlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hue = playlist.gradient.first;
    return SizedBox(
      width: 180,
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(PrismRadius.md),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                for (final c in playlist.gradient)
                  Color.alphaBlend(
                    c.withValues(alpha: .23),
                    scheme.surfaceContainer,
                  ),
              ],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                Positioned(
                  right: -16,
                  bottom: -18,
                  child: Transform.rotate(
                    angle: -.22,
                    child: Icon(
                      playlist.icon,
                      size: 96,
                      color: hue.withValues(alpha: .24),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(PrismSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [playlist.category, ?playlist.seasonalTag].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                      const Spacer(),
                      Text(
                        playlist.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontFamily: 'serif',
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
    );
  }
}

/// Prompt tile linking to listening history.
class HomeHistoryPrompt extends StatelessWidget {
  const HomeHistoryPrompt({
    super.key,
    required this.hasHistory,
    required this.onTap,
  });

  final bool hasHistory;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Icon(Icons.history_rounded, color: theme.colorScheme.primary),
      title: Text(
        hasHistory
            ? 'Listening history'
            : 'Your listening history will appear here',
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}
