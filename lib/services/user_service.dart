// lib/services/user_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';

class UserService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference get _usersCollection => _db.collection('app_users');

  // Get user stream
  Stream<AppUser?> getUserStream(String uid) {
    return _usersCollection.doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return AppUser.fromFirestore(doc);
    });
  }

  // Get user once
  Future<AppUser?> getUser(String uid) async {
    final doc = await _usersCollection.doc(uid).get();
    if (!doc.exists) return null;
    return AppUser.fromFirestore(doc);
  }

  // Create user with role (should be called after Firebase Auth registration)
  Future<void> createUser(String uid, String email, UserRole role) async {
    final user = AppUser(
      uid: uid,
      email: email,
      role: role,
      createdAt: DateTime.now(),
      isActive: true,
    );

    await _usersCollection.doc(uid).set(user.toMap());
  }

  // Update user role (admin only)
  Future<void> updateUserRole(String uid, UserRole role) async {
    await _usersCollection.doc(uid).update({
      'role': role.toString(),
    });
  }

  // Update user active status (admin only)
  Future<void> updateUserActiveStatus(String uid, bool isActive) async {
    await _usersCollection.doc(uid).update({
      'isActive': isActive,
    });
  }

  // Get all users (admin only)
  Stream<List<AppUser>> getAllUsers() {
    return _usersCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => AppUser.fromFirestore(doc)).toList();
    });
  }

  // Check if user exists
  Future<bool> userExists(String uid) async {
    final doc = await _usersCollection.doc(uid).get();
    return doc.exists;
  }
}
