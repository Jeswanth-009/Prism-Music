import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_music/core/services/download_service.dart';
import 'package:prism_music/core/services/settings_service.dart';
import 'package:prism_music/core/services/stream_loader_service.dart';
import 'package:prism_music/domain/entities/entities.dart';

import '../helpers/fakes.dart';

class _FakeStreamLoaderService implements StreamLoaderService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControllableAdapter implements HttpClientAdapter {
  final Map<String, Completer<void>> _inflight = {};
  final Map<String, Completer<Completer<void>>> _requestWaiters = {};

  /// Waits deterministically until the HTTP request for [path] reaches the adapter.
  Future<Completer<void>> waitForRequest(String path) {
    final existing = _inflight[path];
    if (existing != null) return Future.value(existing);
    return _requestWaiters
        .putIfAbsent(path, () => Completer<Completer<void>>())
        .future
        .timeout(const Duration(seconds: 5));
  }

  bool hasRequest(String path) => _inflight.containsKey(path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final completer = Completer<void>();
    _inflight[options.path] = completer;
    final waiter = _requestWaiters.remove(options.path);
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete(completer);
    }

    // Support cancellation
    cancelFuture?.then((_) {
      if (!completer.isCompleted) {
        completer.completeError(
          DioException(
            requestOptions: options,
            type: DioExceptionType.cancel,
          ),
        );
      }
    });

    await completer.future;

    // Return dummy valid audio bytes (>= 16KB with ID3 magic bytes)
    final bytes = Uint8List(20 * 1024);
    bytes[0] = 0x49;
    bytes[1] = 0x44;
    bytes[2] = 0x33;
    bytes[3] = 0x03;
    return ResponseBody(
      Stream.value(bytes),
      200,
      headers: {
        Headers.contentTypeHeader: ['audio/mp4'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Song _testSong(String id) {
  return Song(
    id: id,
    title: 'Song $id',
    artist: 'Artist',
    duration: const Duration(minutes: 3),
    thumbnails: const Thumbnails(),
    source: MusicSource.jiosaavn,
    streamUrl: 'https://example.com/audio_$id.m4a',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DownloadService downloadService;
  late _ControllableAdapter adapter;
  late Directory tempDir;

  setUp(() async {
    initTestHive('download_pool_test');
    await SettingsService.instance.initialize();
    await SettingsService.instance.setDownloadWifiOnly(false);

    tempDir = Directory.systemTemp.createTempSync('prism_dl_concurrency_');
    await SettingsService.instance.setDownloadFolderPath(tempDir.path);

    adapter = _ControllableAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    downloadService = DownloadService(_FakeStreamLoaderService(), dio: dio);
    await downloadService.initialize();
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  test('concurrency limiter caps active downloads at 3 and queues the rest', () async {
    final s1 = _testSong('s1');
    final s2 = _testSong('s2');
    final s3 = _testSong('s3');
    final s4 = _testSong('s4');
    final s5 = _testSong('s5');

    // Trigger 5 concurrent downloads and keep their futures to await completion.
    final f1 = downloadService.downloadSong(s1);
    final f2 = downloadService.downloadSong(s2);
    final f3 = downloadService.downloadSong(s3);
    final f4 = downloadService.downloadSong(s4);
    final f5 = downloadService.downloadSong(s5);

    // Wait deterministically until the first 3 requests hit the adapter.
    final c1 = await adapter.waitForRequest(s1.streamUrl!);
    final c2 = await adapter.waitForRequest(s2.streamUrl!);
    final c3 = await adapter.waitForRequest(s3.streamUrl!);

    expect(downloadService.getDownloadStatus('s1'), DownloadStatus.downloading);
    expect(downloadService.getDownloadStatus('s2'), DownloadStatus.downloading);
    expect(downloadService.getDownloadStatus('s3'), DownloadStatus.downloading);
    expect(downloadService.getDownloadStatus('s4'), DownloadStatus.queued);
    expect(downloadService.getDownloadStatus('s5'), DownloadStatus.queued);

    // Complete s1 and wait deterministically for s4 to be promoted and reach adapter.
    c1.complete();
    final c4 = await adapter.waitForRequest(s4.streamUrl!);
    await f1.timeout(const Duration(seconds: 5));

    expect(downloadService.getDownloadStatus('s1'), DownloadStatus.completed);
    expect(downloadService.getDownloadStatus('s4'), DownloadStatus.downloading);
    expect(downloadService.getDownloadStatus('s5'), DownloadStatus.queued);

    // Complete s2 and s3 to free remaining slots, wait for s5 to reach adapter.
    c2.complete();
    c3.complete();
    final c5 = await adapter.waitForRequest(s5.streamUrl!);
    await Future.wait([f2, f3]).timeout(const Duration(seconds: 5));

    expect(downloadService.getDownloadStatus('s5'), DownloadStatus.downloading);

    // Complete s4 and s5 and await every future explicitly.
    c4.complete();
    c5.complete();
    await Future.wait([f4, f5]).timeout(const Duration(seconds: 5));

    expect(downloadService.getDownloadStatus('s4'), DownloadStatus.completed);
    expect(downloadService.getDownloadStatus('s5'), DownloadStatus.completed);
  });

  test('cancelling a queued download removes it from the queue cleanly', () async {
    final s1 = _testSong('q1');
    final s2 = _testSong('q2');
    final s3 = _testSong('q3');
    final s4 = _testSong('q4');

    final f1 = downloadService.downloadSong(s1);
    final f2 = downloadService.downloadSong(s2);
    final f3 = downloadService.downloadSong(s3);
    final f4 = downloadService.downloadSong(s4);

    final c1 = await adapter.waitForRequest(s1.streamUrl!);
    final c2 = await adapter.waitForRequest(s2.streamUrl!);
    final c3 = await adapter.waitForRequest(s3.streamUrl!);

    expect(downloadService.getDownloadStatus('q4'), DownloadStatus.queued);

    // Cancel q4 while it is still waiting in queue.
    downloadService.cancelDownload('q4');
    expect(downloadService.getDownloadStatus('q4'), DownloadStatus.notDownloaded);

    // Finish active downloads and confirm q4 never reached the adapter.
    c1.complete();
    c2.complete();
    c3.complete();
    await Future.wait([f1, f2, f3, f4]).timeout(const Duration(seconds: 5));

    expect(adapter.hasRequest(s4.streamUrl!), isFalse);
  });
}
