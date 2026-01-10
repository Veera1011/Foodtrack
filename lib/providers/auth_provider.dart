// lib/providers/auth_provider.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../models/app_user.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final userServiceProvider = Provider<UserService>((ref) => UserService());

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authServiceProvider).currentUser;
});

// Get current app user with role information
final currentAppUserProvider = StreamProvider<AppUser?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(null);

  return ref.watch(userServiceProvider).getUserStream(user.uid);
});

// Check if current user is admin
final isAdminProvider = Provider<bool>((ref) {
  final appUserAsync = ref.watch(currentAppUserProvider);
  return appUserAsync.when(
    data: (appUser) => appUser?.role == UserRole.admin,
    loading: () => false,
    error: (_, __) => false,
  );
});

// Check if current user is viewer
final isViewerProvider = Provider<bool>((ref) {
  final appUserAsync = ref.watch(currentAppUserProvider);
  return appUserAsync.when(
    data: (appUser) => appUser?.role == UserRole.viewer,
    loading: () => false,
    error: (_, __) => false,
  );
});

// Get current user role
final currentUserRoleProvider = Provider<UserRole?>((ref) {
  final appUserAsync = ref.watch(currentAppUserProvider);
  return appUserAsync.when(
    data: (appUser) => appUser?.role,
    loading: () => null,
    error: (_, __) => null,
  );
});
