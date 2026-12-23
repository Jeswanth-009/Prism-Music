import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/services/lastfm_service.dart';
import '../../../../core/services/recommendation_service.dart';
import '../../../../domain/entities/entities.dart';
import '../../../../domain/repositories/repositories.dart';

/// Mixin encapsulating Last.fm now playing, scrobbling, and history persistence.
mixin ScrobbleMixin {
  LastFmService? _lastFmServiceOverride;
  LastFmService? get _lastFmService =>
      _lastFmServiceOverride ??
      (getIt.isRegistered<LastFmService>() ? getIt<LastFmService>() : null);

  bool _hasScrobbled = false;
  bool _hasUpdatedNowPlaying = false;
  bool _hasRecordedHistory = false;
  String? _lastRecordedSongId;
  DateTime? _lastRecordedTime;
  Duration? _lastPositionSample;
  int _accumulatedListenMs = 0;

  @visibleForTesting
  Duration get accumulatedListenDuration =>
      Duration(milliseconds: _accumulatedListenMs);

  void _recordPositionSample(Duration position) {
    final prev = _lastPositionSample;
    _lastPositionSample = position;
    if (prev == null) return;
    final deltaMs = position.inMilliseconds - prev.inMilliseconds;
    // Only credit contiguous forward playback (ignore seeks and stalls).
    if (deltaMs > 0 && deltaMs <= 3000) {
      _accumulatedListenMs += deltaMs;
    }
  }

  @visibleForTesting
  void setLastFmServiceForTesting(LastFmService service) {
    _lastFmServiceOverride = service;
  }

  /// Reset all scrobbling and history deduplication flags on new track transition.
  void resetScrobbleState() {
    _hasScrobbled = false;
    _hasUpdatedNowPlaying = false;
    _hasRecordedHistory = false;
    _lastPositionSample = null;
    _accumulatedListenMs = 0;
  }

  /// Update Now Playing status on Last.fm once per track if authenticated.
  Future<void> updateNowPlaying(Song song) async {
    final service = _lastFmService;
    if (_hasUpdatedNowPlaying || service == null || !service.isAuthenticated) {
      return;
    }
    _hasUpdatedNowPlaying = true;
    try {
      await service.updateNowPlaying(
        track: song.title,
        artist: song.artist,
        album: song.album ?? '',
      );
    } catch (_) {}
  }

  /// Submit scrobble to Last.fm once actual listened time exceeds 4 minutes or 50%.
  Future<void> attemptScrobble(
    Song song,
    Duration position,
    Duration duration,
  ) async {
    _recordPositionSample(position);
    final service = _lastFmService;
    if (_hasScrobbled || service == null || !service.isAuthenticated) return;

    final listenedSeconds = _accumulatedListenMs / 1000.0;
    final shouldScrobble = listenedSeconds > 240 ||
        (duration.inSeconds > 0 &&
            listenedSeconds > duration.inSeconds * 0.5);

    if (shouldScrobble) {
      _hasScrobbled = true;
      try {
        await service.scrobble(
          track: song.title,
          artist: song.artist,
          album: song.album ?? '',
        );
      } catch (_) {}
    }
  }

  /// Record listening session in history and recommendation services once duration threshold is met.
  void attemptRecordListeningSession({
    required Song song,
    required Duration position,
    required Duration duration,
    required LibraryRepository libraryRepository,
    RecommendationService? recommendationService,
  }) {
    if (_hasRecordedHistory) return;

    final listenedSeconds = _accumulatedListenMs / 1000.0;
    final meetsThreshold = listenedSeconds >= 30 ||
        (duration.inSeconds > 0 &&
            listenedSeconds >= duration.inSeconds * 0.5) ||
        listenedSeconds >= 240;

    if (meetsThreshold) {
      final now = DateTime.now();
      if (_lastRecordedSongId == song.playableId &&
          _lastRecordedTime != null &&
          now.difference(_lastRecordedTime!).inSeconds < 30) {
        _hasRecordedHistory = true;
        return;
      }

      _hasRecordedHistory = true;
      _lastRecordedSongId = song.playableId;
      _lastRecordedTime = now;
      unawaited(libraryRepository.addToHistory(song));
      recommendationService?.recordPlay(song);
    }
  }

  /// Finalize track history recording when playback completes.
  void handleTrackCompleted({
    required Song? currentSong,
    required LibraryRepository libraryRepository,
    RecommendationService? recommendationService,
  }) {
    if (!_hasRecordedHistory && currentSong != null) {
      _hasRecordedHistory = true;
      _lastRecordedSongId = currentSong.playableId;
      _lastRecordedTime = DateTime.now();
      unawaited(libraryRepository.addToHistory(currentSong));
      recommendationService?.recordPlay(currentSong);
    }
  }
}
