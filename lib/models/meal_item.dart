// lib/models/meal_item.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class MealItem {
  final String id;
  final String name;
  final String? description;
  final String category; // breakfast, lunch, dinner, snack, beverage
  final bool isActive;
  final DateTime createdAt;

  MealItem({
    required this.id,
    required this.name,
    this.description,
    required this.category,
    this.isActive = true,
    required this.createdAt,
  });

  factory MealItem.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MealItem(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'],
      category: data['category'] ?? 'lunch',
      isActive: data['isActive'] ?? true,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'category': category,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  MealItem copyWith({
    String? id,
    String? name,
    String? description,
    String? category,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return MealItem(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
