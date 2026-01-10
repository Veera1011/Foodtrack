// lib/widgets/role_based_button.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../models/app_user.dart';

class RoleBasedButton extends ConsumerWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final UserRole requiredRole;
  final String? disabledMessage;

  const RoleBasedButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.requiredRole = UserRole.admin,
    this.disabledMessage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appUserAsync = ref.watch(currentAppUserProvider);

    return appUserAsync.when(
      data: (appUser) {
        final hasPermission = appUser?.role == requiredRole ||
            (requiredRole == UserRole.viewer &&
                appUser?.role == UserRole.admin);

        if (child is ElevatedButton ||
            child is FilledButton ||
            child is OutlinedButton) {
          // For button widgets, just disable them
          if (!hasPermission) {
            return Tooltip(
              message: disabledMessage ??
                  'You don\'t have permission to perform this action',
              child: AbsorbPointer(
                child: Opacity(
                  opacity: 0.5,
                  child: child,
                ),
              ),
            );
          }
          return child;
        }

        // For other widgets like IconButton
        return IconButton(
          onPressed: hasPermission
              ? onPressed
              : () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(disabledMessage ??
                          'You don\'t have permission to perform this action'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                },
          icon: child,
          tooltip: hasPermission ? null : 'Admin access required',
        );
      },
      loading: () => const CircularProgressIndicator(),
      error: (e, s) => const SizedBox.shrink(),
    );
  }
}

// Helper widget to hide content for viewers
class AdminOnly extends ConsumerWidget {
  final Widget child;
  final Widget? replacement;

  const AdminOnly({
    super.key,
    required this.child,
    this.replacement,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);

    if (isAdmin) {
      return child;
    }

    return replacement ?? const SizedBox.shrink();
  }
}

// Helper widget to show different content based on role
class RoleBasedWidget extends ConsumerWidget {
  final Widget adminWidget;
  final Widget viewerWidget;

  const RoleBasedWidget({
    super.key,
    required this.adminWidget,
    required this.viewerWidget,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);

    return isAdmin ? adminWidget : viewerWidget;
  }
}
