import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/protein_list_provider.dart';
import 'views/auth/login_view.dart';
import 'views/protein_list/protein_list_view.dart';
import 'views/splash/splash_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark, // Default to scientific dark mode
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
    if (!_splashCompleted) {
      return SplashView(
        onSplashComplete: () {
          setState(() {
            _splashCompleted = true;
          });
        },
      );
    }

    final authProvider = context.watch<AuthProvider>();

    // Mandatory Security Requirement:
    // Login View must ALWAYS be displayed when app is launched or resumed from background.
    if (!authProvider.isAuthenticated) {
      return const LoginView();
    }

    return const ProteinListView();
  }
}
