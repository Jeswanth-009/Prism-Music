import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/services/podcast_service.dart';
import '../../domain/entities/podcast.dart';
import '../blocs/player/player_bloc.dart';
import '../blocs/player/player_event.dart';
import '../theme/prism_theme.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/prism_states.dart';

/// Page displaying a podcast series and its streamable episodes.
class PodcastDetailPage extends StatefulWidget {
  final Podcast podcast;

  const PodcastDetailPage({super.key, required this.podcast});

  @override
  State<PodcastDetailPage> createState() => _PodcastDetailPageState();
}

class _PodcastDetailPageState extends State<PodcastDetailPage> {
  List<PodcastEpisode> _episodes = [];
  bool _isLoading = true;
  String? _error;
  late bool _isSubscribed;

  @override
  void initState() {
    super.initState();
    _isSubscribed = PodcastService.instance.isSubscribed(widget.podcast.id);
    _loadEpisodes();
  }

  Future<void> _loadEpisodes() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      await PodcastService.instance.initialize();
      final eps = await PodcastService.instance.fetchEpisodes(widget.podcast);
      if (mounted) {
        setState(() {
          _episodes = eps;
          _isSubscribed = PodcastService.instance.isSubscribed(
            widget.podcast.id,
          );
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleSubscription() async {
    if (_isSubscribed) {
      await PodcastService.instance.unsubscribe(widget.podcast.id);
    } else {
      await PodcastService.instance.subscribe(widget.podcast);
    }
    if (mounted) {
      setState(() {
        _isSubscribed = !_isSubscribed;
      });
    }
  }

  void _playEpisode(PodcastEpisode episode) {
    final song = PodcastService.instance.episodeToSong(episode);
    final savedPosition = PodcastService.instance.getEpisodeProgress(
      episode.id,
    );
    final position = savedPosition > Duration.zero
        ? savedPosition
        : episode.playbackPosition;
    final resumePosition =
        !episode.isCompleted &&
            position > Duration.zero &&
            (episode.duration == Duration.zero || position < episode.duration)
        ? position
        : null;
    context.read<PlayerBloc>().add(
      PlaySongEvent(
        song: song,
        userInitiated: true,
        initialPosition: resumePosition,
      ),
    );
  }

  String _formatDuration(Duration d) {
    if (d == Duration.zero) return '';
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      appBar: AppBar(title: Text(widget.podcast.title), elevation: 0),
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: PrismSpacing.md),
                  child: Container(
                    padding: const EdgeInsets.all(PrismSpacing.gutter),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          theme.colorScheme.primaryContainer.withValues(
                            alpha: .46,
                          ),
                          theme.colorScheme.surface,
                        ],
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(PrismRadius.lg),
                          child: widget.podcast.artworkUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: widget.podcast.artworkUrl,
                                  width: 104,
                                  height: 104,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    color:
                                        theme.colorScheme.surfaceContainerHigh,
                                  ),
                                  errorWidget: (_, __, ___) => Container(
                                    color:
                                        theme.colorScheme.surfaceContainerHigh,
                                    child: Icon(
                                      Icons.podcasts_rounded,
                                      size: PrismIconSize.xl,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                )
                              : Container(
                                  width: 104,
                                  height: 104,
                                  color: theme.colorScheme.surfaceContainerHigh,
                                  child: Icon(
                                    Icons.podcasts_rounded,
                                    size: PrismIconSize.xl,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                        ),
                        const SizedBox(width: PrismSpacing.lg),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.podcast.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontFamily: 'serif',
                                ),
                              ),
                              const SizedBox(height: PrismSpacing.xs),
                              Text(
                                widget.podcast.author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: PrismSpacing.md),
                              FilledButton.icon(
                                onPressed: _toggleSubscription,
                                icon: Icon(
                                  _isSubscribed
                                      ? Icons.check_rounded
                                      : Icons.bookmark_add_rounded,
                                  size: PrismIconSize.sm,
                                ),
                                label: Text(
                                  _isSubscribed ? 'Subscribed' : 'Subscribe',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _isSubscribed
                                      ? theme.colorScheme.surfaceContainerHigh
                                      : theme.colorScheme.primary,
                                  foregroundColor: _isSubscribed
                                      ? theme.colorScheme.onSurface
                                      : context.prismSpec.onAccent,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: PrismSpacing.lg,
                                    vertical: PrismSpacing.xs + 2,
                                  ),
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
              if (widget.podcast.description.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PrismSpacing.gutter,
                    ),
                    child: Text(
                      widget.podcast.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Row(
                    children: [
                      Text(
                        'Episodes',
                        style: PrismText.overline(
                          context,
                        )?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const Spacer(),
                      if (_episodes.isNotEmpty)
                        Text(
                          '${_episodes.length} episodes',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: PrismErrorState(
                    title: 'Could not load episodes',
                    message: _error,
                    onRetry: _loadEpisodes,
                  ),
                )
              else if (_episodes.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.podcasts_rounded,
                          size: PrismIconSize.xxl,
                          color: theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No episodes available in this feed',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  sliver: SliverList.separated(
                    itemCount: _episodes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final ep = _episodes[index];
                      final durationText = _formatDuration(ep.duration);

                      return Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? PrismColors.onScrim.withValues(alpha: 0.04)
                              : PrismColors.scrim.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          onTap: () => _playEpisode(ep),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          title: Text(
                            ep.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  if (durationText.isNotEmpty) ...[
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 12,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      durationText,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  if (ep.playbackPosition > Duration.zero) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(
                                          PrismRadius.xs - 2,
                                        ),
                                      ),
                                      child: Text(
                                        'In Progress',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: theme.colorScheme.primary,
                                            ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (ep.playbackPosition > Duration.zero &&
                                  ep.duration > Duration.zero) ...[
                                const SizedBox(height: PrismSpacing.xs + 2),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    PrismRadius.pill,
                                  ),
                                  child: LinearProgressIndicator(
                                    minHeight: 2,
                                    value:
                                        (ep.playbackPosition.inMilliseconds /
                                                ep.duration.inMilliseconds)
                                            .clamp(0.0, 1.0),
                                    color: theme.colorScheme.primary,
                                    backgroundColor: theme
                                        .colorScheme
                                        .surfaceContainerHighest,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          trailing: IconButton(
                            tooltip: 'Play ${ep.title}',
                            icon: Icon(
                              Icons.play_circle_fill_rounded,
                              size: 36,
                              color: theme.colorScheme.primary,
                            ),
                            onPressed: () => _playEpisode(ep),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
