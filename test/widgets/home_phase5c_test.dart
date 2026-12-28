import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_music/core/services/daily_mix_service.dart';
import 'package:prism_music/presentation/widgets/home/home_feed_selection.dart';
import 'package:prism_music/presentation/widgets/home/home_hero_card.dart';
import 'package:prism_music/presentation/widgets/home/home_quick_picks_rail.dart';
import '../helpers/fakes.dart';

void main() {
  setUpAll(ensureWidgetTestHive);
  test(
    'Quick picks reserve chart leaders and diversify artists without discarding recommendations',
    () {
      final tracks = List.generate(
        10,
        (i) => song('$i', 'Song $i', artist: 'Artist ${i ~/ 2}'),
      );
      final ranked = tracks.take(3).toList();
      final feed = HomeFeedSelection.build(
        recommended: [...tracks, tracks.last],
        ranked: ranked,
        recent: const [],
        liked: const [],
        showPicks: true,
      );
      expect(feed.picks.take(3).map((s) => s.artist).toSet(), hasLength(3));
      expect(feed.picks.take(3).where(ranked.contains), isEmpty);
      expect([...feed.picks, ...feed.recommendations], unorderedEquals(tracks));
      expect(ranked, tracks.take(3));
      final hidden = HomeFeedSelection.build(
        recommended: tracks,
        ranked: ranked,
        recent: const [],
        liked: const [],
        showPicks: false,
      );
      expect(hidden.picks, isEmpty);
      expect(hidden.recommendations, tracks);
    },
  );
  test(
    'Small libraries do not produce duplicate queues and lead artists reflect the songs',
    () {
      for (final n in [1, 4, 9, 15, 31, 45]) {
        final tracks = List.generate(
          n,
          (i) => song('$i', 'Track $i', artist: 'Artist $i'),
        );
        final mixes = DailyMixService.instance.generateDailyMixes(
          history: tracks,
          likedSongs: [tracks.first],
        );
        expect(mixes.length, inInclusiveRange(1, 6));
        expect(mixes.expand((m) => m.songs), unorderedEquals(tracks));
        for (final mix in mixes) {
          expect(mix.topArtists.first, mix.songs.first.artist);
        }
      }
    },
  );
  test('Artist clusters stay together when they fit in a single mix', () {
    final tracks = List.generate(
      12,
      (i) => song('$i', 'Track $i', artist: 'Artist ${i ~/ 6}'),
    );
    final mixes = DailyMixService.instance.generateDailyMixes(
      history: tracks,
      likedSongs: const [],
    );
    expect(mixes, hasLength(2));
    expect(
      mixes.map((mix) => mix.topArtists.single),
      unorderedEquals(['Artist 0', 'Artist 1']),
    );
  });

  for (final mode in Brightness.values) {
    testWidgets('Loaded Home at 320dp with large text: $mode', (tester) async {
      final tracks = List.generate(
        6,
        (i) => song(
          '$i',
          'A long track title with multiple words',
          artist: 'A very long featured artist',
        ),
      );
      var opened = false;
      var shuffled = false;
      var played = -1;
      await pumpTestWidget(
        tester,
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                HomeHeroCard(
                  song: tracks.first,
                  featureTitle: 'Artist name with a long title',
                  mixCount: 6,
                  covers: const ['/missing/album.jpg', '/missing/other.jpg'],
                  onOpenMix: () => opened = true,
                  onPlay: () {},
                  onShuffle: () => shuffled = true,
                ),
                HomeQuickPicksRail(
                  songs: tracks,
                  onSongTap: (_, index) => played = index,
                ),
                HomeTrackColumns(
                  songs: tracks,
                  rows: 3,
                  onPlay: (index) => played = index,
                ),
              ],
            ),
          ),
        ),
        size: const Size(320, 800),
        brightness: mode,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Shuffle all'));
      expect(shuffled, isTrue);
      expect(opened, isFalse);
      await tester.tap(find.text('Artist name with a long title'));
      expect(opened, isTrue);
      await tester.tap(find.text(tracks.first.title).first);
      expect(played, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
