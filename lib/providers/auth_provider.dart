import 'package:flutter/material.dart';
import '../core/services/auth_service.dart';

class AuthProvider extends ChangeNotifier with WidgetsBindingObserver {
  bool _isAuthenticated = false;
  String? _currentUser;
  bool _isBiometricsAvailable = true;
  bool _isCheckingBiometrics = true;
  bool _isAuthenticatingBiometrics = false;
  String? _errorMessage;

  bool get isAuthenticated => _isAuthenticated;
  String? get currentUser => _currentUser;
  bool get isBiometricsAvailable => _isBiometricsAvailable;
  bool get isCheckingBiometrics => _isCheckingBiometrics;
  String? get errorMessage => _errorMessage;

  AuthProvider() {
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  Future<void> _init() async {
    _isBiometricsAvailable = await AuthService.isBiometricsAvailable();
    _currentUser = await AuthService.getLastUsername();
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
      notifyListeners();
    } else {
      _errorMessage = result.errorMessage;
      notifyListeners();
    }
    return result;
  }

  Future<AuthResult> authenticateWithBiometrics({String? targetUsername}) async {
    _errorMessage = null;
    _isAuthenticatingBiometrics = true;
    try {
      final result = await AuthService.authenticateWithBiometrics(
        targetUsername: targetUsername,
      );
      _isBiometricsAvailable = await AuthService.isBiometricsAvailable();
      if (result.success) {
        _isAuthenticated = true;
        _currentUser = await AuthService.getLastUsername();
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
