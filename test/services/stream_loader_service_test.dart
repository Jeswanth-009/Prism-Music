import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_music/core/error/exceptions.dart';
import 'package:prism_music/core/providers/audio_stream_resolver.dart';
import 'package:prism_music/core/services/instance_health_service.dart';
import 'package:prism_music/core/services/playback_reliability_service.dart';
import 'package:prism_music/core/services/stream_cache_service.dart';
import 'package:prism_music/core/services/stream_loader_service.dart';
import 'package:prism_music/data/datasources/remote/youtube/youtube_music_datasource.dart';
import 'package:prism_music/domain/entities/entities.dart';

class _FakeYouTubeMusicDataSource implements YouTubeMusicDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubResolver implements AudioStreamResolver {
  @override
  final String resolverName;
  @override
  bool get isAvailable => true;

  int calls = 0;
  Future<StreamInfo?> Function(Song song, AudioQuality quality)? onResolve;

  _StubResolver(
    this.resolverName, {
    this.onResolve,
  });

  @override
  Future<StreamInfo?> resolveStream(
    Song song, {
    AudioQuality preferredQuality = AudioQuality.high,
  }) async {
    calls++;
    return onResolve?.call(song, preferredQuality);
  }
}

Song _song(String id) => Song(
  id: id,
  youtubeId: id,
  title: 'Track $id',
  artist: 'Artist $id',
  duration: const Duration(minutes: 3),
  thumbnails: const Thumbnails(),
);

void main() {
  group('StreamLoaderService', () {
    late StreamCacheService cache;

    setUp(() {
      cache = StreamCacheService();
    });

    const stream = StreamInfo(
      url: 'https://cdn.example.com/audio.m4a',
      codec: 'aac',
      bitrate: 128000,
      container: 'mp4',
      quality: AudioQuality.high,
    );
    const external = Song(
      id: 'spotify:track:example',
      title: 'Last Christmas',
      artist: 'Wham!',
      duration: Duration.zero,
      thumbnails: Thumbnails(),
      source: MusicSource.spotify,
    );
    final hit = external.copyWith(
      id: 'abcdefghijk',
      youtubeId: 'abcdefghijk',
      source: MusicSource.youtubeMusic,
      duration: const Duration(minutes: 4),
    );

    test('metadata lookup shared by video resolvers keeps external cache ID', () async {
      var searches = 0;
      final ids = <String>[];
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(), cache,
        catalogSearch: (_) async {
          searches++;
          return [hit.copyWith(artist: 'Unrelated artist', youtubeId: '11111111111'), hit];
        },
        resolvers: [
          _StubResolver('youtube_explode', onResolve: (s, _) async {
            ids.add(s.playableId);
            return null;
          }),
          _StubResolver('innertube_ladder', onResolve: (s, _) async {
            ids.add(s.playableId);
            return stream;
          }),
        ],
      );
      await loader.loadStream(external);
      await loader.loadStream(external);
      expect(ids, [hit.id, hit.id]);
      expect(searches, 1);
      loader.dispose();
    });

    test('unmatched metadata never reaches a video provider', () async {
      final video = _StubResolver('youtube_explode');
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(), cache,
        catalogSearch: (_) async => [hit.copyWith(title: 'Unrelated Song')],
        resolvers: [video],
      );
      await expectLater(loader.loadStream(external), throwsException);
      expect(video.calls, 0);
      loader.dispose();
    });

    test('a direct result recovers when all available providers are cooling down', () async {
      final reliability = PlaybackReliabilityService(sourceCircuitErrorThreshold: 1);
      reliability.recordSourceFailure(StreamSource.youtubeExplode);
      final video = _StubResolver('youtube_explode', onResolve: (s, _) async => stream);
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(), cache,
        reliability: reliability,
        catalogSearch: (_) async => [],
        resolvers: [video],
      );
      await loader.loadStream(hit);
      expect(video.calls, 1);
      expect(reliability.isSourceCircuitOpen(StreamSource.youtubeExplode), isFalse);
      loader.dispose();
    });

    test('unavailable search video retries one verified alternative', () async {
      final ids = <String>[];
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(), cache,
        catalogSearch: (_) async => [hit, hit.copyWith(youtubeId: '22222222222')],
        resolvers: [
          _StubResolver('youtube_explode', onResolve: (s, _) async {
            ids.add(s.playableId);
            return s.playableId == hit.id ? null : stream;
          }),
        ],
      );
      await loader.loadStream(hit);
      expect(ids, [hit.id, '22222222222']);
      loader.dispose();
    });

    test('concurrent loadStream calls coalesce to 1 resolver invocation', () async {
      final completer = Completer<StreamInfo?>();
      final resolver = _StubResolver(
        'innertube_ladder',
        onResolve: (_, __) => completer.future,
      );
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(),
        cache,
        resolvers: [resolver],
      );

      final s = _song('coalesce_1');
      final f1 = loader.loadStream(s, preferredQuality: AudioQuality.high);
      final f2 = loader.loadStream(s, preferredQuality: AudioQuality.high);

      completer.complete(
        const StreamInfo(
          url: 'https://cdn.example.com/audio.m4a',
          codec: 'aac',
          bitrate: 128000,
          container: 'mp4',
          quality: AudioQuality.high,
        ),
      );

      final results = await Future.wait([f1, f2]);
      expect(results[0].url, 'https://cdn.example.com/audio.m4a');
      expect(results[1].url, 'https://cdn.example.com/audio.m4a');
      expect(resolver.calls, 1);
      loader.dispose();
    });

    test('invalidateCache discards stale in-flight prefetch cleanly', () async {
      final completer = Completer<StreamInfo?>();
      final resolver = _StubResolver(
        'innertube_ladder',
        onResolve: (_, __) => completer.future,
      );
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(),
        cache,
        resolvers: [resolver],
      );

      final s = _song('prefetch_1');
      loader.prefetch(s, preferredQuality: AudioQuality.high);
      loader.invalidateCache('prefetch_1');

      completer.complete(
        const StreamInfo(
          url: 'https://cdn.example.com/stale.m4a',
          codec: 'aac',
          bitrate: 128000,
          container: 'mp4',
          quality: AudioQuality.high,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(cache.getCached('prefetch_1', AudioQuality.high), isNull);
      loader.dispose();
    });

    test('rejects unsafe non-HTTPS / LAN URLs from resolvers', () async {
      final unsafeResolver = _StubResolver(
        'piped',
        onResolve: (_, __) async => const StreamInfo(
          url: 'http://192.168.1.50/audio.m4a',
          codec: 'aac',
          bitrate: 128000,
          container: 'mp4',
          quality: AudioQuality.high,
        ),
      );
      final safeResolver = _StubResolver(
        'invidious',
        onResolve: (_, __) async => const StreamInfo(
          url: 'https://cdn.example.com/safe.m4a',
          codec: 'aac',
          bitrate: 128000,
          container: 'mp4',
          quality: AudioQuality.high,
        ),
      );
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(),
        cache,
        resolvers: [unsafeResolver, safeResolver],
        hedgeDelay: const Duration(milliseconds: 5),
      );

      final res = await loader.loadStream(_song('ssrf_1'));
      expect(res.url, 'https://cdn.example.com/safe.m4a');
      loader.dispose();
    });

    test('getProviderHealthSummary reflects injected InstanceHealthService', () {
      final healthService = InstanceHealthService();
      healthService.recordSuccess(
        'piped.example.com',
        const Duration(milliseconds: 142),
      );

      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(),
        cache,
        healthService: healthService,
        resolvers: [_StubResolver('piped')],
      );

      final summary = loader.getProviderHealthSummary();
      expect(summary['piped']?.averageLatencyMs, 142);
      loader.dispose();
    });

    test('resolveCandidateStream after dispose does not throw on GeoRestrictionException', () async {
      final geoResolver = _StubResolver(
        'youtube_explode',
        onResolve: (_, __) async => throw const GeoRestrictionException(),
      );
      final loader = StreamLoaderService(
        _FakeYouTubeMusicDataSource(),
        cache,
        resolvers: [geoResolver],
      );

      loader.dispose();
      final res = await loader.resolveCandidateStream(
        _song('geo_1'),
        'youtube_explode',
      );
      expect(res, isNull);
    });
  });
}
