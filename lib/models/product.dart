// lib/models/product.dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum ProductUnit {
  kg,
  l,
  piece,
  dozen,
  gram,
  ml,
}

extension ProductUnitExtension on ProductUnit {
  String get label {
    switch (this) {
      case ProductUnit.kg:
        return 'Kilogram (kg)';
      case ProductUnit.l:
        return 'Liter (L)';
      case ProductUnit.piece:
        return 'Piece';
      case ProductUnit.dozen:
        return 'Dozen';
      case ProductUnit.gram:
        return 'Gram (g)';
      case ProductUnit.ml:
        return 'Milliliter (ml)';
    }
  }

  String get shortLabel {
    switch (this) {
      case ProductUnit.kg:
        return 'kg';
      case ProductUnit.l:
        return 'L';
      case ProductUnit.piece:
        return 'pc';
      case ProductUnit.dozen:
        return 'dz';
      case ProductUnit.gram:
        return 'g';
      case ProductUnit.ml:
        return 'ml';
    }
  }
}

class Product {
  final String id;
  final String name;
  final ProductUnit unit;
  final DateTime createdAt;
  final bool isActive;

  Product({
    required this.id,
    required this.name,
    required this.unit,
    required this.createdAt,
    this.isActive = true,
  });

  factory Product.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Product(
      id: doc.id,
      name: data['name'] ?? '',
      unit: ProductUnit.values.firstWhere(
        (e) => e.toString() == data['unit'],
        orElse: () => ProductUnit.kg,
      ),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'unit': unit.toString(),
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
    };
  }

  Product copyWith({
    String? id,
    String? name,
    ProductUnit? unit,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  String get displayName => '$name ($unitShortLabel)';
  String get unitShortLabel => unit.shortLabel;
  String get unitFullLabel => unit.label;
}
