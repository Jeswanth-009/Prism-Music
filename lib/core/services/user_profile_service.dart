import 'dart:async';
import 'kids_mode_service.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/entities/user_profile.dart';

/// Service managing local user profiles on multi-user or shared devices.
class UserProfileService {
  static final UserProfileService instance = UserProfileService._();
  UserProfileService._();
  factory UserProfileService() => instance;

  static const String _boxName = 'user_profiles_box';
  static const String _activeIdKey = '__active_profile_id__';

  static final UserProfile defaultProfile = UserProfile(
    id: 'default',
    name: 'Primary',
    avatarEmoji: '🎧',
    avatarColorValue: 0xFF8B7BFF,
    createdAt: DateTime(2026, 1, 1),
  );

  Box? _box;
  final _profileController = StreamController<UserProfile>.broadcast();
  UserProfile? _activeProfile;
  bool _initialized = false;
  bool _switching = false;
  bool get isSwitching => _switching;
  Future<void> Function(String profileId)? prepareProfileSwitch;
  Future<void> Function(String profileId)? removeProfileCredentials;

  String scopedBoxName(String name, {String? profileId}) {
    final id = profileId ?? getActiveProfile().id;
    return id == 'default' ? name : '${name}_$id';
  }

  Stream<UserProfile> get activeProfileStream => _profileController.stream;

  Future<void> initialize() async {
    if (_initialized && _box != null && _box!.isOpen) return;

    try {
      _box = await Hive.openBox(_boxName);
      if (_box!.isEmpty || !_box!.containsKey(defaultProfile.id)) {
        await _box!.put(defaultProfile.id, defaultProfile.toMap());
      }

      final activeId = _box!.get(_activeIdKey) as String? ?? defaultProfile.id;
      final raw = _box!.get(activeId);
      if (raw != null && raw is Map) {
        _activeProfile = UserProfile.fromMap(raw);
      } else {
        _activeProfile = defaultProfile;
      }
      _initialized = true;
      // Publish persisted profile so listeners attached before initialize()
      // (such as LocalDataSource) switch to the correct profile scope (M19).
      _profileController.add(_activeProfile!);
    } catch (e) {
      debugPrint('UserProfileService: Initialization warning: $e');
      _initialized = false;
      rethrow;
    }
  }

  Future<void> reloadAfterRestore() async {
    _initialized = false;
    await initialize();
    await prepareProfileSwitch?.call(getActiveProfile().id);
  }

  /// Get currently active profile
  UserProfile getActiveProfile() {
    return _activeProfile ?? defaultProfile;
  }

  /// Get all registered profiles
  List<UserProfile> getAllProfiles() {
    if (_box == null || !_box!.isOpen) return [defaultProfile];

    final profiles = <UserProfile>[];
    for (final key in _box!.keys) {
      if (key == _activeIdKey) continue;
      final val = _box!.get(key);
      if (val is Map) {
        profiles.add(UserProfile.fromMap(val));
      }
    }

    if (profiles.isEmpty) {
      profiles.add(defaultProfile);
    }
    return profiles;
  }

  /// Create a new local profile
  Future<UserProfile> createProfile({
    required String name,
    String avatarEmoji = '🎵',
    int avatarColorValue = 0xFF8B7BFF,
    bool isKidsMode = false,
  }) async {
    await initialize();
    if (getActiveProfile().isKidsMode)
      throw StateError('Profile creation requires an adult profile');
    if (isKidsMode && !KidsModeService.instance.hasPin)
      throw StateError('Set a parent PIN before creating a child profile');
    final id = 'profile_${DateTime.now().millisecondsSinceEpoch}';
    final profile = UserProfile(
      id: id,
      name: name.trim().isEmpty ? 'User' : name.trim(),
      avatarEmoji: avatarEmoji,
      avatarColorValue: avatarColorValue,
      isKidsMode: isKidsMode,
      createdAt: DateTime.now(),
    );

    await _box?.put(id, profile.toMap());
    return profile;
  }

  /// Switch active profile
  Future<void> switchProfile(String profileId, {String? pin}) async {
    if (_switching) throw StateError('A profile switch is already in progress');
    _switching = true;
    try {
    await initialize();
    if (getActiveProfile().isKidsMode && profileId != getActiveProfile().id) {
      final kids = KidsModeService.instance;
      if (!kids.hasPin || pin == null || !kids.verifyPin(pin)) {
        throw StateError('Parent PIN required to leave a child profile');
      }
    }
    final raw = _box?.get(profileId);
    if (raw != null && raw is Map) {
      final updated = UserProfile.fromMap(
        raw,
      ).copyWith(lastActiveAt: DateTime.now());
      if (updated.isKidsMode && !KidsModeService.instance.hasPin) {
        throw StateError('Set a parent PIN before switching to a child profile');
      }
      final previousId = getActiveProfile().id;
      await prepareProfileSwitch?.call(profileId);
      try {
        await _box?.put(profileId, updated.toMap());
        await _box?.put(_activeIdKey, profileId);
      } catch (_) {
        await prepareProfileSwitch?.call(previousId);
        rethrow;
      }
      _activeProfile = updated;
      _profileController.add(updated);
    } else {
      throw StateError('Profile does not exist');
    }
    } finally {
      _switching = false;
    }
  }

  /// Update an existing profile
  Future<void> updateProfile(UserProfile profile) async {
    await initialize();
    if (getActiveProfile().isKidsMode) {
      throw StateError('Profile editing requires an adult profile');
    }
    await _box?.put(profile.id, profile.toMap());
    if (_activeProfile?.id == profile.id) {
      _activeProfile = profile;
      _profileController.add(profile);
    }
  }

  /// Delete a profile and clean up its profile-scoped Hive boxes.
  /// Cannot delete the sole remaining profile or the built-in default profile.
  Future<bool> deleteProfile(String profileId) async {
    await initialize();
    if (profileId == defaultProfile.id || getActiveProfile().isKidsMode)
      return false;
    final all = getAllProfiles();
    if (all.length <= 1) return false;

    if (_activeProfile?.id == profileId) {
      await switchProfile(defaultProfile.id);
    }
    await removeProfileCredentials?.call(profileId);
    await _box?.delete(profileId);

    // Clean up profile-scoped Hive boxes so deleted users' history/likes/playlists
    // are not left orphaned on disk.
    for (final base in const [
      'listening_history',
      'liked_songs',
      'search_history',
      'playlists',
      'favorite_artists',
      'prism_queue_session',
      'podcast_subscriptions_box',
      'podcast_progress_box',
      'user_taste_profile',
      'downloads',
    ]) {
      final boxName = '${base}_$profileId';
      try {
        if (Hive.isBoxOpen(boxName)) {
          await Hive.box(boxName).close();
        }
        await Hive.deleteBoxFromDisk(boxName);
      } catch (e) {
        debugPrint('UserProfileService: Failed deleting box $boxName: $e');
      }
    }

    return true;
  }

  @visibleForTesting
  void resetForTest() {
    _activeProfile = defaultProfile;
    _initialized = false;
  }

  void dispose() {
    _profileController.close();
  }
}
