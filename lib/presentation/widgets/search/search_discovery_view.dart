import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/search/search_bloc.dart';
import '../../blocs/search/search_event.dart';
import '../../blocs/search/search_state.dart';
import '../../pages/genre_browse_page.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_dialog.dart';
import '../prism/record_landscape.dart';
import '../prism/prism_section_header.dart';

/// Discovery landing view rendered when search query is empty.
/// Recent search history chips, then genre tiles: quiet cards tinted by
/// one data hue each — the hue identifies the genre, the chrome stays
/// neutral so nearby artwork carries the colour.
class SearchDiscoveryView extends StatelessWidget {
  const SearchDiscoveryView({super.key, required this.onApplyQuery});

  final ValueChanged<String> onApplyQuery;

  static const _genreTitles = [
    'Telugu Hits',
    'Bollywood',
    'Tamil Beats',
    'Global Pop',
    'Lo-Fi & Chill',
    'Hip-Hop',
    'Rock & Metal',
    'Devotional',
  ];

  static const _genreHues = <String, Color>{
    'Telugu Hits': PrismColors.dataViolet,
    'Bollywood': PrismColors.dataPink,
    'Tamil Beats': PrismColors.dataBlue,
    'Global Pop': PrismColors.dataTeal,
    'Lo-Fi & Chill': PrismColors.dataAmber,
    'Hip-Hop': PrismColors.dataCoral,
    'Rock & Metal': PrismColors.dataSlate,
    'Devotional': PrismColors.dataOrange,
  };

  Color _hueFor(String title) =>
      _genreHues[title] ??
      // A genre outside the curated eight still gets a stable hue.
      PrismColors.dataHues[title.hashCode.abs() % PrismColors.dataHues.length];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SearchBloc, SearchState>(
      builder: (context, state) {
        final entries = state.historyEntries.isNotEmpty
            ? state.historyEntries
            : state.history.map((q) => {'query': q, 'id': q}).toList();

        final genres = _genreTitles;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entries.isNotEmpty) ...[
              PrismSectionHeader(
                title: 'Recent searches',
                actionLabel: 'Clear all',
                onAction: () {
                  showPrismConfirmDialog(
                    context: context,
                    title: 'Clear search history?',
                    message:
                        'All your recent search terms will be permanently removed.',
                    confirmLabel: 'Clear all',
                    isDestructive: true,
                    onConfirm: () => context.read<SearchBloc>().add(
                      const ClearHistoryEvent(),
                    ),
                  );
                },
                padding: const EdgeInsets.fromLTRB(
                  PrismSpacing.gutter,
                  PrismSpacing.lg,
                  PrismSpacing.gutter,
                  PrismSpacing.sm,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PrismSpacing.gutter,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: PrismSpacing.sm,
                    children: entries.take(8).map((entry) {
                      final query = entry['query'] ?? '';
                      final id = entry['id'] ?? query;

                      return InputChip(
                        avatar: Icon(
                          Icons.history_rounded,
                          size: PrismIconSize.sm,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        label: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            query,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        onPressed: () => onApplyQuery(query),
                        onDeleted: () => context.read<SearchBloc>().add(
                          RemoveFromHistoryEvent(id),
                        ),
                        deleteIconColor: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant,
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
            PrismSectionHeader(
              title: 'Browse categories',
              actionLabel: 'See all',
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GenreBrowsePage(),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(
                PrismSpacing.gutter,
                PrismSpacing.md,
                PrismSpacing.gutter,
                PrismSpacing.md + 2,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: genres.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: MediaQuery.sizeOf(context).width >= 700
                      ? 4
                      : 2,
                  mainAxisExtent:
                      58 + MediaQuery.textScalerOf(context).scale(36),
                  crossAxisSpacing: PrismSpacing.railGap,
                  mainAxisSpacing: PrismSpacing.railGap,
                ),
                itemBuilder: (context, index) {
                  final genre = genres[index];
                  return _GenreCard(
                    title: genre,
                    hue: _hueFor(genre),
                    onTap: () => onApplyQuery(genre),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GenreCard extends StatelessWidget {
  const _GenreCard({
    required this.title,
    required this.hue,
    required this.onTap,
  });

  final String title;
  final Color hue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final index = SearchDiscoveryView._genreTitles.indexOf(title);
    final radius = BorderRadius.circular(PrismRadius.md);
    final tint = Color.alphaBlend(
      hue.withValues(alpha: .38),
      theme.colorScheme.surfaceContainer,
    );
    const ink = PrismColors.onScrim;
    return Material(
      color: tint,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: RecordLandscape(seed: index, hue: hue),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      PrismColors.ink.withValues(alpha: .22),
                      Colors.transparent,
                      PrismColors.ink.withValues(alpha: .86),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: PrismSpacing.md,
              top: PrismSpacing.sm,
              child: Icon(
                switch (index) {
                  0 => Icons.music_note_rounded,
                  1 => Icons.movie_rounded,
                  2 => Icons.graphic_eq_rounded,
                  3 => Icons.public_rounded,
                  4 => Icons.nights_stay_rounded,
                  5 => Icons.headphones_rounded,
                  6 => Icons.bolt_rounded,
                  _ => Icons.auto_awesome_rounded,
                },
                size: PrismIconSize.md,
                color: ink,
              ),
            ),
            Positioned(
              left: PrismSpacing.md,
              right: PrismSpacing.sm,
              bottom: PrismSpacing.sm,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
