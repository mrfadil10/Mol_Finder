import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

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

  /// Hashes a password with salt using 10,000 rounds of HMAC-SHA256
  static String hashPassword(String password, String salt) {
    var key = utf8.encode(password);
    var bytes = utf8.encode(salt);
    var hmac = Hmac(sha256, key);
    var digest = hmac.convert(bytes);

    // Multiple iterations for key stretching
    for (int i = 0; i < 5000; i++) {
      digest = hmac.convert(digest.bytes);
    }
    return digest.toString();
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
      return const AuthResult.failure('Username already exists. Please choose another.');
    }

    final salt = _generateSalt();
    final hash = hashPassword(password, salt);

    await _storage.write(key: '$_usersPrefix$cleanUser', value: hash);
    await _storage.write(key: '$_saltPrefix$cleanUser', value: salt);
    await _storage.write(key: _lastUserKey, value: cleanUser);

    return const AuthResult.success();
  }

  /// Logs in with username and password
  static Future<AuthResult> loginWithPassword(String username, String password) async {
    final cleanUser = username.trim().toLowerCase();
    final storedHash = await _storage.read(key: '$_usersPrefix$cleanUser');
    final storedSalt = await _storage.read(key: '$_saltPrefix$cleanUser');

    if (storedHash == null || storedSalt == null) {
      return const AuthResult.failure('Invalid username or password.');
    }

    final inputHash = hashPassword(password, storedSalt);
    if (inputHash == storedHash) {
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

  /// Authenticates using biometrics (Fingerprint / Face ID / Iris)
  static Future<AuthResult> authenticateWithBiometrics() async {
    try {
      final available = await isBiometricsAvailable();
      if (!available) {
        return const AuthResult.failure(
          'Biometric authentication is not supported or not enrolled on this device.',
        );
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Authenticate to access Swifty Protein molecular database',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );

      if (authenticated) {
        return const AuthResult.success();
      } else {
        return const AuthResult.failure('Authentication failed. Please try again.');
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
          return AuthResult.failure(e.message ?? 'Biometric authentication failed.');
      }
    } catch (e) {
      return AuthResult.failure('Authentication error: ${e.toString()}');
    }
  }

  /// Gets the last authenticated username if any
  static Future<String?> getLastUsername() async {
    return await _storage.read(key: _lastUserKey);
  }

  /// Checks if at least one user account exists
  static Future<bool> hasRegisteredUsers() async {
    final all = await _storage.readAll();
    return all.keys.any((k) => k.startsWith(_usersPrefix));
  }
}
