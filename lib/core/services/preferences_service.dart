import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../views/protein_view/render/projection.dart';

class PreferencesService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const String _favoritesPrefix = 'favs_user_';
  static const String _legacyFavoritesKey = 'user_favorite_ligands';
  static const String _onboardingKey = 'has_seen_onboarding_v1';
  static const String _defaultModeKey = 'pref_default_3d_mode';
  static const String _autoRotateKey = 'pref_auto_rotate_enabled';

  static String _keyForUser(String? username) {
    final clean = username?.trim().toLowerCase();
    if (clean == null || clean.isEmpty) {
      return _legacyFavoritesKey;
    }
    return '$_favoritesPrefix$clean';
  }

  // --- Favorites System (Per User) ---
  static Future<Set<String>> getFavorites({String? username}) async {
    try {
      final userKey = _keyForUser(username);
      final raw = await _storage.read(key: userKey);

      if (raw == null || raw.isEmpty) return {};
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => e.toString().toUpperCase()).toSet();
    } catch (_) {
      return {};
    }
  }

  static Future<bool> toggleFavorite(String ligandId, {String? username}) async {
    final clean = ligandId.trim().toUpperCase();
    final favs = await getFavorites(username: username);
    bool isNowFav;
    if (favs.contains(clean)) {
      favs.remove(clean);
      isNowFav = false;
    } else {
      favs.add(clean);
      isNowFav = true;
    }
    final userKey = _keyForUser(username);
    await _storage.write(key: userKey, value: jsonEncode(favs.toList()));
    return isNowFav;
  }

  static Future<bool> isFavorite(String ligandId, {String? username}) async {
    final favs = await getFavorites(username: username);
    return favs.contains(ligandId.trim().toUpperCase());
  }

  // --- Onboarding Flow (Bonus VII.2) ---
  static Future<bool> hasSeenOnboarding() async {
    final val = await _storage.read(key: _onboardingKey);
    return val == 'true';
  }

  static Future<void> setOnboardingCompleted() async {
    await _storage.write(key: _onboardingKey, value: 'true');
  }

  static Future<void> resetOnboarding() async {
    await _storage.delete(key: _onboardingKey);
  }

  // --- Default Visualization Model (Bonus VII.2 Settings) ---
  static Future<VisualizationMode> getDefaultMode() async {
    final val = await _storage.read(key: _defaultModeKey);
    if (val == null) return VisualizationMode.ballAndStick;
    switch (val) {
      case 'spaceFilling':
        return VisualizationMode.spaceFilling;
      case 'stick':
        return VisualizationMode.stick;
      case 'wireframe':
        return VisualizationMode.wireframe;
      case 'ballAndStick':
      default:
        return VisualizationMode.ballAndStick;
    }
  }

  static Future<void> setDefaultMode(VisualizationMode mode) async {
    await _storage.write(key: _defaultModeKey, value: mode.name);
  }

  // --- Turntable Auto-Rotation (Bonus VII.5 / VII.3) ---
  static Future<bool> isAutoRotateEnabled() async {
    final val = await _storage.read(key: _autoRotateKey);
    return val == 'true';
  }

  static Future<void> setAutoRotateEnabled(bool enabled) async {
    await _storage.write(key: _autoRotateKey, value: enabled.toString());
  }
}
