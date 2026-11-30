
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static final ValueNotifier<bool> registrationInProgress =
      ValueNotifier<bool>(false);

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  String get _apiBaseUrl {
    if (kIsWeb) {
      return 'http://localhost/business_crm_api';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.31.8/business_crm_api';
    }

    return 'http://localhost/business_crm_api';
  }

  // Generate a fresh Firebase ID token.
  Future<String> getFreshIdToken() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    final idToken = await user.getIdToken(true);

    if (idToken == null || idToken.isEmpty) {
      throw Exception('Unable to generate Firebase ID token.');
    }

    debugPrint('FIREBASE TOKEN STATUS: Generated successfully.');
    debugPrint('FIREBASE TOKEN LENGTH: ${idToken.length}');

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

  // TEMPORARY: Test authenticated Customers API access.
  // Only status and customer count are printed.
  Future<void> testCustomersApi({
    String? existingToken,
  }) async {
    try {
      final idToken = existingToken ?? await getFreshIdToken();

      final uri = Uri.parse(
        '$_apiBaseUrl/api/customers/',
      );

      final response = await http
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $idToken',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));

      debugPrint('CUSTOMERS API HTTP STATUS: ${response.statusCode}');

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        debugPrint('CUSTOMERS API RESULT: Unexpected response format.');
        return;
      }

      final success = decoded['success'] == true;
      debugPrint('CUSTOMERS API SUCCESS: $success');

      if (success && decoded['data'] is List) {
        final customers = decoded['data'] as List;

        debugPrint(
          'CUSTOMERS API RECORD COUNT: ${customers.length}',
        );
      } else {
        debugPrint(
          'CUSTOMERS API MESSAGE: '
          '${decoded['message'] ?? 'Unknown API error'}',
        );
      }
    } catch (e) {
      debugPrint('CUSTOMERS API TEST ERROR: $e');
    }
  }

  // Register a new user without requiring email verification.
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

      await _firestore.collection('users').doc(updatedUser.uid).set({
        'uid': updatedUser.uid,
        'name': name.trim(),
        'email': email.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final idToken = await updatedUser.getIdToken(true);

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Unable to generate Firebase ID token.');
      }

      await _syncUserWithBackend(
        updatedUser,
        existingToken: idToken,
      );

      await _auth.signOut();

      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthError(e));
    } finally {
      if (createdUser != null && _auth.currentUser != null) {
        try {
          await _auth.signOut();
        } catch (e) {
          debugPrint('Registration sign-out error: $e');
        }
      }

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

      final idToken = await getFreshIdToken();

      debugPrint('LOGIN SUCCESS: Firebase ID token generated.');

      await _syncUserWithBackend(
        user,
        existingToken: idToken,
      );

      debugPrint('PHP USER SYNC: Successful.');

      // Run temporary authenticated Customers API test.
      await testCustomersApi(existingToken: idToken);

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

  // Kept for compatibility with existing screens.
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

  // Kept for compatibility with existing screens.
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
