import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_music/presentation/blocs/player/player_state.dart';
import 'package:prism_music/presentation/widgets/home/home_hero_card.dart';
import 'package:prism_music/presentation/widgets/player/player_queue_sheet.dart';
import 'package:prism_music/presentation/widgets/player/player_controls_section.dart';
import 'package:prism_music/presentation/widgets/settings/setting_row.dart';
import 'package:prism_music/presentation/widgets/prism/prism_sheet.dart';
import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureWidgetTestHive);
  testWidgets('Open song sheets inherit theme changes', (tester) async {
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: mode,
        builder: (_, value, child) => MaterialApp(
          themeMode: value,
          theme: ThemeData.light().copyWith(
            bottomSheetTheme: const BottomSheetThemeData(
              backgroundColor: Colors.white,
            ),
          ),
          darkTheme: ThemeData.dark().copyWith(
            bottomSheetTheme: const BottomSheetThemeData(
              backgroundColor: Colors.black,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPrismSheet<void>(
                  context: context,
                  builder: (_) => const Text('Actions'),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    Color? surface() => tester
        .widgetList<Material>(
          find.ancestor(
            of: find.text('Actions'),
            matching: find.byType(Material),
          ),
        )
        .first
        .color;
    expect(surface(), Colors.white);
    mode.value = ThemeMode.dark;
    await tester.pumpAndSettle();
    expect(surface(), Colors.black);
  });
  testWidgets('Settings actions keep a single line at phone width', (
    tester,
  ) async {
    await pumpTestWidget(
      tester,
      SettingRow(
        title: 'Spotify Integration',
        subtitle: 'Optional',
        leading: const Icon(Icons.music_note_rounded),
        trailing: FilledButton.tonal(
          onPressed: () {},
          child: const Text('Configure'),
        ),
      ),
      size: const Size(320, 640),
    );
    expect(tester.getSize(find.text('Configure')).height, lessThan(26));
    expect(tester.takeException(), isNull);
  });
  for (final mode in Brightness.values) {
    testWidgets('Queue actions fit a 360dp phone in $mode', (tester) async {
      final bloc = buildTestPlayerBloc();
      addTearDown(bloc.close);
      final queue = List.generate(
        6,
        (i) => song('id$i', 'Example track number $i'),
      );
      bloc.emit(
        PlayerState(queue: queue, currentSong: queue.first, queueIndex: 0),
      );
      await pumpTestWidget(
        tester,
        const PlayerQueueSheet(),
        size: const Size(360, 800),
        brightness: mode,
        playerBloc: bloc,
      );
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Party Mode'), findsOneWidget);
      expect(find.byTooltip('Smart Mix Order'), findsOneWidget);
      expect(tester.getRect(find.text('Clear')).right, lessThan(360));
    });
    testWidgets('All six featured mixes can be reached in $mode', (
      tester,
    ) async {
      var index = 0;
      var plays = 0;
      await pumpTestWidget(
        tester,
        StatefulBuilder(
          builder: (context, update) => HomeHeroCard(
            song: song('demo', 'Discovery'),
            mixIndex: index,
            mixCount: 6,
            featureTitle: 'Daily Mix ${index + 1}',
            onMixChanged: (i) => update(() => index = i),
            onPlay: () => plays++,
            onShuffle: () {},
          ),
        ),
        size: const Size(360, 800),
        brightness: mode,
      );
      await tester.fling(find.text('Daily Mix 1'), const Offset(170, 0), 850);
      await tester.pumpAndSettle();
      expect(find.text('Daily Mix 6'), findsOneWidget);
      expect(plays, 0);
      await tester.tap(find.bySemanticsLabel('Featured mix 6 of 6'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Mix 1'), findsOneWidget);
      await tester.tap(find.text('Play mix'));
      expect(plays, 1);
      expect(tester.takeException(), isNull);
    });
    testWidgets('Modern transport shows all five controls in $mode', (
      tester,
    ) async {
      await pumpTestWidget(
        tester,
        const PlayerControlsSection(state: PlayerState(), showModes: true),
        size: const Size(320, 640),
        brightness: mode,
      );
      for (final label in [
        'Shuffle',
        'Previous Track',
        'Next Track',
        'Repeat: Off',
      ]) {
        expect(find.byTooltip(label), findsOneWidget);
      }
      expect(find.byType(PlayerPlayPauseButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
