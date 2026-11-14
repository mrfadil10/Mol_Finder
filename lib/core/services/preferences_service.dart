import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../views/protein_view/render/projection.dart';

class PreferencesService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const String _favoritesKey = 'user_favorite_ligands';
  static const String _onboardingKey = 'has_seen_onboarding_v1';
  static const String _defaultModeKey = 'pref_default_3d_mode';
  static const String _autoRotateKey = 'pref_auto_rotate_enabled';

  // --- Favorites System (Bonus VII.5) ---
  static Future<Set<String>> getFavorites() async {
    try {
      final raw = await _storage.read(key: _favoritesKey);
      if (raw == null || raw.isEmpty) return {};
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => e.toString().toUpperCase()).toSet();
    } catch (_) {
      return {};
    }
  }

  static Future<bool> toggleFavorite(String ligandId) async {
    final clean = ligandId.trim().toUpperCase();
    final favs = await getFavorites();
    bool isNowFav;
    if (favs.contains(clean)) {
      favs.remove(clean);
      isNowFav = false;
    } else {
      favs.add(clean);
      isNowFav = true;
    }
    await _storage.write(key: _favoritesKey, value: jsonEncode(favs.toList()));
    return isNowFav;
  }

  static Future<bool> isFavorite(String ligandId) async {
    final favs = await getFavorites();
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
