import '../../../domain/entities/song.dart';

/// Keep chart ranks intact. Use distinct songs and lead artists for discovery.
class HomeFeedSelection {
  const HomeFeedSelection(this.picks, this.recommendations);
  final List<Song> picks;
  final List<Song> recommendations;

  factory HomeFeedSelection.build({
    required List<Song> recommended,
    required List<Song> ranked,
    required List<Song> recent,
    required List<Song> liked,
    required bool showPicks,
  }) {
    final seenIds = <String>{};
    final seenTitles = <String>{};
    final artists = <String>{};
    final picks = <Song>[];
    final remaining = <Song>[];
    final alternate = <Song>[];
    String identity(Song song) =>
        '${song.title.trim()}|${song.artist.trim()}'.toLowerCase();
    final leaders = ranked.take(3).map(identity).toSet();
    final played = recent.take(3).map(identity).toSet();
    for (final song in recommended) {
      if (!seenIds.add(song.playableId) || !seenTitles.add(identity(song))) {
        continue;
      }
      final artist = song.artist.trim().toLowerCase();
      if (showPicks &&
          picks.length < 3 &&
          !leaders.contains(identity(song)) &&
          !played.contains(identity(song)) &&
          artists.add(artist)) {
        picks.add(song);
      } else {
        remaining.add(song);
      }
    }
    if (showPicks) {
      for (final song in [
        ...liked,
        ...recent,
        ...ranked.skip(3),
        ...ranked.take(3),
      ]) {
        if (!seenIds.add(song.playableId) || !seenTitles.add(identity(song))) {
          continue;
        }
        alternate.add(song);
      }
      for (final song in [...remaining, ...alternate]) {
        if (picks.length >= 3) break;
        picks.add(song);
        remaining.remove(song);
        alternate.remove(song);
      }
      picks.addAll(alternate.take(9 - picks.length));
    }
    return HomeFeedSelection(picks, remaining);
  }
}
