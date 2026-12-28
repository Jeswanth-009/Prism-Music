import '../../domain/entities/song.dart';
import '../../domain/entities/stream_info.dart';
import '../../data/datasources/remote/jiosaavn/jiosaavn_datasource.dart';
import '../../data/datasources/remote/youtube/youtube_music_datasource.dart';
import '../../data/datasources/remote/youtube/piped_datasource.dart';
import '../../data/datasources/remote/youtube/invidious_datasource.dart';
import '../error/exceptions.dart';
import '../services/instance_health_service.dart';
import '../services/kids_mode_service.dart';
import '../utils/link_validation.dart';
import 'audio_stream_resolver.dart';

bool _canResolveYouTubeTrack(Song song) {
  if (song.source == MusicSource.jiosaavn &&
      (song.youtubeId == null || song.youtubeId!.isEmpty)) {
    return false;
  }
  final id = song.playableId.trim();
  return id.isNotEmpty && !id.contains(RegExp(r'[\s/?#\\]'));
}

// Video uploaders often credit cast members instead of the recording artist.
// Only accept an unambiguous title AND soundtrack, never a title alone.
(String, String)? _soundtrack(Song song) {
  if (song.source != MusicSource.youtube &&
      song.source != MusicSource.youtubeMusic) {
    return null;
  }
  final parts = song.title.split('|');
  if (parts.length < 2) return null;
  final suffix = RegExp(
    r'\s+(?:full\s+)?(?:video|lyrical|audio)\s+song\s*$',
    caseSensitive: false,
  );
  if (!suffix.hasMatch(parts.first)) return null;
  final title = parts.first.replaceFirst(suffix, '').trim();
  final album = parts[1]
      .replaceFirst(RegExp(r'\s+(?:movie|film)\s*$', caseSensitive: false), '')
      .trim();
  return title.isEmpty || album.isEmpty ? null : (title, album);
}

String? soundtrackQuery(Song song) {
  final pair = _soundtrack(song);
  return pair == null ? null : '${pair.$1} ${pair.$2}';
}

Song? soundtrackMatch(Song song, List<Song> candidates) {
  final pair = _soundtrack(song);
  if (pair == null) return null;
  String key(String s) => s
      .toLowerCase()
      .split(RegExp(r'\s*\((?:from |original motion picture soundtrack)'))
      .first
      .trim();
  final matches = candidates
      .where(
        (s) =>
            s.source == MusicSource.jiosaavn &&
            (s.jioSaavnId?.isNotEmpty ?? false) &&
            key(s.title) == key(pair.$1) &&
            key(s.album ?? '') == key(pair.$2) &&
            !s.isExplicit &&
            (song.duration == Duration.zero ||
                s.duration == Duration.zero ||
                (s.duration - song.duration).inSeconds.abs() <= 35),
      )
      .toList();
  return matches.length == 1 ? matches.single : null;
}

/// Audio stream resolver backed by JioSaavn catalog with match confidence evaluation.
class JioSaavnAudioStreamResolver implements AudioStreamResolver {
  final JioSaavnDataSource _dataSource;

  JioSaavnAudioStreamResolver({JioSaavnDataSource? dataSource})
    : _dataSource = dataSource ?? JioSaavnDataSourceImpl();

  @override
  String get resolverName => 'jiosaavn';

  @override
  bool get isAvailable => true;

  @override
  Future<StreamInfo?> resolveStream(
    Song song, {
    AudioQuality preferredQuality = AudioQuality.high,
  }) async {
    final catalog = _dataSource;
    final query = soundtrackQuery(song);
    if (query != null && catalog is SongCatalog) {
      try {
        final hits = await (catalog as SongCatalog)
            .searchCatalog(query)
            .timeout(const Duration(seconds: 6));
        final match = soundtrackMatch(song, hits);
        if (match != null && KidsModeService.instance.isSongChildSafe(match)) {
          final stream = await catalog.getStreamUrl(
            match,
            preferredQuality: preferredQuality,
          );
          if (stream != null) return stream;
        }
      } catch (_) {
        // Keep the normal resolver path available on a catalog timeout.
      }
    }
    return catalog.getStreamUrl(song, preferredQuality: preferredQuality);
  }
}

/// Audio stream resolver backed by direct YouTube Explode extraction.
class YouTubeExplodeAudioStreamResolver implements AudioStreamResolver {
  final YouTubeMusicDataSource _dataSource;

  YouTubeExplodeAudioStreamResolver({
    required YouTubeMusicDataSource dataSource,
  }) : _dataSource = dataSource;

  @override
  String get resolverName => 'youtube_explode';

  @override
  bool get isAvailable => true;

  @override
  Future<StreamInfo?> resolveStream(
    Song song, {
    AudioQuality preferredQuality = AudioQuality.high,
  }) async {
    if (!_canResolveYouTubeTrack(song)) return null;
    try {
      final raw = await _dataSource.getStreamUrl(
        song.playableId,
        preferredQuality: preferredQuality,
      );
      if (raw.streamProvenance == null) {
        return StreamInfo(
          url: raw.url,
          codec: raw.codec,
          bitrate: raw.bitrate,
          container: raw.container,
          quality: raw.quality,
          contentLength: raw.contentLength,
          expiresAt: raw.expiresAt,
          isAudioOnly: raw.isAudioOnly,
          headers: raw.headers,
          streamProvenance: 'youtube_explode',
          matchConfidence: 1.0,
        );
      }
      return raw;
    } on GeoRestrictionException {
      rethrow;
    } catch (_) {
      return null;
    }
  }
}

/// Audio stream resolver backed by Piped proxy with instance health management.
class PipedAudioStreamResolver implements AudioStreamResolver {
  final PipedDataSource _dataSource;
  final InstanceHealthService _healthService;

  PipedAudioStreamResolver({
    PipedDataSource? dataSource,
    InstanceHealthService? healthService,
  }) : _dataSource =
           dataSource ?? PipedDataSource(healthService: healthService),
       _healthService = healthService ?? InstanceHealthService();

  @override
  String get resolverName => 'piped';

  @override
  bool get isAvailable => _healthService.hasHealthyPipedApi;

  @override
  Future<StreamInfo?> resolveStream(
    Song song, {
    AudioQuality preferredQuality = AudioQuality.high,
  }) async {
    if (!_canResolveYouTubeTrack(song)) return null;
    try {
      final raw = await _dataSource.getStreamUrl(song.playableId);
      if (raw == null || !isSafePublicHttpsUrl(raw.url)) return null;
      if (raw.streamProvenance == null) {
        return StreamInfo(
          url: raw.url,
          codec: raw.codec,
          bitrate: raw.bitrate,
          container: raw.container,
          quality: raw.quality,
          contentLength: raw.contentLength,
          expiresAt: raw.expiresAt,
          isAudioOnly: raw.isAudioOnly,
          headers: raw.headers,
          streamProvenance: 'piped_proxy',
          matchConfidence: 1.0,
        );
      }
      return raw;
    } on GeoRestrictionException {
      rethrow;
    } catch (_) {
      return null;
    }
  }
}

/// Audio stream resolver backed by Invidious with instance health management.
class InvidiousAudioStreamResolver implements AudioStreamResolver {
  final InvidiousDataSource _dataSource;
  final InstanceHealthService _healthService;

  InvidiousAudioStreamResolver({
    InvidiousDataSource? dataSource,
    InstanceHealthService? healthService,
  }) : _dataSource =
           dataSource ?? InvidiousDataSource(healthService: healthService),
       _healthService = healthService ?? InstanceHealthService();

  @override
  String get resolverName => 'invidious';

  @override
  bool get isAvailable => _healthService.hasHealthyInvidious;

  @override
  Future<StreamInfo?> resolveStream(
    Song song, {
    AudioQuality preferredQuality = AudioQuality.high,
  }) async {
    if (!_canResolveYouTubeTrack(song)) return null;
    try {
      final raw = await _dataSource.getStreamUrl(song.playableId);
      if (raw == null || !isSafePublicHttpsUrl(raw.url)) return null;
      if (raw.streamProvenance == null) {
        return StreamInfo(
          url: raw.url,
          codec: raw.codec,
          bitrate: raw.bitrate,
          container: raw.container,
          quality: raw.quality,
          contentLength: raw.contentLength,
          expiresAt: raw.expiresAt,
          isAudioOnly: raw.isAudioOnly,
          headers: raw.headers,
          streamProvenance: 'invidious_instance',
          matchConfidence: 1.0,
        );
      }
      return raw;
    } on GeoRestrictionException {
      rethrow;
    } catch (_) {
      return null;
    }
  }
}
