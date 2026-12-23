import 'package:flutter/material.dart';

import '../../blocs/search/search_event.dart';
import '../../theme/prism_theme.dart';

/// Pinned horizontal filter bar with borderless tonal pills and scroll edge fade.
class SearchCategoryBar extends StatelessWidget {
  const SearchCategoryBar({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final SearchFilter selected;
  final ValueChanged<SearchFilter> onSelect;

  static const _filters = [
    SearchFilter.all,
    SearchFilter.songs,
    SearchFilter.albums,
    SearchFilter.artists,
    SearchFilter.playlists,
    SearchFilter.videos,
    SearchFilter.downloads,
  ];

  static String _labelFor(SearchFilter filter) => switch (filter) {
        SearchFilter.all => 'All',
        SearchFilter.songs => 'Songs',
        SearchFilter.albums => 'Albums',
        SearchFilter.artists => 'Artists',
        SearchFilter.videos => 'Videos',
        SearchFilter.playlists => 'Playlists',
        SearchFilter.downloads => 'Downloaded',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final spec = context.prismSpec;

    return SizedBox(
      height: 44,
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          colors: [
            Colors.transparent,
            PrismColors.ink,
            PrismColors.ink,
            Colors.transparent,
          ],
          stops: [0.0, 0.03, 0.93, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.lg),
          itemCount: _filters.length,
          separatorBuilder: (_, __) => const SizedBox(width: PrismSpacing.sm),
          itemBuilder: (context, index) {
            final filter = _filters[index];
            final isSelected = filter == selected;

            return Center(
              child: ChoiceChip(
                label: Text(_labelFor(filter)),
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                selected: isSelected,
                selectedColor: spec.accentSoft,
                backgroundColor: scheme.surfaceContainerHigh,
                showCheckmark: false,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  PrismHaptics.selection();
                  onSelect(filter);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Persistent sliver delegate holding [SearchCategoryBar] pinned during scroll.
class PinnedCategoryBarDelegate extends SliverPersistentHeaderDelegate {
  final SearchFilter selected;
  final ValueChanged<SearchFilter> onSelect;

  const PinnedCategoryBarDelegate({
    required this.selected,
    required this.onSelect,
  });

  @override
  double get minExtent => 44.0;

  @override
  double get maxExtent => 44.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final theme = Theme.of(context);
    return Container(
      color: theme.scaffoldBackgroundColor.withValues(alpha: 0.96),
      alignment: Alignment.center,
      child: SearchCategoryBar(
        selected: selected,
        onSelect: onSelect,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant PinnedCategoryBarDelegate oldDelegate) {
    return oldDelegate.selected != selected;
  }
}
