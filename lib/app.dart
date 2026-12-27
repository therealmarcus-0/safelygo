import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/new_password_screen.dart';
import 'screens/home_shell.dart';
import 'services/app_services.dart';
import 'services/auth_service.dart';
import 'theme.dart';
import 'widgets/glass/glass.dart';

/// The root of the app.
class SafelyGoApp extends StatelessWidget {
  const SafelyGoApp({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafelyGo',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // AmbientClock: the slow shared clock for background motion.
      // BackdropGroup: lets all the glass panels share one blurred copy of the screen.
      builder: (context, child) => AmbientClock(
        child: BackdropGroup(child: PhoneFrame(child: child!)),
      ),
      home: AuthGate(services: services),
    );
  }
}

/// On a phone this does nothing. In a wide window (desktop or tablet) it keeps
/// the app phone-shaped and centered, instead of stretching it across the screen.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;

  static const maxWidth = 440.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= 640) return child;
    return ColoredBox(
      color: const Color(0xFF060C16),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Container(
            width: maxWidth,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0x33FFFFFF), width: 1.5),
            ),
            // Tell everything inside it is only this big (map, sheets, dialogs).
            child: MediaQuery(
              data: media.copyWith(size: Size(maxWidth, media.size.height - 28)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the app when Supabase is not set up correctly
/// (for example the .env file has the wrong key).
class ConfigProblemApp extends StatelessWidget {
  const ConfigProblemApp({super.key, required this.problem});
  final String problem;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafelyGo',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.settings_suggest_outlined, size: 56),
                  const SizedBox(height: 16),
                  Text('SafelyGo cannot start', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  Text(problem, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Decides what to show based on the login state: the login screens, the
/// "choose a new password" screen, or the app itself.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.services});
  final AppServices services;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late AuthStatus _status = widget.services.auth.currentStatus;
  StreamSubscription<AuthStatus>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = widget.services.auth.statusChanges.listen((newStatus) {
      // While choosing a new password, ignore background "signed in" events
      // (like a token refresh). Saving the password ends recovery instead.
      if (_status == AuthStatus.recovery && newStatus == AuthStatus.signedIn) return;
      if (mounted) setState(() => _status = newStatus);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (_status) {
      case AuthStatus.signedOut:
        return LoginScreen(auth: widget.services.auth);
      case AuthStatus.recovery:
        return NewPasswordScreen(
          auth: widget.services.auth,
          onDone: () => setState(() => _status = AuthStatus.signedIn),
        );
      case AuthStatus.signedIn:
        return HomeShell(services: widget.services);
    }
  }
}
