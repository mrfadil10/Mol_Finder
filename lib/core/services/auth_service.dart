import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../platform/key_derivation.dart';

class AuthResult {
  final bool success;
  final String? errorMessage;

  const AuthResult.success() : success = true, errorMessage = null;
  const AuthResult.failure(this.errorMessage) : success = false;
}

class AuthService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static final LocalAuthentication _localAuth = LocalAuthentication();

  static const String _usersPrefix = 'user_';
  static const String _saltPrefix = 'salt_';
  static const String _lastUserKey = 'last_authenticated_user';

  /// PBKDF2 iteration count for new hashes. Mobile builds run PBKDF2 in pure
  /// Dart, which is slower than native code, so this is tuned to stay well
  /// under a second on a phone; raise it as devices get faster (old hashes
  /// keep their own count).
  static const int pbkdf2Iterations = 60000;
  static const String _hashScheme = 'pbkdf2-sha256';

  /// Derives password hashes without blocking the UI (see key_derivation).
  /// Tests swap in the pure-Dart version, because fake-async widget tests
  /// cannot wait on another isolate.
  @visibleForTesting
  static Future<List<int>> Function(
    List<int> password,
    List<int> salt,
    int iterations,
    int keyLength,
  )
  deriveKey = deriveKeyPbkdf2Sha256;

  /// Returns a self-describing hash: `pbkdf2-sha256$<iterations>$<hex>`.
  static Future<String> hashPassword(
    String password,
    String salt, {
    int iterations = pbkdf2Iterations,
  }) async {
    final key = await deriveKey(
      utf8.encode(password),
      utf8.encode(salt),
      iterations,
      32,
    );
    final hex = key.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '$_hashScheme\$$iterations\$$hex';
  }

  /// The scheme used before PBKDF2 (a bare hex digest). Only kept so that
  /// existing accounts can still sign in once and be upgraded.
  static String _legacyHash(String password, String salt) {
    final hmac = Hmac(sha256, utf8.encode(password));
    var digest = hmac.convert(utf8.encode(salt));
    for (int i = 0; i < 5000; i++) {
      digest = hmac.convert(digest.bytes);
    }
    return digest.toString();
  }

  /// Checks [password] against a stored hash of either scheme.
  static Future<bool> verifyPassword(
    String password,
    String salt,
    String stored,
  ) async {
    final parts = stored.split(r'$');
    if (parts.length == 3 && parts[0] == _hashScheme) {
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations < 1) return false;
      return constantTimeEquals(
        await hashPassword(password, salt, iterations: iterations),
        stored,
      );
    }
    return constantTimeEquals(_legacyHash(password, salt), stored);
  }

  static bool _needsRehash(String stored) =>
      stored != '' && !stored.startsWith('$_hashScheme\$$pbkdf2Iterations\$');

  /// Compares two strings without returning early on the first difference.
  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Generates a cryptographically random salt
  static String _generateSalt([int length = 32]) {
    final random = Random.secure();
    final values = List<int>.generate(length, (_) => random.nextInt(256));
    return base64Url.encode(values);
  }

  /// Validates password security rules:
  /// - Minimum 6 characters
  /// - At least one letter and one number
  static String? validatePassword(String password) {
    if (password.length < 6) {
      return 'Password must be at least 6 characters long.';
    }
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(password);
    final hasNumber = RegExp(r'[0-9]').hasMatch(password);
    if (!hasLetter || !hasNumber) {
      return 'Password must contain both letters and numbers.';
    }
    return null;
  }

  /// Validates username rules:
  /// - Minimum 3 characters
  /// - Alphanumeric and underscores
  static String? validateUsername(String username) {
    final clean = username.trim();
    if (clean.length < 3) {
      return 'Username must be at least 3 characters.';
    }
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(clean)) {
      return 'Username can only contain letters, numbers, and underscores.';
    }
    return null;
  }

  /// Registers a new user
  static Future<AuthResult> register(String username, String password) async {
    final userError = validateUsername(username);
    if (userError != null) return AuthResult.failure(userError);

    final passError = validatePassword(password);
    if (passError != null) return AuthResult.failure(passError);

    final cleanUser = username.trim().toLowerCase();

    // Check if user already exists
    final existing = await _storage.read(key: '$_usersPrefix$cleanUser');
    if (existing != null) {
      return const AuthResult.failure(
        'Username already exists. Please choose another.',
      );
    }

    final salt = _generateSalt();
    final hash = await hashPassword(password, salt);

    await _storage.write(key: '$_usersPrefix$cleanUser', value: hash);
    await _storage.write(key: '$_saltPrefix$cleanUser', value: salt);
    await _storage.write(key: _lastUserKey, value: cleanUser);

    return const AuthResult.success();
  }

  /// Logs in with username and password
  static Future<AuthResult> loginWithPassword(
    String username,
    String password,
  ) async {
    final cleanUser = username.trim().toLowerCase();
    final storedHash = await _storage.read(key: '$_usersPrefix$cleanUser');
    final storedSalt = await _storage.read(key: '$_saltPrefix$cleanUser');

    if (storedHash == null || storedSalt == null) {
      return const AuthResult.failure('Invalid username or password.');
    }

    final ok = await verifyPassword(password, storedSalt, storedHash);
    if (ok) {
      if (_needsRehash(storedHash)) {
        final upgraded = await hashPassword(password, storedSalt);
        await _storage.write(key: '$_usersPrefix$cleanUser', value: upgraded);
      }
      await _storage.write(key: _lastUserKey, value: cleanUser);
      return const AuthResult.success();
    } else {
      return const AuthResult.failure('Invalid username or password.');
    }
  }

  /// Checks if biometrics is supported on the hardware
  static Future<bool> isBiometricsAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return canCheck && isDeviceSupported;
    } catch (_) {
      return false;
    }
  }

  /// Unlocks with biometrics (fingerprint / Face ID / iris) as the last user
  /// who signed in with a password. Biometrics only prove that the device
  /// owner is present, so they are never accepted without an existing account.
  static Future<AuthResult> authenticateWithBiometrics() async {
    final username = await getBiometricUser();
    if (username == null) {
      return const AuthResult.failure(
        'Sign in with your password once to enable biometric unlock.',
      );
    }
    try {
      final available = await isBiometricsAvailable();
      if (!available) {
        return const AuthResult.failure(
          'Biometric authentication is not supported or not enrolled on this device.',
        );
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Unlock Mol Finder as $username',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );

      if (authenticated) {
        return const AuthResult.success();
      } else {
        return const AuthResult.failure(
          'Authentication failed. Please try again.',
        );
      }
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'NotAvailable':
        case 'NotEnrolled':
          return const AuthResult.failure(
            'Biometrics not enrolled. Please configure in device settings.',
          );
        case 'LockedOut':
        case 'PermanentlyLockedOut':
          return const AuthResult.failure(
            'Too many failed attempts. Biometrics locked out. Please use password.',
          );
        default:
          return AuthResult.failure(
            e.message ?? 'Biometric authentication failed.',
          );
      }
    } catch (e) {
      return AuthResult.failure('Authentication error: ${e.toString()}');
    }
  }

  /// Gets the last authenticated username if any
  static Future<String?> getLastUsername() async {
    return await _storage.read(key: _lastUserKey);
  }

  /// The account biometric unlock signs in to: the last user, if their
  /// account still exists.
  static Future<String?> getBiometricUser() async {
    final username = await getLastUsername();
    if (username == null || username.isEmpty) return null;
    final hash = await _storage.read(key: '$_usersPrefix$username');
    return hash == null ? null : username;
  }

  /// Checks if at least one user account exists
  static Future<bool> hasRegisteredUsers() async {
    final all = await _storage.readAll();
    return all.keys.any((k) => k.startsWith(_usersPrefix));
  }
}
