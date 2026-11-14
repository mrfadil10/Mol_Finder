import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/protein_list_provider.dart';
import 'views/auth/login_view.dart';
import 'views/protein_list/protein_list_view.dart';
import 'views/splash/splash_view.dart';

Future<void> _clearKeychainOnFreshInstall() async {
  try {
    final docsDir = await getApplicationDocumentsDirectory();
    final markerFile = File('${docsDir.path}/.install_marker');

    // On iOS, deleting the app removes the sandbox documents directory,
    // but the Keychain persists. If markerFile does not exist, this is a fresh install.
    if (!await markerFile.exists()) {
      const storage = FlutterSecureStorage();
      await storage.deleteAll();
      await markerFile.writeAsString('installed');
    }
  } catch (e) {
    debugPrint('Fresh install check error: $e');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _clearKeychainOnFreshInstall();
  runApp(const SwiftyProteinApp());
}

class SwiftyProteinApp extends StatelessWidget {
  const SwiftyProteinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProteinListProvider()),
      ],
      child: MaterialApp(
        title: 'Swifty Protein',
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: const AppRootNavigator(),
      ),
    );
  }
}

class AppRootNavigator extends StatefulWidget {
  const AppRootNavigator({super.key});

  @override
  State<AppRootNavigator> createState() => _AppRootNavigatorState();
}

class _AppRootNavigatorState extends State<AppRootNavigator> {
  bool _splashCompleted = false;

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    final Widget currentScreen;
    if (!_splashCompleted) {
      currentScreen = SplashView(
        key: const ValueKey('splash_view'),
        onSplashComplete: () {
          setState(() {
            _splashCompleted = true;
          });
        },
      );
    } else if (!authProvider.isAuthenticated) {
      // Mandatory Security Requirement:
      // Login View must ALWAYS be displayed when app is launched or resumed from background.
      currentScreen = const LoginView(key: ValueKey('login_view'));
    } else {
      currentScreen = ProteinListView(
        key: ValueKey('protein_list_view_${authProvider.currentUser ?? "unknown"}'),
        username: authProvider.currentUser,
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 550),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final slide = Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: currentScreen,
    );
  }
}
