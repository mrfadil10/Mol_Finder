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
  static const String _biometricsPrefix = 'biometrics_user_';
  static const String _lastUserKey = 'last_authenticated_user';

  /// Hashes a password with salt using 5,000 rounds of HMAC-SHA256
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
      return const AuthResult.failure(
        'Username already exists. Please choose another.',
      );
    }

    final salt = _generateSalt();
    final hash = hashPassword(password, salt);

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

    final inputHash = hashPassword(password, storedSalt);
    if (inputHash == storedHash) {
      await _storage.write(key: _lastUserKey, value: cleanUser);
      return const AuthResult.success();
    } else {
      return const AuthResult.failure('Invalid username or password.');
    }
  }

  /// Checks if biometrics or device authentication is supported on the hardware.
  /// Note: On iOS, `canCheckBiometrics` can be false until the user is prompted
  /// for Face ID permission via `authenticate()`, so we check `isDeviceSupported()`
  /// as well to allow triggering the OS permission prompt.
  static Future<bool> isBiometricsAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return canCheck || isDeviceSupported;
    } catch (_) {
      return true;
    }
  }

  /// Authenticates using biometrics (Face ID / Touch ID / Fingerprint).
  /// Calls `_localAuth.authenticate` directly so the OS always triggers the
  /// native Face ID / Biometric permission dialog when tapped.
  static Future<AuthResult> authenticateWithBiometrics() async {
    try {
      final authenticated = await _localAuth.authenticate(
        localizedReason:
            'Allow Swifty Protein to use Face ID / Touch ID to access your molecular library',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );

      if (authenticated) {
        return const AuthResult.success();
      } else {
        return const AuthResult.failure(
          'Face ID didn’t recognize you. Try again or sign in with your username and password.',
        );
      }
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.noBiometricsEnrolled:
        case LocalAuthExceptionCode.noCredentialsSet:
          // Try falling back to device authentication (prompts OS biometric/passcode sheet)
          try {
            final fallbackAuth = await _localAuth.authenticate(
              localizedReason:
                  'Allow Swifty Protein to authenticate and unlock your molecular library',
              biometricOnly: false,
              persistAcrossBackgrounding: true,
            );
            if (fallbackAuth) {
              return const AuthResult.success();
            }
          } catch (_) {}
          return const AuthResult.failure(
            'Face ID / Touch ID is not enrolled or permission was denied in Settings. Please enable Face ID for Swifty Protein in Settings or use your password.',
          );
        case LocalAuthExceptionCode.noBiometricHardware:
          return const AuthResult.failure(
            'Biometric hardware is not available on this device. Please sign in with your username and password.',
          );
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          return const AuthResult.failure(
            'Too many failed attempts. Biometrics is locked out. Please sign in with your username and password.',
          );
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
          return const AuthResult.failure(
            'Biometric authentication was canceled. Try again or sign in with your username and password.',
          );
        default:
          return AuthResult.failure(
            e.description ??
                'Face ID didn’t recognize you. Try again or sign in with your username and password.',
          );
      }
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'NotAvailable':
        case 'NotEnrolled':
          return const AuthResult.failure(
            'Face ID / Touch ID permission is not enabled or not enrolled. Please allow Face ID in Settings or use your password.',
          );
        case 'LockedOut':
        case 'PermanentlyLockedOut':
          return const AuthResult.failure(
            'Too many failed attempts. Biometrics locked out. Please use password.',
          );
        default:
          return AuthResult.failure(
            e.message ?? 'Biometric authentication failed. Please try again.',
          );
      }
    } catch (e) {
      return const AuthResult.failure(
        'Face ID didn’t recognize you. Try again or sign in with your username and password.',
      );
    }
  }

  /// Gets the last authenticated username if any
  static Future<String?> getLastUsername() async {
    return await _storage.read(key: _lastUserKey);
  }

  /// Updates the last authenticated username
  static Future<void> setLastUsername(String username) async {
    final clean = username.trim().toLowerCase();
    if (clean.isEmpty) return;
    await _storage.write(key: _lastUserKey, value: clean);
  }

  /// Checks if a specific username is registered
  static Future<bool> isUserRegistered(String username) async {
    final clean = username.trim().toLowerCase();
    if (clean.isEmpty) return false;
    final existing = await _storage.read(key: '$_usersPrefix$clean');
    return existing != null;
  }

  /// Checks if biometrics (Face ID / Touch ID) is activated for a specific user in Settings
  static Future<bool> isBiometricsEnabledForUser(String? username) async {
    final clean = username?.trim().toLowerCase();
    if (clean == null || clean.isEmpty) return false;
    final val = await _storage.read(key: '$_biometricsPrefix$clean');
    return val == 'true';
  }

  /// Activates or deactivates biometrics (Face ID / Touch ID) for a specific user
  static Future<void> setBiometricsEnabledForUser(
    String username,
    bool enabled,
  ) async {
    final clean = username.trim().toLowerCase();
    if (clean.isEmpty) return;
    await _storage.write(
      key: '$_biometricsPrefix$clean',
      value: enabled.toString(),
    );
  }

  /// Checks if at least one user account exists
  static Future<bool> hasRegisteredUsers() async {
    final all = await _storage.readAll();
    return all.keys.any((k) => k.startsWith(_usersPrefix));
  }
}
