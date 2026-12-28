import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/recommendation_service.dart';
import '../../../../core/services/settings_service.dart';
import '../../../blocs/theme/theme_bloc.dart';
import '../../../blocs/player/player_bloc.dart';
import '../../../blocs/theme/theme_event.dart';
import '../../../blocs/theme/theme_state.dart';
import '../../../theme/look_preset.dart';
import '../../../theme/prism_theme.dart';
import '../country_selection_sheet.dart';
import '../setting_row.dart';
import '../setting_section_card.dart';
import '../settings_dialogs.dart';

/// App Experience section (Theme, Look Preset, Layout, Region, Motion).
class SettingsAppExperienceSection extends StatelessWidget {
  const SettingsAppExperienceSection({
    super.key,
    required this.isInitialized,
    required this.settingsService,
    required this.recommendationService,
    required this.onChanged,
  });

  final bool isInitialized;
  final SettingsService settingsService;
  final RecommendationService? recommendationService;
  final VoidCallback onChanged;

  Future<void> _showAccentDialog(BuildContext context) async {
    final bloc = context.read<ThemeBloc>();
    final controller = TextEditingController(
      text: bloc.state.defaultPrimaryColor
          .toARGB32()
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2)
          .toUpperCase(),
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Fixed accent'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              maxLength: 7,
              decoration: const InputDecoration(
                labelText: 'Hex color',
                hintText: '#7040CE',
              ),
            ),
            TextButton(
              onPressed: () {
                bloc.add(const SetFixedAccentEvent(null));
                Navigator.pop(dialogContext);
              },
              child: const Text('Prism Classic'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) {
              final hex = value.text.trim().replaceFirst('#', '');
              final parsed = hex.length == 6
                  ? int.tryParse(hex, radix: 16)
                  : null;
              return FilledButton(
                onPressed: parsed == null
                    ? null
                    : () {
                        bloc.add(
                          SetFixedAccentEvent(
                            Color.fromARGB(
                              255,
                              (parsed >> 16) & 255,
                              (parsed >> 8) & 255,
                              parsed & 255,
                            ),
                          ),
                        );
                        Navigator.pop(dialogContext);
                      },
                child: const Text('Apply'),
              );
            },
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Future<void> _showLookPresetDialog(
    BuildContext context,
    PrismLookId? current,
  ) async {
    final bloc = context.read<ThemeBloc>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Look Preset'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              bloc.add(const SetLookPresetEvent(null));
              Navigator.pop(ctx);
            },
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Prism Default'),
                      Text('Standard Prism surfaces and accent'),
                    ],
                  ),
                ),
                if (current == null)
                  Icon(
                    Icons.check_rounded,
                    color: Theme.of(ctx).colorScheme.primary,
                  ),
              ],
            ),
          ),
          for (final id in PrismLookId.values)
            SimpleDialogOption(
              onPressed: () {
                bloc.add(SetLookPresetEvent(id));
                Navigator.pop(ctx);
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(id.title),
                        Text(
                          id.subtitle,
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (current == id)
                    Icon(
                      Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SettingSectionCard(
      title: 'App Experience',
      subtitle: 'Customize the look, feel, and recommendations',
      icon: Icons.palette_rounded,
      children: [
        BlocBuilder<ThemeBloc, ThemeState>(
          buildWhen: (p, c) => p.themeMode != c.themeMode,
          builder: (context, state) {
            return SettingRow(
              leading: Icon(
                state.themeMode == ThemeMode.dark
                    ? Icons.dark_mode_outlined
                    : state.themeMode == ThemeMode.light
                    ? Icons.light_mode_outlined
                    : Icons.brightness_auto_outlined,
              ),
              title: 'Theme Mode',
              subtitle: state.themeMode == ThemeMode.dark
                  ? 'Dark'
                  : state.themeMode == ThemeMode.light
                  ? 'Light'
                  : 'System Default',
              onTap: () => SettingsDialogs.showThemeModeDialog(context),
            );
          },
        ),
        BlocBuilder<ThemeBloc, ThemeState>(
          buildWhen: (p, c) => p.lookPresetId != c.lookPresetId,
          builder: (context, state) {
            return SettingRow(
              leading: const Icon(Icons.auto_fix_high_rounded),
              title: 'Look Preset',
              subtitle: state.lookPresetId?.title ?? 'Prism Default',
              trailing: const Icon(
                Icons.chevron_right_rounded,
                size: PrismIconSize.md,
              ),
              onTap: () => _showLookPresetDialog(context, state.lookPresetId),
            );
          },
        ),
        BlocBuilder<ThemeBloc, ThemeState>(
          buildWhen: (p, c) =>
              p.isDynamicColorEnabled != c.isDynamicColorEnabled,
          builder: (context, themeState) {
            return SettingRow(
              leading: const Icon(Icons.colorize_rounded),
              title: 'Accent from artwork',
              subtitle: themeState.isDynamicColorEnabled
                  ? 'App accent follows the playing song'
                  : 'Using your fixed accent',
              trailing: Switch.adaptive(
                value: themeState.isDynamicColorEnabled,
                onChanged: (_) => context.read<ThemeBloc>().add(
                  ToggleDynamicColorEvent(
                    imageUrl: context
                        .read<PlayerBloc>()
                        .state
                        .currentSong
                        ?.thumbnailUrl,
                  ),
                ),
              ),
            );
          },
        ),
        SettingRow(
          leading: const Icon(Icons.palette_rounded),
          title: 'Fixed accent',
          subtitle: 'Prism Classic or custom color',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showAccentDialog(context),
        ),
        BlocBuilder<ThemeBloc, ThemeState>(
          buildWhen: (p, c) => p.layoutMode != c.layoutMode,
          builder: (context, state) {
            return SettingRow(
              leading: Icon(
                state.layoutMode == LayoutMode.grid
                    ? Icons.grid_view_rounded
                    : state.layoutMode == LayoutMode.minimalist
                    ? Icons.view_headline_rounded
                    : Icons.view_list_rounded,
              ),
              title: 'Layout Mode',
              subtitle: state.layoutMode == LayoutMode.grid
                  ? 'Grid'
                  : state.layoutMode == LayoutMode.minimalist
                  ? 'Minimalist'
                  : 'List',
              onTap: () => SettingsDialogs.showLayoutModeDialog(context),
            );
          },
        ),
        SettingRow(
          leading: const Icon(Icons.dashboard_customize_outlined),
          title: 'Player Layout',
          subtitle: settingsService.playerUiStyle.label,
          onTap: () =>
              SettingsDialogs.showPlayerUiStyleDialog(context, onChanged),
        ),
        if (isInitialized)
          SettingRow(
            leading: Text(
              settingsService.selectedCountry.flag,
              style: theme.textTheme.headlineSmall,
            ),
            title: 'Trending Region',
            subtitle: settingsService.selectedCountry.name,
            trailing: const Icon(
              Icons.chevron_right_rounded,
              size: PrismIconSize.md,
            ),
            onTap: () =>
                showCountrySelectionSheet(context, settingsService, onChanged),
          ),
        if (isInitialized && recommendationService != null)
          SettingRow(
            leading: const Icon(Icons.auto_awesome_outlined),
            title: 'Recommendation Mode',
            subtitle: recommendationService!.mode == RecommendationMode.similar
                ? 'Similar artists & genres'
                : 'Discover new music',
            trailing: TextButton(
              onPressed: () async {
                final newMode =
                    recommendationService!.mode == RecommendationMode.similar
                    ? RecommendationMode.discover
                    : RecommendationMode.similar;
                await recommendationService!.setMode(newMode);
                onChanged();
              },
              child: const Text('Toggle'),
            ),
          ),
        SettingRow(
          leading: const Icon(Icons.motion_photos_off_rounded),
          title: 'Reduced Motion',
          subtitle: settingsService.reducedMotionMode
              ? 'Animations disabled for accessibility and smoothness'
              : 'Standard motion and transitions active',
          trailing: Switch.adaptive(
            value: settingsService.reducedMotionMode,
            onChanged: (val) async {
              await settingsService.setReducedMotionMode(val);
              onChanged();
            },
          ),
        ),
      ],
    );
  }
}
