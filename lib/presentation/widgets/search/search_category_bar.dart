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

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: PrismSpacing.gutter),
      child: Row(
        spacing: PrismSpacing.xs,
        children: [
          for (final filter in _filters)
            ChoiceChip(
              label: Text(_labelFor(filter)),
              labelStyle: theme.textTheme.labelSmall?.copyWith(
                color: filter == selected
                    ? scheme.onPrimary
                    : scheme.onSurfaceVariant,
              ),
              selected: filter == selected,
              selectedColor: scheme.primary,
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
        ],
      ),
    );
  }
}

/// Persistent sliver delegate holding [SearchCategoryBar] pinned during scroll.
class PinnedCategoryBarDelegate extends SliverPersistentHeaderDelegate {
  final SearchFilter selected;
  final ValueChanged<SearchFilter> onSelect;

  final double extent;
  const PinnedCategoryBarDelegate({
    this.extent = 48,
    required this.selected,
    required this.onSelect,
  });

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    return Container(
      color: overlapsContent ? theme.colorScheme.surface : Colors.transparent,
      alignment: Alignment.center,
      child: SearchCategoryBar(selected: selected, onSelect: onSelect),
    );
  }

  @override
  bool shouldRebuild(covariant PinnedCategoryBarDelegate oldDelegate) {
    return oldDelegate.selected != selected || oldDelegate.extent != extent;
  }
}
