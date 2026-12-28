import 'package:flutter/material.dart';

import '../../domain/entities/song.dart';

/// Represents an algorithmic Daily Mix clustered on the user's device
class DailyMix {
  final String id;
  final String title;
  final String subtitle;
  final List<String> topArtists;
  final List<String> artworkUrls;
  final Color primaryAccent;
  final Color secondaryAccent;
  final List<Song> songs;

  const DailyMix({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.topArtists,
    required this.artworkUrls,
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.songs,
  });
}

/// Service that algorithmically clusters local listening history,
/// liked songs, and seed tracks into personalized Daily Mixes 1 through 6.
class DailyMixService {
  static final DailyMixService _instance = DailyMixService._internal();
  static DailyMixService get instance => _instance;
  DailyMixService._internal();

  static const List<(Color, Color)> _mixPalettes = [
    (Color(0xFFFF5722), Color(0xFFFF9800)), // Mix 1: Coral / Warm Flame
    (Color(0xFF00B0FF), Color(0xFF00E5FF)), // Mix 2: Cyan / Electric Blue
    (Color(0xFF9C27B0), Color(0xFFE040FB)), // Mix 3: Purple / Magenta
    (Color(0xFF00E676), Color(0xFF1DE9B6)), // Mix 4: Emerald / Mint
    (Color(0xFFFFD600), Color(0xFFFFAB00)), // Mix 5: Amber / Sunburst
    (Color(0xFF3D5AFE), Color(0xFF651FFF)), // Mix 6: Indigo / Deep Violet
  ];

  /// Generate up to 6 Daily Mixes clustered by artist / mood from local data.
  List<DailyMix> generateDailyMixes({
    required List<Song> history,
    required List<Song> likedSongs,
    List<Song> seedTracks = const [],
  }) {
    // Combine all user data, deduplicating by ID
    final seenIds = <String>{};
    final allSongs = <Song>[];

    for (final s in [...history, ...likedSongs, ...seedTracks]) {
      // Keep unknown-duration tracks (Duration.zero) while filtering short clips (1..44s).
      if (seenIds.add(s.playableId) &&
          (s.duration == Duration.zero || s.duration.inSeconds >= 45)) {
        allSongs.add(s);
      }
    }

    if (allSongs.isEmpty) {
      return const [];
    }

    // 1. Group songs by primary artist
    final artistBuckets = <String, List<Song>>{};
    for (final song in allSongs) {
      final primaryArtist = _extractPrimaryArtist(song.artist);
      if (primaryArtist.isEmpty) continue;
      artistBuckets.putIfAbsent(primaryArtist, () => []).add(song);
    }

    // Sort artists by song count descending
    final sortedArtists = artistBuckets.keys.toList()
      ..sort(
        (a, b) => artistBuckets[b]!.length.compareTo(artistBuckets[a]!.length),
      );

    final mixes = <DailyMix>[];
    // Keep an artist's songs together where possible. Distribute the
    // leftovers across other mixes instead of replaying an exhausted pool.
    final count = (allSongs.length ~/ 5).clamp(1, 6);

    final ordered = [
      for (final artist in sortedArtists) ...artistBuckets[artist]!,
      ...allSongs.where((s) => _extractPrimaryArtist(s.artist).isEmpty),
    ];
    final total = ordered.length.clamp(1, count * 15);
    for (var i = 0; i < count; i++) {
      final mixNum = i + 1;
      final palette = _mixPalettes[i];
      final mixSongs = ordered.sublist(
        i * total ~/ count,
        (i + 1) * total ~/ count,
      );
      final mixArtists = mixSongs
          .map((s) => _extractPrimaryArtist(s.artist))
          .where((a) => a.isNotEmpty)
          .toSet()
          .take(4)
          .toList();

      // Extract up to 4 distinct artwork URLs for the 2x2 quad collage
      final quadArtworks = <String>[];
      for (final s in mixSongs) {
        final url = s.thumbnailUrl;
        if (url.isNotEmpty && !quadArtworks.contains(url)) {
          quadArtworks.add(url);
          if (quadArtworks.length == 4) break;
        }
      }

      // If fewer than 4 artworks, replicate or fill
      while (quadArtworks.isNotEmpty && quadArtworks.length < 4) {
        quadArtworks.add(quadArtworks.first);
      }

      final subtitle = mixArtists.isNotEmpty
          ? '${mixArtists.take(3).join(', ')} and more'
          : 'Based on what you play';

      mixes.add(
        DailyMix(
          id: 'daily_mix_$mixNum',
          title: 'Daily Mix $mixNum',
          subtitle: subtitle,
          topArtists: mixArtists,
          artworkUrls: quadArtworks,
          primaryAccent: palette.$1,
          secondaryAccent: palette.$2,
          songs: mixSongs,
        ),
      );
    }

    return mixes;
  }

  String _extractPrimaryArtist(String rawArtist) {
    if (rawArtist.isEmpty) return '';
    final cleaned = rawArtist
        .split(RegExp(r',|&|ft\.|feat\.|\bwith\b|;|\/', caseSensitive: false))
        .first
        .trim();
    return cleaned;
  }
}
