import 'package:swifty_protein/core/constants/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/deep_link_provider.dart';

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

  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
    super.dispose();
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
            const SizedBox(width: 8),
            Text(title),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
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
          _showErrorDialog('Registration Error', 'Passwords do not match.');
          return;
        }

        final result = await auth.register(
          _usernameController.text,
          _passwordController.text,
        );

        if (!mounted) return;
        if (!result.success) {
          _showErrorDialog(
            'Registration Failed',
            result.errorMessage ?? 'Could not create account.',
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Account successfully created!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        final result = await auth.loginWithPassword(
          _usernameController.text,
          _passwordController.text,
        );

        if (!mounted) return;
        if (!result.success) {
          _showErrorDialog(
            'Authentication Failed',
            result.errorMessage ?? 'Invalid username or password.',
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleBiometrics() async {
    final auth = context.read<AuthProvider>();
    if (!auth.canUseBiometrics) return;

    final result = await auth.authenticateWithBiometrics();
    if (!mounted) return;

    if (!result.success) {
      _showErrorDialog(
        'Biometric Authentication Failed',
        result.errorMessage ?? 'Authentication failed. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Scientific Logo Badge
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.yellow, AppTheme.green],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.yellow.withValues(alpha: 0.4),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.biotech,
                      size: 46,
                      color: AppTheme.background,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Mol Finder',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Secure Molecular Visualizer',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Mode Switcher (Sign In vs Register). A Wrap, not a
                  // Row: on narrow phones the two chips and the selected
                  // one's check mark do not fit on one line.
                  Wrap(
                    alignment: WrapAlignment.center,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Sign In'),
                        selected: !_isRegisterMode,
                        onSelected: (selected) {
                          if (selected) setState(() => _isRegisterMode = false);
                        },
                      ),
                      const SizedBox(width: 12),
                      ChoiceChip(
                        label: const Text('Create Account'),
                        selected: _isRegisterMode,
                        onSelected: (selected) {
                          if (selected) setState(() => _isRegisterMode = true);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Username Input
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person_outline),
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
                  const SizedBox(height: 16),

                  // Password Input
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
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

                  // Confirm Password for Register Mode
                  if (_isRegisterMode) ...[
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscurePassword,
                      decoration: const InputDecoration(
                        labelText: 'Confirm Password',
                        prefixIcon: Icon(Icons.check_circle_outline),
                      ),
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _handlePasswordAuth(),
                      validator: (val) {
                        if (val != _passwordController.text) {
                          return 'Passwords do not match.';
                        }
                        return null;
                      },
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Submit Button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _handlePasswordAuth,
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppTheme.yellow,
                            ),
                          )
                        : Text(_isRegisterMode ? 'Create Account' : 'Sign In'),
                  ),

                  const SizedBox(height: 20),

                  // Web demo: skip the account step
                  if (auth.canContinueAsGuest) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: const BorderSide(
                          color: AppTheme.yellow,
                          width: 1.5,
                        ),
                      ),
                      icon: const Icon(
                        Icons.visibility_outlined,
                        color: AppTheme.yellow,
                      ),
                      label: Text(
                        switch (context.watch<DeepLinkProvider?>()?.pending) {
                          final link? => 'Open ${link.id} as guest',
                          null => 'Try as guest',
                        },
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.yellow,
                        ),
                      ),
                      onPressed: _isLoading ? null : auth.continueAsGuest,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Web demo: accounts are stored in this browser only.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ]
                  // Biometric Authentication Section
                  else if (!_isRegisterMode) ...[
                    Row(
                      children: [
                        Expanded(child: Divider(color: Colors.grey.shade700)),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR USE BIOMETRICS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: Colors.grey.shade700)),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (auth.canUseBiometrics)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: const BorderSide(
                            color: AppTheme.yellow,
                            width: 1.5,
                          ),
                        ),
                        icon: const Icon(
                          Icons.fingerprint,
                          color: AppTheme.yellow,
                          size: 26,
                        ),
                        label: const Text(
                          'Unlock with Biometrics (Touch / Face ID)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.yellow,
                          ),
                        ),
                        onPressed: _isLoading ? null : _handleBiometrics,
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.fingerprint,
                              color: Colors.grey.shade500,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                auth.isBiometricsAvailable
                                    ? 'Sign in with your password once to enable biometric unlock.'
                                    : 'Biometrics is not available on this device. Sign in with your password above.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
