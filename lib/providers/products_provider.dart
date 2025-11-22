
// lib/providers/products_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../services/firestore_service.dart';
import 'auth_provider.dart';
import 'items_provider.dart';

final productsProvider = StreamProvider<List<Product>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value([]);

  return ref.watch(firestoreServiceProvider).getProducts(user.uid);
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