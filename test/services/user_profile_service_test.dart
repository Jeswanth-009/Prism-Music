import 'dart:async';
import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:prism_music/core/services/download_service.dart';
import 'package:prism_music/core/services/settings_service.dart';
import 'package:prism_music/core/services/lastfm_service.dart';
import '../helpers/fakes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_music/core/services/user_profile_service.dart';
import 'package:prism_music/domain/entities/user_profile.dart';

void main() {
  test('switches download and credential scopes and rejects concurrent switches', () async {
    final dir = await Directory.systemTemp.createTemp('prism_profile_isolation');
    Hive.init(dir.path);
    final profiles = UserProfileService.instance;
    profiles.resetForTest();
    final secure = FakeSecureStorage();
    SettingsService.resetForTesting(secureStorage: secure);
    final settings = SettingsService.instance;
    final lastfm = LastFmService(secureStorage: secure);
    await settings.initialize();
    await profiles.initialize();
    final downloads = DownloadService(FakeStreamLoader());
    await downloads.initialize();
    addTearDown(() async {
      profiles.prepareProfileSwitch = null;
      profiles.resetForTest();
      await Hive.close();
      await dir.delete(recursive: true);
    });
    await settings.setSpotifyClientId('primary-id');
    await settings.setSpotifyClientSecret('primary-secret');
    await lastfm.setCustomCredentials(apiKey: 'primary-key', apiSecret: 'primary-secret');
    await downloads.downloadBox!.put('same', {'title': 'Primary', 'isExplicit': false});
    final other = await profiles.createProfile(name: 'Other');
    final waiting = Completer<void>();
    final entered = Completer<void>();
    profiles.prepareProfileSwitch = (id) async {
      if (id == other.id && !entered.isCompleted) {
        entered.complete();
        await waiting.future;
      }
      await downloads.prepareProfile(id);
      await settings.prepareAccountProfile(id);
      await lastfm.prepareAccountProfile(id);
    };
    final switching = profiles.switchProfile(other.id);
    await entered.future;
    await expectLater(profiles.switchProfile('default'), throwsStateError);
    expect(settings.spotifyClientId, isNull);
    waiting.complete();
    await switching;
    expect(downloads.downloadBox!.containsKey('same'), isFalse);
    expect(settings.spotifyClientId, isNull);
    expect(lastfm.hasCustomCredentials, isFalse);
    await settings.setSpotifyClientId('other-id');
    await downloads.downloadBox!.put('same', {'title': 'Other'});
    await profiles.switchProfile('default');
    expect(settings.spotifyClientId, 'primary-id');
    expect(lastfm.hasCustomCredentials, isTrue);
    expect((downloads.downloadBox!.get('same') as Map)['title'], 'Primary');
    await profiles.switchProfile(other.id);
    expect(settings.spotifyClientId, 'other-id');
    expect((downloads.downloadBox!.get('same') as Map)['title'], 'Other');
  });

  group('UserProfileService & UserProfile', () {
    test('UserProfile serialization toMap and fromMap preserves fields', () {
      final profile = UserProfile(
        id: 'test_123',
        name: 'Family Kid',
        avatarEmoji: '🦄',
        avatarColorValue: 0xFFFF416C,
        isKidsMode: true,
        createdAt: DateTime(2026, 5, 1),
      );

      final map = profile.toMap();
      final restored = UserProfile.fromMap(map);

      expect(restored.id, equals(profile.id));
      expect(restored.name, equals(profile.name));
      expect(restored.avatarEmoji, equals('🦄'));
      expect(restored.avatarColorValue, equals(0xFFFF416C));
      expect(restored.isKidsMode, isTrue);
    });

    test('defaultProfile is properly configured with primary settings', () {
      final def = UserProfileService.defaultProfile;
      expect(def.id, equals('default'));
      expect(def.name, equals('Primary'));
      expect(def.avatarEmoji, isNotEmpty);
      expect(def.isKidsMode, isFalse);
    });

    test('getActiveProfile returns fallback when uninitialized', () {
      final service = UserProfileService();
      final active = service.getActiveProfile();
      expect(active, isNotNull);
      expect(active.id, equals('default'));
    });
  });
}
