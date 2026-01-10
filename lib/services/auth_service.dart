// lib/services/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'user_service.dart';
import '../models/app_user.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final UserService _userService = UserService();

  // Auth state stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Current user
  User? get currentUser => _auth.currentUser;

  // Register with email and password (Only accessible via Firebase Console or Admin Panel)
  // This should NOT be called from the app UI
  Future<UserCredential> registerWithEmailAndRole(
    String email,
    String password,
    UserRole role,
  ) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Create user document with role
      await _userService.createUser(
        userCredential.user!.uid,
        email,
        role,
      );

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // Sign in with email and password
  Future<UserCredential> signInWithEmail(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Check if user document exists, if not create as viewer by default
      final userExists =
          await _userService.userExists(userCredential.user!.uid);
      if (!userExists) {
        await _userService.createUser(
          userCredential.user!.uid,
          email,
          UserRole.viewer, // Default role for existing users
        );
      }

      // Check if user is active
      final appUser = await _userService.getUser(userCredential.user!.uid);
      if (appUser != null && !appUser.isActive) {
        await _auth.signOut();
        throw Exception(
            'Your account has been deactivated. Please contact the administrator.');
      }

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Handle auth exceptions
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'user-not-found':
        return 'No user found for that email.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'invalid-credential':
        return 'Invalid credentials. Please check your email and password.';
      default:
        return 'Authentication error: ${e.message}';
    }
  }
}
