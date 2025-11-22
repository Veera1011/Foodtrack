// lib/models/meal_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import './people_split.dart';

enum MealType { breakfast, lunch, dinner }

class MealService {
  final String id;
  final DateTime date;
  final MealType mealType;
  final int numberOfPeople; // Total (calculated from split)
  final PeopleSplit peopleSplit; // New: Split by category
  final List<String> itemsServed; // New: List of meal item IDs
  final String? notes;
  final DateTime createdAt;

  MealService({
    required this.id,
    required this.date,
    required this.mealType,
    required this.numberOfPeople,
    PeopleSplit? peopleSplit,
    List<String>? itemsServed,
    this.notes,
    required this.createdAt,
  })  : peopleSplit = peopleSplit ?? PeopleSplit(),
        itemsServed = itemsServed ?? [];

  factory MealService.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final split =
        PeopleSplit.fromMap(data['peopleSplit'] as Map<String, dynamic>?);

    return MealService(
      id: doc.id,
      date: (data['date'] as Timestamp).toDate(),
      mealType: MealType.values.firstWhere(
        (e) => e.toString() == data['mealType'],
        orElse: () => MealType.lunch,
      ),
      numberOfPeople: data['numberOfPeople'] ?? split.total,
      peopleSplit: split,
      itemsServed: List<String>.from(data['itemsServed'] ?? []),
      notes: data['notes'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(date),
      'mealType': mealType.toString(),
      'numberOfPeople': numberOfPeople,
      'peopleSplit': peopleSplit.toMap(),
      'itemsServed': itemsServed,
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  String getMealTypeLabel() {
    switch (mealType) {
      case MealType.breakfast:
        return 'Breakfast';
      case MealType.lunch:
        return 'Lunch';
      case MealType.dinner:
        return 'Dinner';
    }
  }

  String getMealTypeEmoji() {
    switch (mealType) {
      case MealType.breakfast:
        return '🌅';
      case MealType.lunch:
        return '☀️';
      case MealType.dinner:
        return '🌙';
    }
  }

  MealService copyWith({
    String? id,
    DateTime? date,
    MealType? mealType,
    int? numberOfPeople,
    PeopleSplit? peopleSplit,
    List<String>? itemsServed,
    String? notes,
    DateTime? createdAt,
  }) {
    return MealService(
      id: id ?? this.id,
      date: date ?? this.date,
      mealType: mealType ?? this.mealType,
      numberOfPeople: numberOfPeople ?? this.numberOfPeople,
      peopleSplit: peopleSplit ?? this.peopleSplit,
      itemsServed: itemsServed ?? this.itemsServed,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
