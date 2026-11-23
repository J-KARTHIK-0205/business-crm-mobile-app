
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // AuthGate watches this while a new account is being created.
  static final ValueNotifier<bool> registrationInProgress =
      ValueNotifier<bool>(false);

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // PHP API base URL. Keep your current local configuration.
  String get _apiBaseUrl {
    if (kIsWeb) {
      return 'http://localhost/business_crm_api';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.31.8/business_crm_api';
    }

    return 'http://localhost/business_crm_api';
  }

  // Get a fresh Firebase ID token.
  Future<String> getFreshIdToken() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    final idToken = await user.getIdToken(true);

    if (idToken == null || idToken.isEmpty) {
      throw Exception('Unable to generate Firebase ID token.');
    }

    return idToken;
  }

  // Synchronize Firebase user with PHP/MySQL backend.
  Future<void> _syncUserWithBackend(
    User user, {
    String? existingToken,
  }) async {
    final idToken = existingToken ?? await user.getIdToken(true);

    if (idToken == null || idToken.isEmpty) {
      throw Exception('Firebase ID token is empty.');
    }

    final uri = Uri.parse(
      '$_apiBaseUrl/api/auth/sync_user.php',
    );

    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode({}),
        )
        .timeout(const Duration(seconds: 20));

    Map<String, dynamic> responseData;

    try {
      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected response format.');
      }

      responseData = decoded;
    } catch (_) {
      throw Exception(
        'Invalid response received from PHP backend. '
        'HTTP Status: ${response.statusCode}',
      );
    }

    if (response.statusCode != 200 ||
        responseData['success'] != true) {
      throw Exception(
        responseData['message']?.toString() ??
            'Failed to synchronize user with backend.',
      );
    }
  }

  // Register a new user without requiring email verification.
  // Firebase signs the user in automatically during account creation.
  // We sign them out after saving and synchronizing their account.
  Future<UserCredential> register({
    required String name,
    required String email,
    required String password,
  }) async {
    User? createdUser;

    registrationInProgress.value = true;

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      createdUser = credential.user;

      if (createdUser == null) {
        throw Exception('User registration failed.');
      }

      await createdUser.updateDisplayName(name.trim());
      await createdUser.reload();

      final updatedUser = _auth.currentUser;

      if (updatedUser == null) {
        throw Exception('Unable to load registered user.');
      }

      // Save user details in Firestore.
      await _firestore.collection('users').doc(updatedUser.uid).set({
        'uid': updatedUser.uid,
        'name': name.trim(),
        'email': email.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Generate a fresh Firebase ID token.
      final idToken = await updatedUser.getIdToken(true);

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Unable to generate Firebase ID token.');
      }

      // Synchronize the account with PHP/MySQL.
      await _syncUserWithBackend(
        updatedUser,
        existingToken: idToken,
      );

      // Registration is complete. Do not keep the user signed in.
      await _auth.signOut();

      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e));
    } finally {
      // If an error occurred after Firebase created the account,
      // make sure the newly created user is also signed out.
      if (createdUser != null && _auth.currentUser != null) {
        try {
          await _auth.signOut();
        } catch (e) {
          debugPrint('Registration sign-out error: $e');
        }
      }

      // AuthGate can now show the Login screen.
      registrationInProgress.value = false;
    }
  }

  // Login an existing user.
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw Exception('Login failed. User not found.');
      }

      final idToken = await user.getIdToken(true);

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Unable to generate Firebase ID token.');
      }

      await _syncUserWithBackend(
        user,
        existingToken: idToken,
      );

      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e));
    }
  }

  // Forgot password.
  Future<void> forgotPassword({
    required String email,
  }) async {
    try {
      await _auth.sendPasswordResetEmail(
        email: email.trim(),
      );
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e));
    }
  }

  // Kept for compatibility with any existing screens that use it.
  // Registration and login do not require email verification.
  Future<void> sendEmailVerification() async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw Exception('Please log in first.');
      }

      if (!user.emailVerified) {
        await user.sendEmailVerification();
      }
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e));
    }
  }

  // Kept for compatibility with any existing screens that use it.
  Future<bool> checkEmailVerification() async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        return false;
      }

      await user.reload();

      final updatedUser = _auth.currentUser;

      return updatedUser?.emailVerified ?? false;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e));
    }
  }

  // Logout.
  Future<void> logout() async {
    await _auth.signOut();
  }

  // Handle Firebase authentication errors.
  String _handleAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'This email address is already registered.';

      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'weak-password':
        return 'Password is too weak. Please use a stronger password.';

      case 'user-not-found':
        return 'No account found with this email address.';

      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';

      case 'user-disabled':
        return 'This account has been disabled.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';

      case 'operation-not-allowed':
        return 'This authentication method is not enabled.';

      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
