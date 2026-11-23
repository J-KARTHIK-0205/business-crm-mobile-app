
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../auth_screens/login_screen.dart';
import 'auth_service.dart';

class AuthGate extends StatelessWidget {
  final Widget authenticatedView;

  const AuthGate({
    super.key,
    required this.authenticatedView,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AuthService.registrationInProgress,
      builder: (context, isRegistering, child) {
        if (isRegistering) {
          return const _AuthLoadingScreen();
        }

        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('AUTH GATE ERROR: ${snapshot.error}');

              return const Scaffold(
                backgroundColor: Color(0xFF080C09),
                body: Center(
                  child: Text(
                    'Authentication error. Please restart the app.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const _AuthLoadingScreen();
            }

            final user = snapshot.data;

            if (user == null) {
              debugPrint('AUTH GATE: No signed-in user.');
              return const LoginScreen();
            }

            debugPrint('AUTH GATE: Signed-in user ${user.uid}');

            // No email verification check is performed.
            return authenticatedView;
          },
        );
      },
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF080C09),
      body: Center(
        child: CircularProgressIndicator(
          color: Color(0xFF00C853),
        ),
      ),
    );
  }
}
