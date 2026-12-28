import 'package:flutter_test/flutter_test.dart';
import 'package:prism_music/core/services/chart_metadata.dart';
import 'package:prism_music/core/services/chart_service.dart';
import 'package:prism_music/domain/entities/song.dart';
import '../helpers/fakes.dart';

void main() {
  Song track(String name, int rank, [String move = '']) => song(
    'position_$rank',
    name,
  ).copyWith(artist: 'Artist', recommendationReason: '#$rank $move · Daily');
  test('alternate artwork catalog matches title and artist exactly', () {
    final target = track('Rise Slow', 5);
    expect(
      appleCatalogCover(target, [
        {
          'trackName': 'Rise Slow (Bass Boosted)',
          'artistName': 'Artist',
          'artworkUrl100': 'https://wrong.example/cover',
        },
        {
          'trackName': 'Rise Slow',
          'artistName': 'Artist',
          'artworkUrl100': 'https://example.org/100x100bb.jpg',
        },
      ]),
      'https://example.org/600x600bb.jpg',
    );
  });
  test(
    'Billboard HTML reads previous rank and skips lazy placeholder images',
    () {
      final chart = ChartService.getAvailableCharts(
        'US',
        'United States',
      ).firstWhere((c) => c.id == 'billboard_hot100');
      final parsed = ChartService.parseBillboardHtml('''
      <div class="o-chart-results-list-row-container">
      <span class="c-label">2</span>
      <img src="https://example.org/fallback.gif" data-lazy-src="https://example.org/cover.jpg">
      <h3 id="title-of-a-story">Don&#039;t</h3><span>Artist</span>
      <span>LW</span><span>6</span></div>''', chart);
      expect(parsed.songs.single.title, "Don't");
      expect(chartMovement(parsed.songs.single), '▲ 4');
      expect(chartCover(parsed.songs.single), 'https://example.org/cover.jpg');
    },
  );
  test('daily mirror requires the same track and same position', () {
    final merged = applyDailyMovement(
      [track('A', 1), track('B', 2)],
      [track('A', 1, '▲ 3'), track('C', 2, '▼ 4')],
    );
    expect(chartMovement(merged.first), '▲ 3');
    expect(chartMovement(merged.last), isNull);
  });
  test(
    'compare position IDs by song, preserve official and repeated changes',
    () {
      final prior = [
        track('A', 1),
        track('B', 2),
        track('C', 3),
        track('D', 4),
        track('E', 5),
      ];
      final fresh = [
        track('B', 1),
        track('A', 2),
        track('C', 3),
        track('F', 4),
        track('E', 5, '▲ 6'),
      ];
      final first = compareChart(prior, []);
      expect(first.map(chartMovement), everyElement(isNull));
      final next = compareChart(fresh, first);
      expect(next.map(chartMovement), ['▲ 1', '▼ 1', '→', '● NEW', '▲ 6']);
      expect(
        compareChart(fresh, next).map(chartMovement),
        next.map(chartMovement),
      );
      expect(
        compareChart(fresh, next, newEdition: true).map(chartMovement).first,
        '→',
      );
      expect(chartRank(track('Skip', 7), 2), 7);
    },
  );
  test('cover lookup checks artist and version, keeps rank intact', () {
    final seed = track('Good Song', 2).copyWith(thumbnails: Thumbnails.empty());
    final found = seed.copyWith(
      thumbnails: Thumbnails.fromUrl('spotify:image:abc'),
    );
    expect(
      matchedChartCover(seed, [
        found.copyWith(artist: 'Wrong'),
        found.copyWith(title: 'Good Song (Remix)'),
      ]),
      isNull,
    );
    expect(matchedChartCover(seed, [found]), 'https://i.scdn.co/image/abc');
    expect(
      chartCover(compareChart([seed], [found]).single),
      'https://i.scdn.co/image/abc',
    );
    expect(
      chartCover(seed.copyWith(youtubeId: 'abcdefghijk')),
      contains('abcdefghijk'),
    );
  });
}
