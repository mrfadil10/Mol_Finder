import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_theme.dart';
import 'core/navigation/deep_link.dart';
import 'providers/auth_provider.dart';
import 'providers/deep_link_provider.dart';
import 'providers/ligand_list_provider.dart';
import 'views/auth/login_view.dart';
import 'views/deep_link_page.dart';
import 'views/home/home_view.dart';
import 'views/splash/splash_view.dart';

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // On the web this is the URL's fragment: #/structure/1HSG?focus=MK1
  final link = DeepLink.parse(binding.platformDispatcher.defaultRouteName);
  runApp(MolFinderApp(initialLink: link));
}

class MolFinderApp extends StatelessWidget {
  final DeepLink? initialLink;

  const MolFinderApp({super.key, this.initialLink});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LigandListProvider()),
        ChangeNotifierProvider(create: (_) => DeepLinkProvider(initialLink)),
      ],
      // Builder: the routes below read providers from this context.
      child: Builder(
        builder: (context) => MaterialApp(
          title: 'Mol Finder',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          // The navigator is built once the user has signed in (AuthGate
          // shows the login screen until then), so a link the app was opened
          // with is opened here, on top of the home screen, exactly once.
          onGenerateInitialRoutes: (_) {
            final link = context.read<DeepLinkProvider>().take();
            return [
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: '/'),
                builder: (_) => const HomeView(),
              ),
              if (link != null) DeepLinkPage.route(link),
            ];
          },
          // A link typed or pasted while the app is open.
          onGenerateRoute: (settings) {
            final link = DeepLink.parse(settings.name);
            if (link != null) return DeepLinkPage.route(link);
            return MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/'),
              builder: (_) => const HomeView(),
            );
          },
          builder: (context, navigator) => AuthGate(app: navigator!),
        ),
      ),
    );
  }
}

/// Shows the splash screen, then the login screen until the user signs in.
///
/// It wraps the app's whole navigator rather than being its root page: when
/// the session locks, the navigator and every page pushed on it (the 3D view,
/// open dialogs) are removed, so nothing stays visible over the login screen.
class AuthGate extends StatefulWidget {
  final Widget app;

  const AuthGate({super.key, required this.app});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _splashCompleted = false;

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = context.watch<AuthProvider>().isAuthenticated;

    if (_splashCompleted && isAuthenticated) return widget.app;

    // The splash and login screens get their own navigator so they can still
    // show dialogs while the app's navigator is not built.
    final page = _splashCompleted
        ? const MaterialPage<void>(key: ValueKey('login'), child: LoginView())
        : MaterialPage<void>(
            key: const ValueKey('splash'),
            child: SplashView(
              onSplashComplete: () => setState(() => _splashCompleted = true),
            ),
          );
    return Navigator(pages: [page], onDidRemovePage: (_) {});
  }
}
