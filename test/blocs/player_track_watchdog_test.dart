import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_music/core/services/playback_reliability_service.dart';
import 'package:prism_music/presentation/blocs/player/player_bloc.dart';
import 'package:prism_music/presentation/blocs/player/player_event.dart';
import 'package:prism_music/presentation/blocs/player/player_state.dart';

import '../helpers/fakes.dart';

/// A player running in queue mode whose current-index stream the test drives
/// by hand, standing in for the native queue advancing on its own.
class _QueueModePlayer extends FakeAudioPlayerService {
  final _indexCtrl = StreamController<int?>.broadcast();

  @override
  Future<void> pause() async {
    isPlayingFlag = false;
  }

  @override
  bool get isQueueMode => true;

  @override
  Stream<int?> get currentIndexStream => _indexCtrl.stream;

  final bufferingEvents = StreamController<bool>.broadcast();
  @override
  Stream<bool> get bufferingStream => bufferingEvents.stream;
  @override
  Duration? get duration => const Duration(seconds: 197);
  final seeks = <Duration>[];
  @override
  Future<void> seek(Duration position) async {
    seeks.add(position);
  }

  Future<void> closeEvents() async {
    await bufferingEvents.close();
    await _indexCtrl.close();
  }

  void emitIndex(int? index) => _indexCtrl.add(index);
}

/// Records which songs had their cached stream dropped, so the tests can
/// prove a recovery re-resolves instead of reusing the stuck stream.
class _RecordingMediaResolver extends FakeMediaResolver {
  final List<String> invalidated = [];

  @override
  void invalidate(String songId) => invalidated.add(songId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    ensureWidgetTestHive();
  });

  late _QueueModePlayer player;
  late _RecordingMediaResolver resolver;
  late PlayerBloc bloc;

  final queue = [song('a', 'Song A'), song('b', 'Song B'), song('c', 'Song C')];

  setUp(() {
    player = _QueueModePlayer()..isPlayingFlag = true;
    resolver = _RecordingMediaResolver();
    bloc = PlayerBloc(
      musicRepository: FakeMusicRepository(),
      libraryRepository: FakeLibraryRepository(),
      audioPlayerService: player,
      audioFocus: FakeAudioFocusOrchestrator(),
      mediaResolver: resolver,
      reliability: PlaybackReliabilityService(),
      streamLoader: FakeStreamLoader(),
      downloadService: FakeDownloadService(),
      // Far shorter than the real 15s so the tests stay quick, but wide
      // enough that a slow step on a loaded CI runner (cold code, GC) between
      // emitting an index and the test's next action cannot trip it early.
      trackStartWatchdogTimeout: const Duration(milliseconds: 600),
    );
    // "Song A" is playing normally at the head of the queue.
    bloc.emit(
      bloc.state.copyWith(
        currentSong: queue[0],
        queue: queue,
        queueIndex: 0,
        status: PlayerStatus.playing,
        position: const Duration(seconds: 42),
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    await player.closeEvents();
  });

  // For the "nothing should happen" cases: comfortably longer than the 600ms
  // watchdog above, so a wrongly-armed timer would certainly have fired.
  Future<void> waitPastWatchdog() async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await pumpEventQueue();
  }

  test(
    'mid-track stall re-resolves and seeks to the interrupted position',
    () async {
      player.bufferingEvents.add(true);
      await pumpEventQueue();
      expect(bloc.state.isBuffering, isTrue);
      await waitFor(() => player.seeks.isNotEmpty);
      expect(player.seeks.last, const Duration(seconds: 42));
      expect(resolver.invalidated, contains('a'));
      expect(bloc.state.queueIndex, 0);
    },
  );

  test('transient rebuffer clears without replacing the stream', () async {
    player.bufferingEvents.add(true);
    await pumpEventQueue();
    player.bufferingEvents.add(false);
    await waitPastWatchdog();
    expect(bloc.state.isPlaying, isTrue);
    expect(bloc.state.loadingStage, PlayerLoadingStage.none);
    expect(resolver.invalidated, isEmpty);
  });

  test('pause during buffering prevents a later restart', () async {
    player.bufferingEvents.add(true);
    await pumpEventQueue();
    bloc.add(const TogglePlayPauseEvent());
    await waitPastWatchdog();
    expect(bloc.state.status, PlayerStatus.paused);
    expect(resolver.invalidated, isEmpty);
  });

  test('advancing during a stall retires the old recovery', () async {
    player.bufferingEvents.add(true);
    await pumpEventQueue();
    player.emitIndex(1);
    await pumpEventQueue();
    bloc.add(const PositionUpdateEvent(Duration(seconds: 5)));
    await waitPastWatchdog();
    expect(bloc.state.currentSong?.id, 'b');
    expect(resolver.invalidated, isEmpty);
  });

  test(
    'native duration survives an index event with unknown chart runtime',
    () async {
      bloc.emit(
        bloc.state.copyWith(
          queue: [
            queue.first,
            queue[1].copyWith(duration: Duration.zero),
          ],
        ),
      );
      bloc.add(const DurationUpdateEvent(Duration(seconds: 197)));
      await pumpEventQueue();
      player.emitIndex(1);
      await pumpEventQueue();
      expect(bloc.state.currentSong?.id, 'b');
      expect(bloc.state.duration, const Duration(seconds: 197));
    },
  );

  group('PlayerBloc track-start watchdog', () {
    test('recovers a native auto-advance that never starts playing', () async {
      player.emitIndex(1); // the native queue moves on to "Song B"...
      await pumpEventQueue();
      expect(bloc.state.currentSong?.id, 'b');
      expect(bloc.state.queueIndex, 1);
      expect(bloc.state.position, Duration.zero);

      // ...but no audio ever arrives: the position never leaves zero. Poll
      // for the recovery rather than sleeping a fixed time, so the check
      // cannot race the retry that follows it.
      await waitFor(() => bloc.state.status == PlayerStatus.loading);

      // The stall goes through the normal playback-error policy: the stuck
      // stream is dropped from the cache and playback is retried, instead of
      // the player staying silent forever.
      expect(bloc.state.errorMessage, 'Retrying playback...');
      expect(bloc.state.currentSong?.id, 'b');
      expect(resolver.invalidated, contains('b'));
    });

    test('leaves a track that is making progress alone', () async {
      player.emitIndex(1);
      await pumpEventQueue();

      // Audio flows: the position moves well past the start threshold.
      bloc.emit(bloc.state.copyWith(position: const Duration(seconds: 3)));

      await waitPastWatchdog();

      expect(bloc.state.status, PlayerStatus.playing);
      expect(bloc.state.errorMessage, isNull);
      expect(resolver.invalidated, isEmpty);
    });

    test('does not treat a paused player as stalled', () async {
      player.emitIndex(1);
      await pumpEventQueue();

      player.isPlayingFlag = false;
      bloc.add(const PauseEvent()); // explicit user pause
      await pumpEventQueue();

      await waitPastWatchdog();

      expect(bloc.state.status, isNot(PlayerStatus.loading));
      expect(bloc.state.errorMessage, isNull);
      expect(resolver.invalidated, isEmpty);
    });

    test('is not armed when the reported index did not change', () async {
      // Right after a queue load the player re-reports the index it is on.
      bloc.emit(bloc.state.copyWith(position: Duration.zero));
      player.emitIndex(0);

      await waitPastWatchdog();

      expect(bloc.state.status, PlayerStatus.playing);
      expect(bloc.state.errorMessage, isNull);
      expect(resolver.invalidated, isEmpty);
    });

    test('a stale watchdog never acts on the track that replaced it', () async {
      player.emitIndex(1);
      await pumpEventQueue();
      player.emitIndex(2); // skipped again before "Song B" ever started
      await pumpEventQueue();
      expect(bloc.state.currentSong?.id, 'c');

      // "Song C", unlike "Song B", is making progress.
      bloc.emit(bloc.state.copyWith(position: const Duration(seconds: 3)));

      await waitPastWatchdog();

      expect(bloc.state.status, PlayerStatus.playing);
      expect(bloc.state.currentSong?.id, 'c');
      expect(bloc.state.errorMessage, isNull);
      expect(resolver.invalidated, isEmpty);
    });
  });
}
