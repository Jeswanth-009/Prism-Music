import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:dio/dio.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/music_repository.dart';

String _clean(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
    .trim();
// Some providers use the rank itself in their IDs.
String chartTrackKey(Song s) => '${_clean(s.title)}|${_clean(s.artist)}';
final _pos = RegExp(r'^#(\d+)\s*(▲\s*\d+|▼\s*\d+|→|● NEW|RE)?');
int chartRank(Song s, int fallback) =>
    int.tryParse(
      _pos.firstMatch(s.recommendationReason ?? '')?.group(1) ?? '',
    ) ??
    fallback;
String? chartMovement(Song s) =>
    _pos.firstMatch(s.recommendationReason ?? '')?.group(2);

List<Song> compareChart(
  List<Song> fresh,
  List<Song> prior, {
  bool newEdition = false,
}) {
  final previous = <String, ({Song song, int rank})>{};
  for (var i = 0; i < prior.length; i++) {
    previous[chartTrackKey(prior[i])] = (
      song: prior[i],
      rank: chartRank(prior[i], i + 1),
    );
  }
  final changed =
      newEdition ||
      fresh.length != prior.length ||
      fresh.asMap().entries.any(
        (e) =>
            previous[chartTrackKey(e.value)]?.rank !=
            chartRank(e.value, e.key + 1),
      );
  return List.generate(fresh.length, (i) {
    final song = fresh[i];
    final rank = chartRank(song, i + 1);
    final old = previous[chartTrackKey(song)];
    var move = chartMovement(song);
    if (move == null && old != null) {
      final diff = old.rank - rank;
      move = !changed
          ? chartMovement(old.song)
          : diff == 0
          ? '→'
          : diff > 0
          ? '▲ $diff'
          : '▼ ${-diff}';
    } else if (move == null &&
        prior.isNotEmpty &&
        fresh.length == prior.length &&
        old == null) {
      move = '● NEW';
    }
    final suffix = (song.recommendationReason ?? '')
        .replaceFirst(_pos, '')
        .trimLeft();
    final cover =
        chartCover(song) ?? (old == null ? null : chartCover(old.song));
    return song.copyWith(
      recommendationReason: [
        '#$rank',
        ?move,
        if (suffix.isNotEmpty) suffix,
      ].join(' '),
      thumbnails: cover != null && song.thumbnailUrl != cover
          ? Thumbnails.fromUrl(cover)
          : song.thumbnails,
    );
  });
}

String? chartCover(Song s) {
  final t = s.thumbnails;
  for (final candidate in [t.high, t.max, t.medium, t.low]) {
    if (candidate == null || candidate.trim().isEmpty) continue;
    var url = candidate.trim();
    if (url.startsWith('spotify:image:')) {
      url = 'https://i.scdn.co/image/${url.split(':').last}';
    }
    if (url.startsWith('//')) url = 'https:$url';
    final uri = Uri.tryParse(url);
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) return url;
  }
  final id = s.youtubeId;
  return id != null && RegExp(r'^[\w-]{11}$').hasMatch(id)
      ? 'https://i.ytimg.com/vi/$id/hqdefault.jpg'
      : null;
}

String? matchedChartCover(
  Song target,
  List<Song> candidates, {
  String? rejected,
}) {
  final title = _clean(target.title), artist = _clean(target.artist);
  if (title.isEmpty || artist.isEmpty || artist == 'unknown artist') {
    return null;
  }
  for (final other in candidates) {
    final name = _clean(other.title), by = _clean(other.artist);
    final url = chartCover(other);
    if (by.isEmpty || name.isEmpty || url == null || url == rejected) continue;
    if (!(name == title ||
        name.startsWith('$title ') ||
        title.startsWith('$name '))) {
      continue;
    }
    if (!(by == artist ||
        by.startsWith('$artist ') ||
        artist.startsWith('$by '))) {
      continue;
    }
    final version = RegExp(
      r'\b(remix|cover|karaoke|live|instrumental|sped up|slowed)\b',
    );
    if (version.firstMatch(title)?.group(0) !=
        version.firstMatch(name)?.group(0)) {
      continue;
    }
    return url;
  }
  return null;
}

class ChartArtworkRequests {
  final _pending = <String, Future<String?>>{};
  final _waiting = Queue<Completer<void>>();
  int _active = 0;
  final _misses = <String, DateTime>{};
  Future<String?> resolve(
    MusicRepository repo,
    Song song, {
    String? rejected,
    Dio? dio,
  }) {
    final key = '${chartTrackKey(song)}|$rejected';
    if (_misses[key]?.isAfter(DateTime.now()) == true) return Future.value();
    return _pending.putIfAbsent(key, () async {
      if (_active >= 3) {
        final slot = Completer<void>();
        _waiting.add(slot);
        await slot.future;
      } else {
        _active++;
      }
      try {
        final spotifyId = song.spotifyId;
        if (dio != null &&
            spotifyId != null &&
            RegExp(r'^[A-Za-z0-9]{22}$').hasMatch(spotifyId)) {
          try {
            final response = await dio
                .get<Map<String, dynamic>>(
                  'https://open.spotify.com/oembed',
                  queryParameters: {
                    'url': 'https://open.spotify.com/track/$spotifyId',
                  },
                  options: Options(receiveTimeout: const Duration(seconds: 4)),
                )
                .timeout(const Duration(seconds: 5));
            final url = response.data?['thumbnail_url']?.toString();
            if (url != null && url.startsWith('https://') && url != rejected) {
              return url;
            }
          } catch (_) {
            /* Fall through to the catalog. */
          }
        }
        try {
          final result = await repo
              .searchSongs('${song.title} ${song.artist}', limit: 6)
              .timeout(const Duration(seconds: 9));
          final url = result.fold<String?>(
            (_) => null,
            (songs) => matchedChartCover(song, songs, rejected: rejected),
          );
          if (url != null) return url;
        } catch (_) {
          /* Try the alternate catalog below. */
        }
        if (dio != null) {
          final response = await dio
              .get(
                'https://itunes.apple.com/search',
                queryParameters: {
                  'term': '${song.title} ${song.artist}',
                  'entity': 'song',
                  'limit': 5,
                },
                options: Options(receiveTimeout: const Duration(seconds: 5)),
              )
              .timeout(const Duration(seconds: 6));
          final data = response.data is String
              ? jsonDecode(response.data as String)
              : response.data;
          if (data is Map && data['results'] is List) {
            final cover = appleCatalogCover(song, data['results'] as List);
            if (cover != null && cover != rejected) return cover;
          }
        }
      } catch (_) {
        // A cover lookup must never interrupt playback.
      } finally {
        unawaited(_pending.remove(key));
        if (_waiting.isEmpty) {
          _active--;
        } else {
          _waiting.removeFirst().complete();
        }
      }
      if (_misses.length >= 400) _misses.remove(_misses.keys.first);
      _misses[key] = DateTime.now().add(const Duration(minutes: 2));
      return null;
    });
  }
}

List<Song> applyDailyMovement(List<Song> songs, List<Song> daily) {
  final ranks = {
    for (var i = 0; i < daily.length; i++) chartRank(daily[i], i + 1): daily[i],
  };
  return List.generate(songs.length, (i) {
    final song = songs[i];
    final rank = chartRank(song, i + 1);
    final other = ranks[rank];
    if (other == null) return song;
    // Spotify sometimes relinks an identical recording to a market-specific ID.
    final same =
        (song.spotifyId != null && song.spotifyId == other.spotifyId) ||
        chartTrackKey(song) == chartTrackKey(other);
    final movement = chartMovement(other);
    if (!same || movement == null) return song;
    final suffix = (song.recommendationReason ?? '')
        .replaceFirst(_pos, '')
        .trimLeft();
    return song.copyWith(
      recommendationReason: '#$rank $movement $suffix'.trim(),
    );
  });
}

String? appleCatalogCover(Song target, List<dynamic> results) {
  for (final item in results.whereType<Map>()) {
    if (_clean(item['trackName']?.toString() ?? '') != _clean(target.title) ||
        _clean(item['artistName']?.toString() ?? '') != _clean(target.artist))
      continue;
    final url = item['artworkUrl100']?.toString() ?? '';
    if (url.startsWith('https://'))
      return url.replaceFirst('100x100bb', '600x600bb');
  }
  return null;
}
