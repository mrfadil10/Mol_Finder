import 'package:flutter/material.dart';
import '../core/services/auth_service.dart';

class AuthProvider extends ChangeNotifier with WidgetsBindingObserver {
  bool _isAuthenticated = false;
  String? _currentUser;
  bool _isBiometricsAvailable = true;
  bool _isUserBiometricsEnabled = false;
  bool _isCheckingBiometrics = true;
  bool _isAuthenticatingBiometrics = false;
  String? _errorMessage;

  bool get isAuthenticated => _isAuthenticated;
  String? get currentUser => _currentUser;
  bool get isBiometricsAvailable => _isBiometricsAvailable;
  bool get isUserBiometricsEnabled => _isUserBiometricsEnabled;
  bool get isCheckingBiometrics => _isCheckingBiometrics;
  String? get errorMessage => _errorMessage;

  AuthProvider() {
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  Future<void> _init() async {
    _isBiometricsAvailable = await AuthService.isBiometricsAvailable();
    _currentUser = await AuthService.getLastUsername();
    _isUserBiometricsEnabled =
        await AuthService.isBiometricsEnabledForUser(_currentUser);
    _isCheckingBiometrics = false;
    notifyListeners();
  }

  /// App lifecycle handling for Mandatory Security Requirement:
  /// "The Login View must ALWAYS be displayed when launching the app.
  /// This means:
  /// - When the app is first launched
  /// - When the app is brought back from the background
  /// - When the app is reopened after pressing the Home button
  /// - Even if the user was previously authenticated"
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Do not lock while the native OS Face ID / Biometric permission sheet is active
    if (_isAuthenticatingBiometrics) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      // App went to background - lock immediately!
      lockSession();
    }
  }

  void lockSession() {
    if (_isAuthenticated) {
      _isAuthenticated = false;
      notifyListeners();
    }
  }

  Future<AuthResult> loginWithPassword(String username, String password) async {
    _errorMessage = null;
    final result = await AuthService.loginWithPassword(username, password);
    if (result.success) {
      _isAuthenticated = true;
      _currentUser = username.trim().toLowerCase();
      _isUserBiometricsEnabled =
          await AuthService.isBiometricsEnabledForUser(_currentUser);
      notifyListeners();
    } else {
      _errorMessage = result.errorMessage;
      notifyListeners();
    }
    return result;
  }

  Future<AuthResult> register(String username, String password) async {
    _errorMessage = null;
    final result = await AuthService.register(username, password);
    if (result.success) {
      _isAuthenticated = true;
      _currentUser = username.trim().toLowerCase();
      _isUserBiometricsEnabled = false;
      notifyListeners();
    } else {
      _errorMessage = result.errorMessage;
      notifyListeners();
    }
    return result;
  }

  Future<bool> isBiometricsEnabledForUser(String? username) async {
    return await AuthService.isBiometricsEnabledForUser(username);
  }

  Future<void> setBiometricsEnabledForCurrentUser(bool enabled) async {
    final user = _currentUser ?? await AuthService.getLastUsername();
    if (user == null || user.isEmpty) return;
    await AuthService.setBiometricsEnabledForUser(user, enabled);
    _isUserBiometricsEnabled = enabled;
    notifyListeners();
  }

  Future<AuthResult> authenticateWithBiometrics({String? username}) async {
    _errorMessage = null;
    final targetUser = (username != null && username.trim().isNotEmpty)
        ? username.trim().toLowerCase()
        : (_currentUser ?? await AuthService.getLastUsername())
            ?.trim()
            .toLowerCase();

    if (targetUser == null || targetUser.isEmpty) {
      const msg =
          'Please sign in with your username and password first, then activate Face ID / Touch ID in Settings.';
      _errorMessage = msg;
      notifyListeners();
      return const AuthResult.failure(msg);
    }

    final registered = await AuthService.isUserRegistered(targetUser);
    if (!registered) {
      final msg =
          'Account "$targetUser" was not found. Please sign in with your password and activate Face ID / Touch ID in Settings.';
      _errorMessage = msg;
      notifyListeners();
      return AuthResult.failure(msg);
    }

    final enabledForUser =
        await AuthService.isBiometricsEnabledForUser(targetUser);
    if (!enabledForUser) {
      final msg =
          'Face ID / Touch ID is not activated for "$targetUser". Please sign in with your password and activate it in Settings.';
      _errorMessage = msg;
      notifyListeners();
      return AuthResult.failure(msg);
    }

    _isAuthenticatingBiometrics = true;
    try {
      final result = await AuthService.authenticateWithBiometrics();
      _isBiometricsAvailable = await AuthService.isBiometricsAvailable();
      if (result.success) {
        _isAuthenticated = true;
        _currentUser = targetUser;
        _isUserBiometricsEnabled = true;
        await AuthService.setLastUsername(targetUser);
        notifyListeners();
      } else {
        _errorMessage = result.errorMessage;
        notifyListeners();
      }
      return result;
    } finally {
      _isAuthenticatingBiometrics = false;
    }
  }

  void logout() {
    _isAuthenticated = false;
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
