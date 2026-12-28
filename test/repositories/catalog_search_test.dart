import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prism_music/core/matching/search_rank_engine.dart';
import 'package:prism_music/data/datasources/remote/jiosaavn/jiosaavn_datasource.dart';
import 'package:prism_music/data/repositories/music_repository_impl.dart';
import 'package:prism_music/domain/entities/entities.dart';

import 'apple_music_import_matching_test.dart' as mocks;

class _Unavailable extends mocks.MockYtMusicApiService {
  @override
  Future<List<Map<String, dynamic>>> search(String query) async =>
      throw Exception('provider unavailable');
}

void main() {
  test(
    'All and Songs keep catalog recordings when video search fails',
    () async {
      final calls = <String>[];
      final source = JioSaavnDataSourceImpl(
        client: MockClient((request) async {
          final params = request.url.queryParameters;
          calls.add(params['__call']!);
          if (params['__call'] == 'song.getDetails') {
            expect(params['pids'], 'recording');
            return http.Response('{"songs":[]}', 200);
          }
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': 'recording',
                  'title': 'Crazy Feeling',
                  'type': 'song',
                  'more_info': {
                    'album': 'Nenu Sailaja',
                    'duration': '209',
                    'artistMap': {
                      'primary_artists': [
                        {'name': 'Prudhvi Chandra'},
                      ],
                    },
                  },
                },
                {'id': 'album', 'title': 'Another', 'type': 'album'},
              ],
            }),
            200,
          );
        }),
      );
      final repo = MusicRepositoryImpl(
        appleMusicDataSource: mocks.MockAppleMusicDataSource(),
        spotifyDataSource: mocks.MockSpotifyDataSource(),
        ytMusicApiService: _Unavailable(),
        youtubeMusicDataSource: mocks.MockYouTubeMusicDataSource(),
        lyricsDataSource: mocks.MockLyricsDataSource(),
        localDataSource: mocks.MockLocalDataSource(),
        jioSaavnDataSource: source,
      );
      const q = 'crazy feeling nenu';
      final all = (await repo.searchAll(
        q,
      )).getOrElse((_) => fail('All failed'));
      final songs = (await repo.searchSongs(
        q,
        filter: 'songs',
      )).getOrElse((_) => fail('Songs failed'));
      expect(all.songs.single, songs.single);
      final song = songs.single;
      expect(song.artist, 'Prudhvi Chandra');
      expect(song.streamUrl, isNull);
      expect(song.duration.inSeconds, 209);
      final video = song.copyWith(
        id: 'video',
        title: 'Crazy Feeling Full Video Song | Nenu Sailaja Movie',
        source: MusicSource.youtubeMusic,
      );
      expect(SearchRankEngine.rankSongs([video, song], q).first, song);
      await source.getStreamUrl(song);
      expect(calls, [
        'search.getResults',
        'search.getResults',
        'song.getDetails',
      ]);
    },
  );
}
