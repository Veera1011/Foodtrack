
// lib/providers/products_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../services/firestore_service.dart';
import 'items_provider.dart';

final productsProvider = StreamProvider<List<Product>>((ref) {
  // Use shared data - all users see the same products
  return ref.watch(firestoreServiceProvider).getProducts();
});

// Provider for active products only
final activeProductsProvider = Provider<List<Product>>((ref) {
  final productsAsync = ref.watch(productsProvider);
  
  return productsAsync.when(
    data: (products) => products.where((p) => p.isActive).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
    loading: () => [],
    error: (_, __) => [],
  );
});