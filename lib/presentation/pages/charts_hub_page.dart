import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../blocs/player/player.dart';
import '../widgets/prism/discovery_header.dart';
import '../widgets/prism/record_landscape.dart';
import '../widgets/prism/prism_artwork.dart';

import '../../core/services/chart_cover_resolver.dart';
import '../../core/services/chart_service.dart';
import '../../core/services/settings_service.dart';
import '../theme/prism_theme.dart';
import '../widgets/common/shell_insets.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/prism_chart_chip.dart';
import '../widgets/prism/prism_states.dart';
import 'chart_page.dart';

/// Charts Hub — live editorial leaderboards tailored to the user's region
/// and preferred music languages.
class ChartsHubPage extends StatefulWidget {
  final bool embedded;

  const ChartsHubPage({super.key, this.embedded = false});

  @override
  State<ChartsHubPage> createState() => _ChartsHubPageState();
}

class _ChartsHubPageState extends State<ChartsHubPage> {
  final _settings = SettingsService.instance;
  ChartSource? _selectedPlatform; // null = All
  StreamSubscription<String>? _updatesSub;

  static const _featuredOrder = [
    ChartSource.appleMusic,
    ChartSource.billboard,
    ChartSource.spotify,
    ChartSource.youtube,
  ];

  static const _availableChartLanguages = [
    'English',
    'Hindi',
    'Tamil',
    'Telugu',
    'Punjabi',
    'Bhojpuri',
    'Haryanvi',
    'Malayalam',
    'Kannada',
    'Marathi',
    'Bengali',
    'Korean',
    'Japanese',
    'Spanish',
  ];

  @override
  void initState() {
    super.initState();
    _updatesSub = ChartService.instance.updates.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _updatesSub?.cancel();
    super.dispose();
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

  Future<void> _refreshAll() async {
    await ChartService.instance.syncFlagshipCharts(forceRefresh: true);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    List<ChartDefinition> charts;
    String? error;
    try {
      charts = ChartService.getAvailableCharts(
        _settings.countryCode,
        _settings.selectedCountry.name,
        preferredLanguages: _settings.preferredLanguages,
      );
    } catch (e) {
      charts = const [];
      error = e.toString();
    }

    final filteredCharts = _selectedPlatform == null
        ? charts
        : charts.where((c) => c.source == _selectedPlatform).toList();

    final theme = Theme.of(context);
    final spec = context.prismSpec;

    final featured = <ChartDefinition>[];
    if (_selectedPlatform == null) {
      for (final source in _featuredOrder) {
        final choices = charts.where((c) => c.source == source);
        final match =
            choices
                .where((c) => c.region == _settings.countryCode.toUpperCase())
                .firstOrNull ??
            choices.firstOrNull;
        if (match != null) featured.add(match);
      }
    }

    final groups = <ChartSource, List<ChartDefinition>>{};
    for (final chart in filteredCharts) {
      groups.putIfAbsent(chart.source, () => []).add(chart);
    }

    final langs = _settings.preferredLanguages;
    final langLabel = langs.isEmpty
        ? 'Languages'
        : langs.length == 1
        ? langs.first
        : '${langs.first} +${langs.length - 1}';

    final body = SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refreshAll,
        color: theme.colorScheme.primary,
        child: CustomScrollView(
          key: const PageStorageKey('charts_hub'),
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // ── Header ──────────────────────────────────────────────
            SliverToBoxAdapter(
              child: DiscoveryHeader(
                title: 'Charts',
                variant: 2,
                action: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width:
                          MediaQuery.sizeOf(context).width < 345 ||
                              MediaQuery.textScalerOf(context).scale(14) > 16
                          ? 32
                          : 114,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _LiveSyncPill(spec: spec),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh live charts',
                      onPressed: _refreshAll,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                PrismSpacing.gutter,
                0,
                PrismSpacing.gutter,
                PrismSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: PrismSpacing.sm,
                      runSpacing: PrismSpacing.xs + 2,
                      children: [
                        InkWell(
                          onTap: () => _showCountryPicker(context),
                          borderRadius: BorderRadius.circular(PrismRadius.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: PrismSpacing.sm + 2,
                              vertical: PrismSpacing.xs + 2,
                            ),
                            decoration: BoxDecoration(
                              color: spec.accentSoft,
                              borderRadius: BorderRadius.circular(
                                PrismRadius.pill,
                              ),
                              border: Border.all(color: spec.hairline),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _RegionBadge(
                                  code: _settings.selectedCountry.code,
                                  hue: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: PrismSpacing.xs + 2),
                                Text(
                                  _settings.selectedCountry.name,
                                  style: theme.textTheme.labelLarge,
                                ),
                                const SizedBox(width: PrismSpacing.xs),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: PrismIconSize.sm,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => _showLanguagePicker(context),
                          borderRadius: BorderRadius.circular(PrismRadius.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: PrismSpacing.sm + 2,
                              vertical: PrismSpacing.xs + 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(
                                PrismRadius.pill,
                              ),
                              border: Border.all(color: spec.hairline),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.translate_rounded,
                                  size: PrismIconSize.sm,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: PrismSpacing.xs + 2),
                                Text(
                                  langLabel,
                                  style: theme.textTheme.labelLarge,
                                ),
                                const SizedBox(width: PrismSpacing.xs),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: PrismIconSize.sm,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ── Provider filters ────────────────────────────────────
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: PrismSpacing.gutter,
                  ),
                  children: [
                    _buildFilterPill(
                      theme: theme,
                      label: 'All Charts',
                      isSelected: _selectedPlatform == null,
                      onTap: () => setState(() => _selectedPlatform = null),
                    ),
                    _buildFilterPill(
                      theme: theme,
                      label: 'Apple Music',
                      accentColor: PrismColors.brandApple,
                      isSelected: _selectedPlatform == ChartSource.appleMusic,
                      onTap: () => setState(
                        () => _selectedPlatform = ChartSource.appleMusic,
                      ),
                    ),
                    _buildFilterPill(
                      theme: theme,
                      label: 'Spotify',
                      accentColor: PrismColors.brandSpotify,
                      isSelected: _selectedPlatform == ChartSource.spotify,
                      onTap: () => setState(
                        () => _selectedPlatform = ChartSource.spotify,
                      ),
                    ),
                    _buildFilterPill(
                      theme: theme,
                      label: 'YouTube Music',
                      accentColor: PrismColors.brandYouTube,
                      isSelected: _selectedPlatform == ChartSource.youtube,
                      onTap: () => setState(
                        () => _selectedPlatform = ChartSource.youtube,
                      ),
                    ),
                    _buildFilterPill(
                      theme: theme,
                      label: 'Billboard',
                      accentColor: PrismColors.brandBillboard,
                      isSelected: _selectedPlatform == ChartSource.billboard,
                      onTap: () => setState(
                        () => _selectedPlatform = ChartSource.billboard,
                      ),
                    ),
                    _buildFilterPill(
                      theme: theme,
                      label: 'Kworb WW',
                      accentColor: PrismColors.dataTeal,
                      isSelected: _selectedPlatform == ChartSource.kworb,
                      onTap: () =>
                          setState(() => _selectedPlatform = ChartSource.kworb),
                    ),
                  ],
                ),
              ),
            ),

            if (error != null || filteredCharts.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: PrismErrorState(
                  title: 'Could not load charts',
                  message:
                      error ??
                      'No charts found for this platform in ${_settings.selectedCountry.name}. Tap to reload.',
                  onRetry: _refreshAll,
                ),
              )
            else ...[
              // ── Featured countdowns ───────────────────────────────
              if (featured.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    PrismSpacing.gutter,
                    PrismSpacing.md,
                    PrismSpacing.gutter,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final columns = box.maxWidth >= 740 ? 2 : 1;
                        return Wrap(
                          spacing: PrismSpacing.sm,
                          runSpacing: PrismSpacing.sm,
                          children: [
                            for (final chart in featured)
                              SizedBox(
                                width:
                                    (box.maxWidth -
                                        (columns - 1) * PrismSpacing.sm) /
                                    columns,
                                child: _FeaturedChartCard(
                                  key: ValueKey(chart.id),
                                  chart: chart,
                                  accent: _getPlatformAccent(chart.source),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ChartPage(chart: chart),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              // ── Leaderboard, grouped by provider ──────────────────
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  PrismSpacing.gutter,
                  PrismSpacing.xl,
                  PrismSpacing.gutter,
                  widget.embedded
                      ? ShellInsets.mainShellBottomPadding(context)
                      : PrismSpacing.xxxl,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in groups.entries) ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            top: PrismSpacing.lg,
                            bottom: PrismSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _getPlatformAccent(entry.key),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: PrismSpacing.xs + 2),
                              Text(
                                chartSourceLabel(entry.key).toUpperCase(),
                                style: PrismText.overline(context)?.copyWith(
                                  color: _getPlatformAccent(entry.key),
                                ),
                              ),
                              const SizedBox(width: PrismSpacing.sm),
                              Expanded(
                                child: Text(
                                  '${entry.value.length} charts',
                                  style: PrismText.tabular(
                                    theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final chart in entry.value)
                          _ChartRow(
                            key: ValueKey(chart.id),
                            chart: chart,
                            accent: _getPlatformAccent(chart.source),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChartPage(chart: chart),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (widget.embedded) return body;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Charts'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      body: body,
    );
  }

  void _showLanguagePicker(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _settings.preferredLanguages.toSet();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PrismRadius.xl),
        ),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(PrismRadius.xs),
                        ),
                      ),
                    ),
                    const SizedBox(height: PrismSpacing.md),
                    Text('Chart Languages', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Only charts matching your selected languages will be shown.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: PrismSpacing.md),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _availableChartLanguages.map((lang) {
                        final isOn = selected.contains(lang);
                        return FilterChip(
                          label: Text(lang),
                          selected: isOn,
                          onSelected: (val) {
                            setModalState(() {
                              if (val) {
                                selected.add(lang);
                              } else {
                                selected.remove(lang);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: PrismSpacing.lg),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () {
                            setModalState(selected.clear);
                          },
                          child: const Text('Clear all'),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () async {
                            await _settings.setPreferredLanguages(
                              selected.toList(),
                            );
                            unawaited(
                              ChartService.instance.onPreferencesChanged(),
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) setState(() {});
                          },
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCountryPicker(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PrismRadius.xl),
        ),
      ),
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = supportedCountries
                .where(
                  (c) =>
                      c.name.toLowerCase().contains(query.toLowerCase()) ||
                      c.code.toLowerCase().contains(query.toLowerCase()),
                )
                .toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.65,
              minChildSize: 0.4,
              maxChildSize: 0.9,
              expand: false,
              builder: (_, scrollController) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 36,
                              height: 4,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.outlineVariant,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: PrismSpacing.md),
                          Text(
                            'Select Music Region',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: PrismSpacing.sm),
                          TextField(
                            decoration: InputDecoration(
                              hintText: 'Search countries...',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 20,
                              ),
                              isDense: true,
                              filled: true,
                              fillColor: theme.colorScheme.surfaceContainerHigh,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  PrismRadius.md,
                                ),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onChanged: (val) {
                              setModalState(() {
                                query = val;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: filtered.length,
                        itemBuilder: (context, idx) {
                          final c = filtered[idx];
                          final isSelected = c.code == _settings.countryCode;
                          return ListTile(
                            leading: _RegionBadge(
                              code: c.code,
                              hue: theme.colorScheme.primary,
                            ),
                            title: Text(
                              c.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: isSelected
                                    ? theme.colorScheme.primary
                                    : null,
                              ),
                            ),
                            trailing: isSelected
                                ? Icon(
                                    Icons.check_rounded,
                                    color: theme.colorScheme.primary,
                                  )
                                : null,
                            onTap: () async {
                              await _settings.setCountryCode(c.code);
                              unawaited(
                                ChartService.instance.onPreferencesChanged(),
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (mounted) setState(() {});
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildFilterPill({
    required ThemeData theme,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Color? accentColor,
  }) {
    final activeColor = accentColor ?? theme.colorScheme.primary;
    final spec = context.prismSpec;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: PrismMotion.fastOf(context),
        curve: PrismMotion.curve,
        margin: const EdgeInsets.only(right: PrismSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: PrismSpacing.md + 2,
          vertical: PrismSpacing.xs + 3,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? spec.accentSoft
              : theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(PrismRadius.pill),
          border: Border.all(
            color: isSelected
                ? activeColor.withValues(alpha: 0.6)
                : Colors.transparent,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (accentColor != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: PrismSpacing.xs + 2),
            ],
            Text(
              label,
              style: PrismText.overline(context)?.copyWith(
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reactive sync status indicator reflecting real live/cached/syncing state.
class _LiveSyncPill extends StatelessWidget {
  const _LiveSyncPill({required this.spec});

  final PrismSpec spec;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<ChartSyncStatus>(
      valueListenable: ChartService.instance.syncStatus,
      builder: (context, status, _) {
        final (
          IconData icon,
          Color color,
          String label,
        ) = switch (status.state) {
          ChartSyncState.syncing => (
            Icons.sync_rounded,
            theme.colorScheme.primary,
            'Syncing Live…',
          ),
          ChartSyncState.live => (
            Icons.sensors_rounded,
            spec.success,
            'Live Feeds',
          ),
          ChartSyncState.degraded => (
            Icons.warning_amber_rounded,
            spec.warning,
            'Partial Live',
          ),
          ChartSyncState.cached => (
            Icons.offline_pin_rounded,
            theme.colorScheme.onSurfaceVariant,
            'Cached',
          ),
          ChartSyncState.idle => (
            Icons.sensors_rounded,
            spec.success,
            'Live Feeds',
          ),
        };

        if (MediaQuery.textScalerOf(context).scale(14) > 16 ||
            MediaQuery.sizeOf(context).width < 345) {
          return Tooltip(
            message: label,
            child: Icon(icon, color: color, semanticLabel: label),
          );
        }
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: PrismSpacing.sm + 2,
            vertical: PrismSpacing.xs + 3,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(PrismRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: PrismIconSize.sm, color: color),
              const SizedBox(width: PrismSpacing.xs + 2),
              Text(
                label,
                style: PrismText.overline(context)?.copyWith(color: color),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Flagship countdown card with live #1 artwork backdrop and live #1 preview.
class _FeaturedChartCard extends StatefulWidget {
  const _FeaturedChartCard({
    super.key,
    required this.chart,
    required this.accent,
    required this.onTap,
  });

  final ChartDefinition chart;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_FeaturedChartCard> createState() => _FeaturedChartCardState();
}

class _FeaturedChartCardState extends State<_FeaturedChartCard> {
  String? _cover;

  @override
  void initState() {
    super.initState();
    _cover = ChartCoverResolver.peek(widget.chart);
    if (_cover == null) {
      ChartCoverResolver.resolve(widget.chart).then((url) {
        if (mounted && url != null && url != _cover) {
          setState(() => _cover = url);
        }
      });
    }
  }

  bool _pending = false;
  Future<void> _play() async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      final service = ChartService.instance;
      final result =
          service.peekCachedChart(widget.chart) ??
          await service
              .getChartResult(widget.chart)
              .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (result.songs.isEmpty) {
        widget.onTap();
        return;
      }
      context.read<PlayerBloc>().add(
        PlaySongEvent(
          song: result.songs.first,
          queue: result.songs,
          queueIndex: 0,
        ),
      );
    } catch (_) {
      if (mounted) widget.onTap();
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chart = widget.chart;
    final cached = ChartService.instance.peekCachedChart(chart);
    final lead = cached?.songs.firstOrNull;
    final art = ChartService.instance.peekCachedTopArtwork(chart) ?? _cover;
    final accent = widget.accent;
    final radius = BorderRadius.circular(PrismRadius.lg);
    return Material(
      color: PrismColors.ink,
      clipBehavior: Clip.antiAlias,
      borderRadius: radius,
      child: Stack(
        children: [
          Positioned.fill(
            child: RecordLandscape(seed: chart.source.index, hue: accent),
          ),
          if (art != null && art.isNotEmpty)
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: 152,
              child: IgnorePointer(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    colors: [Colors.transparent, PrismColors.onScrim],
                  ).createShader(rect),
                  child: PrismArtwork(url: art, borderRadius: 0),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      PrismColors.ink.withValues(alpha: .72),
                      PrismColors.ink.withValues(alpha: .64),
                      Colors.transparent,
                    ],
                    stops: const [0, .58, 1],
                  ),
                ),
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PrismSpacing.lg,
                  PrismSpacing.md,
                  PrismSpacing.sm,
                  PrismSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            chartSourceLabel(chart.source).toUpperCase() +
                                (cached?.isStale == true ? ' · CACHED' : ''),
                            style: PrismText.overline(
                              context,
                            )?.copyWith(color: PrismColors.onScrim),
                          ),
                          const SizedBox(height: PrismSpacing.xs),
                          Text(
                            chart.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: PrismColors.onScrim,
                              fontFamily: 'serif',
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: PrismSpacing.xs),
                          Text(
                            lead == null
                                ? chart.description
                                : '#1  ${lead.title} · ${lead.artist}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: PrismColors.onScrim,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filled(
                      tooltip: 'Play ${chart.name}',
                      style: IconButton.styleFrom(
                        backgroundColor: PrismColors.scrimHeavy,
                        foregroundColor: PrismColors.onScrim,
                      ),
                      onPressed: _pending ? null : _play,
                      icon: _pending
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: PrismColors.onScrim,
                              ),
                            )
                          : const Icon(Icons.play_arrow_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One chart in the leaderboard: live #1 artwork, title, #1 preview or info.
class _ChartRow extends StatefulWidget {
  const _ChartRow({
    super.key,
    required this.chart,
    required this.accent,
    required this.onTap,
  });

  final ChartDefinition chart;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_ChartRow> createState() => _ChartRowState();
}

class _ChartRowState extends State<_ChartRow> {
  String? _cover;

  @override
  void initState() {
    super.initState();
    _cover = ChartCoverResolver.peek(widget.chart);
    if (_cover == null) {
      ChartCoverResolver.resolve(widget.chart).then((url) {
        if (mounted && url != null && url != _cover) {
          setState(() => _cover = url);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spec = context.prismSpec;
    final cached = ChartService.instance.peekCachedChart(widget.chart);
    final cover =
        ChartService.instance.peekCachedTopArtwork(widget.chart) ?? _cover;
    final topSong = cached != null && cached.songs.isNotEmpty
        ? cached.songs.first
        : null;

    return Semantics(
      button: true,
      label:
          '${widget.chart.name}, ${chartSourceLabel(widget.chart.source)}, ${widget.chart.description}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: PrismSpacing.sm),
        child: Material(
          color: theme.colorScheme.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PrismRadius.md),
            side: BorderSide(color: spec.hairline),
          ),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(PrismRadius.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.md,
                vertical: PrismSpacing.sm + 2,
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PrismRadius.sm),
                    child: SizedBox(
                      width: 50,
                      height: 50,
                      child: cover != null
                          ? CachedNetworkImage(
                              imageUrl: cover,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => PrismChartChip(
                                type: widget.chart.iconType,
                                size: 50,
                              ),
                            )
                          : PrismChartChip(
                              type: widget.chart.iconType,
                              size: 50,
                            ),
                    ),
                  ),
                  const SizedBox(width: PrismSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.chart.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          topSong != null
                              ? '#1 · ${topSong.title} — ${topSong.artist}'
                              : widget.chart.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (cached != null) ...[
                    const SizedBox(width: PrismSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: widget.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(PrismRadius.pill),
                      ),
                      child: Text(
                        '${cached.songs.length}',
                        style: PrismText.tabular(
                          PrismText.overline(
                            context,
                          )?.copyWith(color: widget.accent),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: PrismSpacing.xs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: PrismIconSize.lg,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Region identity as a two-letter code badge — flags stay out of the UI.
class _RegionBadge extends StatelessWidget {
  const _RegionBadge({required this.code, required this.hue});

  final String code;
  final Color hue;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hue.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(PrismRadius.xs),
        border: Border.all(color: hue.withValues(alpha: 0.35)),
      ),
      child: Text(
        code.toUpperCase(),
        style: PrismText.overline(
          context,
        )?.copyWith(color: hue, fontSize: 9, height: 1),
      ),
    );
  }
}
