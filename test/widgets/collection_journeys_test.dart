import 'package:prism_music/core/providers/stream_resolvers.dart';
import 'package:prism_music/presentation/widgets/prism/prism_song_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart' show Right;
import 'package:prism_music/core/di/injection.dart';
import 'package:prism_music/core/mappers/ytmusic_api_mappers.dart';
import 'package:prism_music/core/services/curated_playlists.dart';
import 'package:prism_music/domain/entities/entities.dart';
import 'package:prism_music/domain/repositories/music_repository.dart';
import 'package:prism_music/presentation/pages/album_page.dart';
import 'package:prism_music/presentation/pages/artist_page.dart';
import 'package:prism_music/presentation/pages/curated_playlist_page.dart';
import 'package:prism_music/presentation/pages/playlist_detail_page.dart';
import 'package:prism_music/presentation/pages/remote_playlist_page.dart';
import 'package:prism_music/presentation/widgets/prism/collection_stage.dart';
import 'package:prism_music/presentation/blocs/library/library.dart';
import '../helpers/fakes.dart';

void main() {
  late FakeMusicRepository repo;
  final a = song('a', 'Side A', artist: 'Music Fan');
  final b = song('b', 'Side B', artist: 'Music Fan');
  final c = song('c', 'Side C', artist: 'Music Fan');
  setUp(() async {
    await getIt.reset();
    repo = FakeMusicRepository();
    getIt.registerSingleton<MusicRepository>(repo);
  });
  tearDown(() => getIt.reset());
  test('video soundtrack matches require a single exact title and album', () {
    final video = a.copyWith(
      title: 'Crazy Feeling Full Video Song | Nenu Sailaja Movie | Actor',
      source: MusicSource.youtubeMusic,
      duration: const Duration(seconds: 230),
    );
    final recording = b.copyWith(
      title: 'Crazy Feeling',
      album: 'Nenu Sailaja',
      source: MusicSource.jiosaavn,
      jioSaavnId: 'record',
      duration: const Duration(seconds: 209),
      isExplicit: false,
    );
    expect(soundtrackQuery(video), 'Crazy Feeling Nenu Sailaja');
    expect(soundtrackMatch(video, [recording]), recording);
    expect(soundtrackMatch(video, [recording, recording]), isNull);
    expect(
      soundtrackMatch(video, [recording.copyWith(album: 'Other')]),
      isNull,
    );
    expect(
      soundtrackMatch(video, [recording.copyWith(isExplicit: true)]),
      isNull,
    );
    expect(
      soundtrackMatch(video, [
        recording.copyWith(duration: const Duration(seconds: 120)),
      ]),
      isNull,
    );
  });
  test('page overlaps are omitted and intentional repeats are preserved', () {
    expect(
      appendPlaylistPage([a, b], [a, b, c, a], [
        [a, b],
      ]),
      [a, b, c, a],
    );
    expect(
      appendPlaylistPage([a, b, c], [a, b], [
        [a, b],
        [c],
      ]),
      [a, b, c],
    );
    expect(
      appendPlaylistPage([a, b], [b, c, b], [
        [a, b],
      ]),
      [a, b, b, c, b],
    );
  });
  test('recording credits retain album links and explicit markers', () {
    final s = songFromYtMusicApi({
      'videoId': 'track',
      'title': 'Track',
      'isExplicit': true,
      'album': {'name': 'Release', 'browseId': 'MPRE_1'},
    });
    expect(s.albumId, 'MPRE_1');
    final release = albumFromYtMusicApi({
      'artist': {'name': 'The Band', 'artistId': 'UCartist'},
    });
    expect(release.artist, 'The Band');
    expect(release.artists.single.id, 'UCartist');
    expect(s.isExplicit, isTrue);
    expect(matchesArtist('The Band', 'The Band Tribute'), isFalse);
    expect(matchesArtist('The Band', 'The Band & Guest'), isTrue);
    expect(trackSummary([a, b.copyWith(duration: Duration.zero)]), '2 tracks');
  });
  test(
    'soundtrack follows the provider album even with different credits',
    () async {
      final song = a.copyWith(
        album: 'Soundtrack',
        albumId: '12345',
        source: MusicSource.jiosaavn,
      );
      repo.albumResult = Right(
        Album(
          id: 'jiosaavn:12345',
          title: 'Soundtrack',
          artist: 'Composer',
          thumbnails: const Thumbnails(),
          songs: [song],
        ),
      );
      final release = await resolveRecordingAlbum(repo, song);
      expect(repo.lastAlbumIdRequested, 'jiosaavn:12345');
      expect(release?.artist, 'Composer');
    },
  );
  for (final mode in Brightness.values) {
    testWidgets('remove and undo target only the second occurrence $mode', (
      tester,
    ) async {
      final record = playlist(
        'duplicate',
        'Repeated tracks',
        songs: [a, b, a, c],
      );
      final library = FakeLibraryRepository()..playlists = [record];
      final bloc = LibraryBloc(
        libraryRepository: library,
        musicRepository: repo,
      )..add(const LoadLibraryEvent());
      addTearDown(bloc.close);
      await pumpTestWidget(
        tester,
        PlaylistDetailPage(playlist: record),
        brightness: mode,
        libraryBloc: bloc,
        size: const Size(420, 1000),
      );
      await tester.pumpAndSettle();
      final remove = find.byTooltip('Remove from playlist').at(2);
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(library.playlistSongsUpdated['duplicate'], [a, b, c]);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(library.playlistSongsUpdated['duplicate'], [a, b, a, c]);
    });

    testWidgets('no transport for empty filtered playlist $mode', (
      tester,
    ) async {
      await pumpTestWidget(
        tester,
        PlaylistDetailPage(
          playlist: playlist(
            'id',
            'Test',
            songs: [a, b],
            spotifyPlaylistId: 'spotify',
          ),
        ),
        brightness: mode,
        size: const Size(320, 660),
      );
      await tester.tap(find.byTooltip('Search in playlist'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'unavailable');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Shuffle'), findsNothing);
      expect(find.text('Play All'), findsNothing);
      expect(tester.takeException(), isNull);
    });
    testWidgets('album links to credited artist with matching results $mode', (
      tester,
    ) async {
      repo.searchResult = Right([
        a,
        b,
        song('x', 'Wrong artist', artist: 'Other'),
      ]);
      await pumpTestWidget(
        tester,
        AlbumPage(
          album: Album(
            id: 'MPRE_test',
            title: 'A longer album title with several words',
            artist: a.artist,
            thumbnails: const Thumbnails(),
            songs: [a, b],
          ),
        ),
        brightness: mode,
        size: const Size(320, 680),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(a.artist).first);
      await tester.pumpAndSettle();
      expect(find.byType(ArtistPage), findsOneWidget);
      expect(find.text('Side A'), findsOneWidget);
      expect(find.text('Wrong artist'), findsNothing);
      expect(tester.takeException(), isNull);
    });
    testWidgets('large text album and playlist headers remain usable $mode', (
      tester,
    ) async {
      for (final portrait in [true, false]) {
        await pumpTestWidget(
          tester,
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2),
            ),
            child: SingleChildScrollView(
              child: CollectionStage(
                portrait: portrait,
                title: 'A long record title with multiple featured artists',
                subtitle: 'Multiple artists and performers',
                label: 'Made for you',
                songs: [a, b],
                actions: [
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.favorite),
                  ),
                  IconButton(onPressed: () {}, icon: const Icon(Icons.radio)),
                ],
              ),
            ),
          ),
          brightness: mode,
          size: const Size(320, 640),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byTooltip('Shuffle'), findsOneWidget);
      }
    });
  }
  testWidgets('unavailable playlist offers a choice before searching', (
    tester,
  ) async {
    repo.playlistDetailsResult = Right(playlist('id', 'Empty'));
    await pumpTestWidget(
      tester,
      const CuratedPlaylistPage(
        playlist: CuratedPlaylist(
          id: 'local',
          name: 'Mix',
          playlistId: 'id',
          category: 'Music',
          gradient: [Colors.blue],
          icon: Icons.album,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.searchSongsCallCount, 0);
    expect(find.text('Explore suggested songs instead'), findsOneWidget);
  });
}
