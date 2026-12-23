import 'package:equatable/equatable.dart';

/// Broad classification of playable media items across the app.
enum MediaKind {
  song,
  podcastEpisode,
  localAudio,
  musicVideo,
}

/// Tri-state explicit metadata so unknown content is never falsely labeled clean.
enum ExplicitState {
  explicit,
  clean,
  unknown,
}

/// Immutable canonical reference identifying a recording across providers.
class MediaReference extends Equatable {
  final String storageId;
  final MediaKind mediaKind;
  final String title;
  final String artist;
  final Duration? duration;
  final ExplicitState explicitState;
  final String? youtubeId;
  final String? jioSaavnId;
  final String? spotifyId;
  final String? isrc;
  final String? provenance;

  const MediaReference({
    required this.storageId,
    required this.mediaKind,
    required this.title,
    required this.artist,
    this.duration,
    this.explicitState = ExplicitState.unknown,
    this.youtubeId,
    this.jioSaavnId,
    this.spotifyId,
    this.isrc,
    this.provenance,
  });

  @override
  List<Object?> get props => [
        storageId,
        mediaKind,
        title,
        artist,
        duration,
        explicitState,
        youtubeId,
        jioSaavnId,
        spotifyId,
        isrc,
        provenance,
      ];
}

/// Queue entry with a unique [occurrenceId] so duplicate tracks in a queue
/// remain independently addressable during reorder, remove, and playback.
class QueueItem extends Equatable {
  final String occurrenceId;
  final MediaReference reference;
  final String? origin;

  const QueueItem({
    required this.occurrenceId,
    required this.reference,
    this.origin,
  });

  @override
  List<Object?> get props => [occurrenceId, reference, origin];
}

/// Normalized failure categories returned by external providers.
enum ProviderFailureKind {
  notFound,
  geoRestricted,
  rateLimited,
  timeout,
  networkError,
  authError,
  canceled,
  invalidResponse,
}

/// Typed provider result preventing callers from collapsing errors into empty lists.
sealed class ProviderOutcome<T> {
  const ProviderOutcome();
}

final class ProviderSuccess<T> extends ProviderOutcome<T> {
  final T value;
  final String provider;
  final double? matchConfidence;

  const ProviderSuccess(
    this.value, {
    required this.provider,
    this.matchConfidence,
  });
}

final class ProviderFailureResult<T> extends ProviderOutcome<T> {
  final ProviderFailureKind kind;
  final String provider;
  final String message;

  const ProviderFailureResult({
    required this.kind,
    required this.provider,
    required this.message,
  });
}
