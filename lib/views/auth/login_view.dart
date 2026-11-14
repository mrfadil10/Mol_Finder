import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_theme.dart';
import '../../providers/auth_provider.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocusNode = FocusNode();

  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      if (auth.currentUser != null && auth.currentUser!.isNotEmpty) {
        _usernameController.text = auth.currentUser!;
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  void _showAuthErrorModal({
    required String title,
    required String message,
    bool isBiometricError = false,
    String? primaryLabel,
    VoidCallback? onPrimaryTap,
  }) {
    showDialog(
      context: context,
      barrierColor: const Color(0xFF070911).withValues(alpha: 0.78),
      builder: (ctx) => SwiftyErrorDialog(
        eyebrow: 'AUTHENTICATION',
        title: title,
        message: message,
        primaryButtonLabel:
            primaryLabel ?? (isBiometricError ? 'Try Face ID again' : 'Try again'),
        onPrimaryPressed: () {
          Navigator.pop(ctx);
          if (onPrimaryTap != null) {
            onPrimaryTap();
          } else if (isBiometricError) {
            _handleBiometrics();
          }
        },
        secondaryButtonLabel: isBiometricError ? 'Use password' : null,
        onSecondaryPressed: isBiometricError
            ? () {
                Navigator.pop(ctx);
                _passwordFocusNode.requestFocus();
              }
            : null,
      ),
    );
  }

  Future<void> _handlePasswordAuth() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();

    try {
      if (_isRegisterMode) {
        if (_passwordController.text != _confirmPasswordController.text) {
          _showAuthErrorModal(
            title: 'Passwords do not match',
            message: 'Please make sure both password fields match and try again.',
          );
          return;
        }

        final result = await auth.register(
          _usernameController.text,
          _passwordController.text,
        );

        if (!mounted) return;
        if (!result.success) {
          _showAuthErrorModal(
            title: 'Could not create account',
            message: result.errorMessage ?? 'Registration failed. Please try again.',
          );
        }
      } else {
        final result = await auth.loginWithPassword(
          _usernameController.text,
          _passwordController.text,
        );

        if (!mounted) return;
        if (!result.success) {
          _showAuthErrorModal(
            title: "Couldn't sign you in",
            message:
                result.errorMessage ?? 'Invalid username or password. Please try again.',
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleBiometrics() async {
    setState(() => _isLoading = true);
    try {
      final auth = context.read<AuthProvider>();
      final enteredUsername = _usernameController.text.trim().toLowerCase();
      final targetUsername = enteredUsername.isNotEmpty
          ? enteredUsername
          : (auth.currentUser?.trim().toLowerCase() ?? '');

      final isEnabledForUser =
          await auth.isBiometricsEnabledForUser(targetUsername);
      if (!mounted) return;

      if (targetUsername.isEmpty || !isEnabledForUser) {
        _showAuthErrorModal(
          title: 'Activate Face ID in Settings',
          message: targetUsername.isEmpty
              ? 'Please sign in with your username and password first, then activate Face ID / Touch ID in Settings.'
              : 'Face ID / Touch ID is not activated for "$targetUsername". Please sign in with your password and activate it in Settings.',
          primaryLabel: 'Use password',
          onPrimaryTap: () => _passwordFocusNode.requestFocus(),
        );
        return;
      }

      final result = await auth.authenticateWithBiometrics(
        username: targetUsername,
      );
      if (!mounted) return;

      if (!result.success) {
        _showAuthErrorModal(
          title: "Couldn't verify you",
          message: result.errorMessage ??
              'Face ID didn’t recognize you. Try again or sign in with your username and password.',
          isBiometricError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleMode() {
    setState(() {
      _isRegisterMode = !_isRegisterMode;
      _formKey.currentState?.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final mediaQuery = MediaQuery.of(context);
    final screenHeight = mediaQuery.size.height;

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Stack(
        children: [
          // Top Pastel Science Artwork (Figma node 2:41 / 2:43)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: (screenHeight * 0.34).clamp(210.0, 320.0),
            child: Image.asset(
              'assets/pastel_science_artwork.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, _, _) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF2D2654), AppTheme.bgDark],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),

          // Scrollable Bottom Sheet Container (Figma node 2:39 / 2:44)
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: screenHeight - mediaQuery.padding.top,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: (screenHeight * 0.21).clamp(110.0, 195.0),
                    ),
                    Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: AppTheme.bgDark,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(35),
                        ),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        24,
                        28,
                        24,
                        mediaQuery.padding.bottom + 24,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Brand Row (Figma node 2:38 / 2:45)
                                const Row(
                                  children: [
                                    SwiftyProteinLogoMark(size: 32),
                                    SizedBox(width: 11),
                                    Text(
                                      'Swifty Protein',
                                      style: TextStyle(
                                        color: AppTheme.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),

                                // Eyebrow (Figma node 5:246 / 2:59)
                                Text(
                                  _isRegisterMode
                                      ? 'START EXPLORING'
                                      : 'YOUR PRIVATE LAB',
                                  style: const TextStyle(
                                    color: AppTheme.primaryLavender,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.6,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 8),

                                // Heading (Figma node 5:247 / 2:60)
                                Text(
                                  _isRegisterMode
                                      ? 'Create your account'
                                      : 'Welcome back.',
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 4),

                                // Description (Figma node 5:248 / 2:61)
                                Text(
                                  _isRegisterMode
                                      ? 'A new perspective on every molecule.'
                                      : 'Sign in to explore molecular structures.',
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // Username Field (Figma node 5:249 / 2:62)
                                const Text(
                                  'Username',
                                  style: TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                TextFormField(
                                  key: const Key('username_field'),
                                  controller: _usernameController,
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 14,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: _isRegisterMode
                                        ? 'Choose a username'
                                        : 'Enter your username',
                                  ),
                                  autocorrect: false,
                                  textInputAction: TextInputAction.next,
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) {
                                      return 'Please enter a username.';
                                    }
                                    if (val.trim().length < 3) {
                                      return 'Username must be at least 3 characters.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 15),

                                // Password Field (Figma node 5:253 / 2:66)
                                const Text(
                                  'Password',
                                  style: TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                TextFormField(
                                  key: const Key('password_field'),
                                  controller: _passwordController,
                                  focusNode: _passwordFocusNode,
                                  obscureText: _obscurePassword,
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 14,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: _isRegisterMode
                                        ? 'Create a strong password'
                                        : 'Enter your password',
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: AppTheme.textSecondary,
                                        size: 19,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                    ),
                                  ),
                                  textInputAction: _isRegisterMode
                                      ? TextInputAction.next
                                      : TextInputAction.done,
                                  onFieldSubmitted: (_) {
                                    if (!_isRegisterMode) _handlePasswordAuth();
                                  },
                                  validator: (val) {
                                    if (val == null || val.isEmpty) {
                                      return 'Please enter a password.';
                                    }
                                    if (_isRegisterMode) {
                                      if (val.length < 6) {
                                        return 'Password must be at least 6 characters.';
                                      }
                                      if (!RegExp(r'[A-Za-z]').hasMatch(val) ||
                                          !RegExp(r'[0-9]').hasMatch(val)) {
                                        return 'Password must contain letters and numbers.';
                                      }
                                    }
                                    return null;
                                  },
                                ),

                                // Confirm Password Field in Create Account mode (Figma node 2:94)
                                if (_isRegisterMode) ...[
                                  const SizedBox(height: 15),
                                  const Text(
                                    'Confirm password',
                                    style: TextStyle(
                                      color: AppTheme.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  TextFormField(
                                    key: const Key('confirm_password_field'),
                                    controller: _confirmPasswordController,
                                    obscureText: _obscureConfirmPassword,
                                    style: const TextStyle(
                                      color: AppTheme.textPrimary,
                                      fontSize: 14,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Re-enter your password',
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscureConfirmPassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          color: AppTheme.textSecondary,
                                          size: 19,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _obscureConfirmPassword =
                                                !_obscureConfirmPassword;
                                          });
                                        },
                                      ),
                                    ),
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) =>
                                        _handlePasswordAuth(),
                                    validator: (val) {
                                      if (val != _passwordController.text) {
                                        return 'Passwords do not match.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 11),
                                  // Password guidance (Figma node 2:91)
                                  const Text(
                                    'At least 8 characters, including a number.',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w400,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                ] else ...[
                                  const SizedBox(height: 12),
                                  // Forgot password (Figma node 5:260)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: GestureDetector(
                                      onTap: () {
                                        _showAuthErrorModal(
                                          title: 'Local Secure Account',
                                          message:
                                              'Accounts are encrypted locally in your device Keychain/Keystore. You can create a new account below if needed.',
                                        );
                                      },
                                      child: const Text(
                                        'Forgot password?',
                                        style: TextStyle(
                                          color: AppTheme.primaryLavender,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],

                                // Primary Submit Button (Figma node 5:261 / 2:72)
                                SizedBox(
                                  width: double.infinity,
                                  height: 48,
                                  child: ElevatedButton(
                                    key: const Key('auth_submit_button'),
                                    onPressed:
                                        _isLoading ? null : _handlePasswordAuth,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryLavender,
                                      foregroundColor: AppTheme.bgDark,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: _isLoading
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: AppTheme.bgDark,
                                            ),
                                          )
                                        : Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              const SizedBox(width: 18),
                                              Text(
                                                _isRegisterMode
                                                    ? 'Create account'
                                                    : 'Log in',
                                                style: const TextStyle(
                                                  color: AppTheme.bgDark,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const Icon(
                                                Icons.arrow_forward,
                                                size: 18,
                                                color: AppTheme.bgDark,
                                              ),
                                            ],
                                          ),
                                  ),
                                ),

                                // Biometric Unlock Section in Login Mode (Figma node 2:31 & 5:268)
                                if (!_isRegisterMode) ...[
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Container(
                                          height: 1,
                                          color: AppTheme.borderDark,
                                        ),
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 20,
                                        ),
                                        child: Text(
                                          'or unlock with',
                                          style: TextStyle(
                                            color: AppTheme.textSecondary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w400,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          height: 1,
                                          color: AppTheme.borderDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 15),

                                  // Always allow tapping so the phone OS triggers the native Face ID / Biometric permission prompt
                                  SizedBox(
                                    width: double.infinity,
                                    height: 47,
                                    child: OutlinedButton(
                                      key: const Key('biometric_button'),
                                      // If the device does not support biometrics, option is disabled (Subject VI.2)
                                      onPressed: (_isLoading || !auth.isBiometricsAvailable)
                                          ? null
                                          : _handleBiometrics,
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: AppTheme.surfaceDark,
                                        side: const BorderSide(
                                          color: AppTheme.borderDark,
                                          width: 1,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.face_unlock_outlined,
                                            size: 17,
                                            color: AppTheme.primaryLavender,
                                          ),
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 5,
                                            ),
                                            child: Text(
                                              '/',
                                              style: TextStyle(
                                                color: AppTheme.primaryLavender,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            Icons.fingerprint,
                                            size: 17,
                                            color: AppTheme.primaryLavender,
                                          ),
                                          SizedBox(width: 12),
                                          Flexible(
                                            child: Text(
                                              'Face ID / Touch ID',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: AppTheme.textPrimary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 20),

                                // Switcher link (Figma node 5:276 / 2:89)
                                Center(
                                  child: GestureDetector(
                                    key: const Key('toggle_auth_mode_button'),
                                    onTap: _toggleMode,
                                    behavior: HitTestBehavior.opaque,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        _isRegisterMode
                                            ? 'Already have an account?  Log in'
                                            : 'New to Swifty Protein?  Create account',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: AppTheme.primaryLavender,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                if (!_isRegisterMode) ...[
                                  const SizedBox(height: 14),
                                  // Session privacy note (Figma node 5:767)
                                  const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.verified_user_outlined,
                                        size: 14,
                                        color: AppTheme.textSecondary,
                                      ),
                                      SizedBox(width: 7),
                                      Flexible(
                                        child: Text(
                                          'Sign in each time you return to the app.',
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: AppTheme.textSecondary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
