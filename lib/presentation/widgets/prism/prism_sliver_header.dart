import 'package:flutter/material.dart';

import '../../theme/prism_theme.dart';
import 'prism_artwork.dart';

/// Unified artwork-tinted collapsible detail header for collection routes
/// (Albums, Playlists, Charts, Mixes, Liked, Downloads, Podcasts, History).
///
/// Uses tonal separation (zero outer card borders or neon glows), crisp
/// editorial typography, and a consistent Play + Shuffle + Actions bar.
class PrismSliverHeader extends StatelessWidget {
  const PrismSliverHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.metadata,
    this.eyebrow,
    this.artworkUrl,
    this.customMedia,
    this.icon,
    this.tintColor,
    this.isCircularArtwork = false,
    this.onPlayAll,
    this.onShuffle,
    this.isPlayActive = false,
    this.actions,
    this.headerActions,
    this.footer,
    this.expandedHeight = 300,
  });

  final String title;
  final String? subtitle;
  final String? metadata;
  final String? eyebrow;
  final String? artworkUrl;
  final Widget? customMedia;
  final IconData? icon;
  final Color? tintColor;
  final bool isCircularArtwork;
  final VoidCallback? onPlayAll;
  final VoidCallback? onShuffle;
  final bool isPlayActive;
  final List<Widget>? actions;
  final List<Widget>? headerActions;
  final Widget? footer;
  final double expandedHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final tint = tintColor ?? scheme.primary;
    final artSize = isCircularArtwork ? 148.0 : 144.0;

    return SliverAppBar(
      expandedHeight: expandedHeight,
      pinned: true,
      stretch: true,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      actions: [
        if (headerActions != null) ...headerActions!,
        if (onPlayAll != null)
          IconButton(
            tooltip: isPlayActive ? 'Pause' : 'Play',
            onPressed: onPlayAll,
            icon: Icon(
              isPlayActive ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
          ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(
                  tint.withValues(alpha: isDark ? 0.24 : 0.12),
                  scheme.surface,
                ),
                scheme.surface,
              ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                PrismSpacing.gutter,
                PrismSpacing.xxxl + PrismSpacing.md,
                PrismSpacing.gutter,
                PrismSpacing.md,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (customMedia != null)
                    SizedBox.square(dimension: artSize, child: customMedia)
                  else if (artworkUrl != null && artworkUrl!.isNotEmpty)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          isCircularArtwork ? PrismRadius.pill : PrismRadius.md,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: PrismColors.scrim.withValues(
                              alpha: isDark ? 0.42 : 0.16,
                            ),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: PrismArtwork(
                        url: artworkUrl!,
                        width: artSize,
                        height: artSize,
                        isCircular: isCircularArtwork,
                        borderRadius: isCircularArtwork
                            ? PrismRadius.pill
                            : PrismRadius.md,
                      ),
                    )
                  else
                    Container(
                      width: artSize,
                      height: artSize,
                      decoration: BoxDecoration(
                        color: tint.withValues(alpha: isDark ? 0.18 : 0.12),
                        borderRadius: BorderRadius.circular(
                          isCircularArtwork ? PrismRadius.pill : PrismRadius.md,
                        ),
                      ),
                      child: Icon(
                        icon ?? Icons.music_note_rounded,
                        size: PrismIconSize.xxl,
                        color: tint,
                      ),
                    ),
                  const SizedBox(height: PrismSpacing.md),
                  if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                    Text(
                      eyebrow!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PrismText.overline(context)?.copyWith(
                        color: tint,
                      ),
                    ),
                    const SizedBox(height: PrismSpacing.xs),
                  ],
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: PrismSpacing.xxs),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (metadata != null && metadata!.isNotEmpty) ...[
                    const SizedBox(height: PrismSpacing.xxs),
                    Text(
                      metadata!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: PrismText.tabular(
                        theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                  if (footer != null) ...[
                    const SizedBox(height: PrismSpacing.sm),
                    footer!,
                  ],
                  if (onPlayAll != null ||
                      onShuffle != null ||
                      (actions != null && actions!.isNotEmpty)) ...[
                    const SizedBox(height: PrismSpacing.md),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: PrismSpacing.sm,
                      runSpacing: PrismSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (onPlayAll != null)
                          FilledButton.icon(
                            onPressed: onPlayAll,
                            icon: Icon(
                              isPlayActive
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: PrismIconSize.md,
                            ),
                            label: Text(isPlayActive ? 'Pause' : 'Play'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(112, 44),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        if (onShuffle != null)
                          IconButton.filledTonal(
                            onPressed: onShuffle,
                            tooltip: 'Shuffle',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            icon: const Icon(
                              Icons.shuffle_rounded,
                              size: PrismIconSize.md,
                            ),
                          ),
                        if (actions != null) ...actions!,
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
