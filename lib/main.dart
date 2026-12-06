import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app_router.dart';
import 'app/routes.dart';
import 'app/session.dart';
import 'data/app_state.dart';
import 'data/auth_service.dart';
import 'data/supabase_config.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.init();

  // Kalau masih ada sesi login dari sebelumnya, langsung muat data user.
  var initialRoute = Routes.welcome;
  if (AuthService.isLoggedIn) {
    try {
      initialRoute = await startSession();
    } catch (e) {
      debugPrint('Could not load user data: $e');
    }
  }
  runApp(WearWhatApp(initialRoute: initialRoute));
}

class WearWhatApp extends StatefulWidget {
  const WearWhatApp({super.key, this.initialRoute = Routes.welcome});

  final String initialRoute;

  @override
  State<WearWhatApp> createState() => _WearWhatAppState();
}

class _WearWhatAppState extends State<WearWhatApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSub;
  bool _hasActiveSession = false;
  bool _startingSession = false;

  @override
  void initState() {
    super.initState();
    _hasActiveSession = AuthService.isLoggedIn;
    _authSub = AuthService.onAuthStateChange.listen(
      _onAuthChange,
      onError: _onAuthError,
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void _onAuthError(Object error) {
    debugPrint('Supabase auth error: $error');
    final message = error is AuthException
        ? error.message
        : 'Google sign-in failed. Please try again.';
    appMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _onAuthChange(AuthState data) async {
    if (data.event == AuthChangeEvent.signedOut) {
      _hasActiveSession = false;
      return;
    }
    if (data.event != AuthChangeEvent.signedIn) return;

    final pendingOAuth = AuthService.consumePendingOAuth();
    // Email/password login & signup menavigasi sendiri dari layarnya.
    if (AuthService.isHandlingEmailAuth) {
      _hasActiveSession = true;
      return;
    }
    // Tangani callback OAuth (mobile deep link atau redirect web).
    final shouldNavigate = pendingOAuth || !_hasActiveSession;
    _hasActiveSession = true;
    if (!shouldNavigate || _startingSession) return;

    _startingSession = true;
    try {
      final route = await startSession();
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(route, (_) => false);
    } catch (e) {
      debugPrint('Could not load user data after OAuth: $e');
      appMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('Could not load your data. Try again.')),
      );
    } finally {
      _startingSession = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WearWhat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: appMessengerKey,
      initialRoute: widget.initialRoute,
      onGenerateRoute: onGenerateRoute,
    );
  }
}
