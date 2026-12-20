import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/edit_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/my_indizios_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/view_screen.dart';

/// Benachrichtigt den Router bei An-/Abmeldung.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable() {
    _sub = Supabase.instance.client.auth.onAuthStateChange
        .listen((_) => notifyListeners());
  }
  late final StreamSubscription<AuthState> _sub;
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

GoRouter buildRouter() {
  const protectedPrefixes = ['/my', '/new', '/edit'];
  return GoRouter(
    refreshListenable: _AuthListenable(),
    redirect: (context, state) {
      final loggedIn = Supabase.instance.client.auth.currentUser != null;
      final path = state.uri.path;
      if (!loggedIn && protectedPrefixes.any(path.startsWith)) {
        return '/login?next=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (loggedIn && path == '/login') {
        return state.uri.queryParameters['next'] ?? '/my';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/scan', builder: (_, _) => const ScannerScreen()),
      GoRoute(
        path: '/i/:code',
        builder: (_, s) => ViewScreen(code: s.pathParameters['code']!),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/my', builder: (_, _) => const MyIndiziosScreen()),
      GoRoute(path: '/new', builder: (_, _) => const EditScreen()),
      GoRoute(
        path: '/edit/:id',
        builder: (_, s) => EditScreen(indizioId: s.pathParameters['id']),
      ),
    ],
  );
}

class IndizioApp extends StatefulWidget {
  const IndizioApp({super.key});

  @override
  State<IndizioApp> createState() => _IndizioAppState();
}

class _IndizioAppState extends State<IndizioApp> {
  late final GoRouter _router = buildRouter();

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'INDIZIO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F5E8C)),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      routerConfig: _router,
    );
  }
}
