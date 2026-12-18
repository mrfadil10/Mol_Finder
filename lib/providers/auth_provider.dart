import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/services/auth_service.dart';

class AuthProvider extends ChangeNotifier with WidgetsBindingObserver {
  bool _isAuthenticated = false;
  String? _currentUser;
  String? _biometricUser;
  bool _isBiometricsAvailable = false;
  bool _isCheckingBiometrics = true;
  String? _errorMessage;
  int _autoLockSuspensions = 0;

  bool get isAuthenticated => _isAuthenticated;
  String? get currentUser => _currentUser;
  bool get isBiometricsAvailable => _isBiometricsAvailable;
  bool get isCheckingBiometrics => _isCheckingBiometrics;
  String? get errorMessage => _errorMessage;

  /// Biometric unlock needs both supporting hardware and an account to unlock.
  bool get canUseBiometrics => _isBiometricsAvailable && _biometricUser != null;

  AuthProvider() {
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  Future<void> _init() async {
    _isBiometricsAvailable = await AuthService.isBiometricsAvailable();
    _currentUser = await AuthService.getLastUsername();
    _biometricUser = await AuthService.getBiometricUser();
    _isCheckingBiometrics = false;
    notifyListeners();
  }

  /// The session locks as soon as the app leaves the foreground, so the login
  /// screen is always shown when the user comes back.
  ///
  /// On the web, `inactive` only means the page lost keyboard focus (a click
  /// on the address bar or another window), so the web build locks when the
  /// tab is actually hidden.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_autoLockSuspensions > 0) return;
    final leftForeground = switch (state) {
      AppLifecycleState.inactive => !isWeb,
      AppLifecycleState.hidden || AppLifecycleState.paused => true,
      _ => false,
    };
    if (leftForeground) lockSession();
  }

  /// Whether this is the web build. Tests override it to cover web behavior.
  @visibleForTesting
  static bool isWeb = kIsWeb;

  /// Guest access exists only on the web demo, so visitors can try the
  /// viewer without making an account. Mobile builds always require a login.
  bool get canContinueAsGuest => isWeb;

  bool _isGuest = false;
  bool get isGuest => _isGuest;

  void continueAsGuest() {
    if (!canContinueAsGuest) return;
    _isGuest = true;
    _isAuthenticated = true;
    _errorMessage = null;
    notifyListeners();
  }

  /// Runs [action] without locking when the app loses focus, for system UI
  /// the user opened on purpose, such as the share sheet.
  Future<T> withoutAutoLock<T>(Future<T> Function() action) async {
    _autoLockSuspensions++;
    try {
      return await action();
    } finally {
      _autoLockSuspensions--;
    }
  }

  void lockSession() {
    if (_isAuthenticated) {
      _isAuthenticated = false;
      _isGuest = false;
      notifyListeners();
    }
  }

  Future<AuthResult> loginWithPassword(String username, String password) {
    return _signIn(
      () => AuthService.loginWithPassword(username, password),
      username.trim().toLowerCase(),
    );
  }

  Future<AuthResult> register(String username, String password) {
    return _signIn(
      () => AuthService.register(username, password),
      username.trim().toLowerCase(),
    );
  }

  /// The system biometric prompt takes focus from the app, so auto-lock is
  /// paused while it is up.
  Future<AuthResult> authenticateWithBiometrics() {
    return withoutAutoLock(
      () => _signIn(AuthService.authenticateWithBiometrics, _biometricUser),
    );
  }

  Future<AuthResult> _signIn(
    Future<AuthResult> Function() attempt,
    String? username,
  ) async {
    _errorMessage = null;
    final result = await attempt();
    if (result.success) {
      _isAuthenticated = true;
      _isGuest = false;
      _currentUser = username;
      _biometricUser = username;
    } else {
      _errorMessage = result.errorMessage;
    }
    notifyListeners();
    return result;
  }

  void logout() => lockSession();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
