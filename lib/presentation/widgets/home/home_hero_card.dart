import 'package:flutter/material.dart';

import '../../../domain/entities/song.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_artwork.dart';

/// Featured hero card on Home with high-contrast scrim controls.
class HomeHeroCard extends StatelessWidget {
  const HomeHeroCard({
    super.key,
    required this.song,
    this.isLoading = false,
    this.featureTitle,
    this.masthead,
    this.eyebrow,
    this.onOpenMix,
    this.featureSubtitle,
    this.featureArtwork,
    this.covers = const [],
    this.mixCount = 1,
    this.mixIndex = 0,
    this.onMixChanged,
    required this.onPlay,
    required this.onShuffle,
  });

  final Song? song;
  final Widget? masthead;
  final Widget? eyebrow;
  final VoidCallback? onOpenMix;
  final String? featureTitle;
  final String? featureSubtitle;
  final String? featureArtwork;
  final List<String> covers;
  final int mixCount;
  final int mixIndex;
  final ValueChanged<int>? onMixChanged;
  final bool isLoading;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;

  static String _authenticBadge(Song song) {
    switch (song.source) {
      case MusicSource.local:
        return 'Offline';
      case MusicSource.jiosaavn:
      case MusicSource.youtube:
      case MusicSource.youtubeMusic:
      case MusicSource.spotify:
      case MusicSource.appleMusic:
        return 'Featured';
      case MusicSource.unknown:
        return 'Suggested';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final surface = scheme.surface;
    final title = song == null
        ? (isLoading ? 'Finding music…' : 'Discover music')
        : featureTitle ?? song!.title;
    final accent = Color.lerp(
      scheme.primary,
      dark ? PrismColors.accentDark : PrismColors.accentLight,
      .45,
    )!;
    final art = covers.where((url) => url.isNotEmpty).toSet().take(3).toList();
    if (art.isEmpty && (song?.thumbnailUrl.isNotEmpty ?? false)) {
      art.add(song!.thumbnailUrl);
    }
    final showCovers =
        art.isNotEmpty && MediaQuery.sizeOf(context).width >= 300;
    return GestureDetector(
      onHorizontalDragEnd: mixCount < 2
          ? null
          : (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() > 60) {
                onMixChanged?.call(
                  (mixIndex + (velocity < 0 ? 1 : -1)) % mixCount,
                );
              }
            },
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: surface)),
          if (featureArtwork != null)
            Positioned.fill(
              child: ExcludeSemantics(
                child: Image.asset(
                  featureArtwork!,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    surface.withValues(alpha: dark ? .82 : .94),
                    surface.withValues(alpha: dark ? .56 : .78),
                    surface.withValues(alpha: .04),
                  ],
                  stops: const [0, .36, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(.62, -.08),
                  radius: .88,
                  colors: [accent.withValues(alpha: .18), Colors.transparent],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    surface,
                    surface.withValues(alpha: .42),
                    Colors.transparent,
                    Colors.transparent,
                    surface,
                  ],
                  stops: const [0, .22, .4, .76, 1],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?masthead,
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenMix ?? onPlay,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PrismSpacing.gutter,
                    PrismSpacing.xs,
                    PrismSpacing.gutter,
                    0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (eyebrow != null)
                              eyebrow!
                            else if (song != null)
                              Text(
                                _authenticBadge(song!),
                                style: theme.textTheme.labelMedium,
                              ),
                            const SizedBox(height: PrismSpacing.xs),
                            AnimatedSwitcher(
                              duration: PrismMotion.baseOf(context),
                              child: FittedBox(
                                key: ValueKey(title),
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: title.length > 16
                                        ? 250
                                        : double.infinity,
                                  ),
                                  child: Text(
                                    title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.headlineLarge
                                        ?.copyWith(
                                          fontFamily: 'serif',
                                          height: 1.04,
                                          letterSpacing: -1,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: PrismSpacing.xs),
                            Text(
                              featureSubtitle ??
                                  song?.artist ??
                                  'Your music is loading',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface,
                                height: 1.32,
                              ),
                            ),
                            const SizedBox(height: PrismSpacing.sm),
                            Row(
                              children: [
                                Flexible(
                                  child: FilledButton.icon(
                                    onPressed: onPlay,
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: PrismIconSize.md,
                                    ),
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        featureTitle == null
                                            ? 'Play'
                                            : 'Play mix',
                                      ),
                                    ),
                                    style: FilledButton.styleFrom(
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: PrismSpacing.md,
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Shuffle all',
                                  onPressed: onShuffle,
                                  icon: const Icon(
                                    Icons.shuffle_rounded,
                                    size: PrismIconSize.md,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (showCovers) ...[
                        const SizedBox(width: PrismSpacing.sm),
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width * .36).clamp(
                            98.0,
                            194.0,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedSwitcher(
                                duration: PrismMotion.baseOf(context),
                                child: _RecordCover(
                                  key: ValueKey((mixIndex, art.first)),
                                  url: art.first,
                                ),
                              ),
                              if (mixCount > 1) _pager(context),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!showCovers && mixCount > 1)
                Align(alignment: Alignment.centerRight, child: _pager(context)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pager(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      label: 'Featured mix ${mixIndex + 1} of $mixCount',
      child: InkWell(
        onTap: () => onMixChanged?.call((mixIndex + 1) % mixCount),
        borderRadius: BorderRadius.circular(PrismRadius.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: PrismSpacing.md,
            horizontal: PrismSpacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < mixCount; i++)
                AnimatedContainer(
                  duration: PrismMotion.baseOf(context),
                  width: i == mixIndex ? 16 : 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: i == mixIndex ? ink : ink.withValues(alpha: .38),
                    borderRadius: BorderRadius.circular(PrismRadius.pill),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A printed sleeve and exposed vinyl share the mix's first cover.
class _RecordCover extends StatelessWidget {
  const _RecordCover({super.key, required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1.08,
        child: LayoutBuilder(
          builder: (context, box) {
            final side = box.maxWidth * .78;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: -box.maxWidth * .08,
                  top: side * .02,
                  child: Container(
                    width: side,
                    height: side,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: PrismColors.onScrim.withValues(alpha: .25),
                      ),
                      gradient: const SweepGradient(
                        colors: [
                          PrismColors.ink,
                          PrismColors.inkHighest,
                          PrismColors.ink,
                          PrismColors.inkLow,
                          PrismColors.inkHighest,
                          PrismColors.ink,
                        ],
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        for (final scale in [.55, .63, .71, .79, .87, .95])
                          Container(
                            width: side * scale,
                            height: side * scale,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                width: .6,
                                color: PrismColors.onScrim.withValues(
                                  alpha: .14,
                                ),
                              ),
                            ),
                          ),
                        Container(
                          width: side * .43,
                          height: side * .43,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: scheme.primary,
                          ),
                          child: Center(
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: PrismColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: side * .09,
                  child: Transform.rotate(
                    angle: -.085,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(PrismRadius.sm),
                        boxShadow: const [
                          BoxShadow(
                            color: PrismColors.scrim,
                            blurRadius: 12,
                            offset: Offset(3, 6),
                          ),
                        ],
                      ),
                      child: PrismArtwork(
                        url: url,
                        width: side,
                        height: side,
                        borderRadius: PrismRadius.sm,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The leading sleeve always belongs to the first track in the mix.
class MixSleeves extends StatelessWidget {
  const MixSleeves({super.key, required this.urls});
  final List<String> urls;
  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1.08,
        child: LayoutBuilder(
          builder: (context, box) {
            final side = box.maxWidth * .79;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (int i = urls.length - 1; i >= 0; i--)
                  Positioned(
                    left: box.maxWidth * (.02 + i * .09),
                    top: box.maxHeight * (.115 - i * .05),
                    child: Transform.rotate(
                      angle: -.075 + i * .145,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(PrismRadius.md),
                          boxShadow: [
                            BoxShadow(
                              color: PrismColors.scrim.withValues(alpha: .26),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: PrismArtwork(
                          url: urls[i],
                          width: side,
                          height: side,
                          borderRadius: PrismRadius.md,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Utility strip straight under the hero: the four destinations people
/// actually open, as one row of quiet tiles.
class HomeQuickAccessStrip extends StatelessWidget {
  const HomeQuickAccessStrip({
    super.key,
    required this.likedCount,
    required this.downloadCount,
    required this.onOpenLiked,
    required this.onOpenDownloads,
    required this.onOpenRecent,
    required this.onOpenStats,
  });

  final int likedCount;
  final int downloadCount;
  final VoidCallback onOpenLiked;
  final VoidCallback onOpenDownloads;
  final VoidCallback onOpenRecent;
  final VoidCallback onOpenStats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spec = context.prismSpec;
    final tiles = [
      (
        icon: Icons.favorite_rounded,
        label: 'Liked',
        meta: '$likedCount songs',
        onTap: onOpenLiked,
      ),
      (
        icon: Icons.download_rounded,
        label: 'Offline',
        meta: '$downloadCount saved',
        onTap: onOpenDownloads,
      ),
      (
        icon: Icons.history_rounded,
        label: 'Recent',
        meta: 'History',
        onTap: onOpenRecent,
      ),
      (
        icon: Icons.leaderboard_rounded,
        label: 'Stats',
        meta: 'Rotation',
        onTap: onOpenStats,
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: PrismSpacing.sm),
          Expanded(
            child: Material(
              color: theme.colorScheme.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PrismRadius.md),
                side: BorderSide(color: spec.hairline),
              ),
              child: InkWell(
                onTap: () {
                  PrismHaptics.selection();
                  tiles[i].onTap();
                },
                borderRadius: BorderRadius.circular(PrismRadius.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PrismSpacing.sm + 2,
                    vertical: PrismSpacing.sm + 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tiles[i].icon,
                        size: PrismIconSize.md,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: PrismSpacing.xs + 2),
                      Text(
                        tiles[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        tiles[i].meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PrismText.tabular(
                          theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
