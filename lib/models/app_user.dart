
// lib/models/app_user.dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole {
  admin,
  viewer,
}

extension UserRoleExtension on UserRole {
  String get label {
    switch (this) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.viewer:
        return 'Viewer';
    }
  }

  bool get canEdit => this == UserRole.admin;
  bool get canDelete => this == UserRole.admin;
  bool get canAdd => this == UserRole.admin;
  bool get canViewOnly => this == UserRole.viewer;
}

class AppUser {
  final String uid;
  final String email;
  final UserRole role;
  final DateTime createdAt;
  final bool isActive;

  AppUser({
    required this.uid,
    required this.email,
    required this.role,
    required this.createdAt,
    this.isActive = true,
  });

  factory AppUser.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AppUser(
      uid: doc.id,
      email: data['email'] ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.toString() == data['role'],
        orElse: () => UserRole.viewer,
      ),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'role': role.toString(),
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
    };
  }

  AppUser copyWith({
    String? uid,
    String? email,
    UserRole? role,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }
}