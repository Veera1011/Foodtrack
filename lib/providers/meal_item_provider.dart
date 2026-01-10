// lib/providers/meal_item_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meal_item.dart';
import 'items_provider.dart';
import '../services/firestore_service.dart';

final mealItemsProvider = StreamProvider<List<MealItem>>((ref) {
  // Use shared data - all users see the same meal items
  return ref.watch(firestoreServiceProvider).getMealItems();
});

final activeMealItemsProvider = Provider<AsyncValue<List<MealItem>>>((ref) {
  final itemsAsync = ref.watch(mealItemsProvider);

  return itemsAsync.when(
    data: (items) =>
        AsyncValue.data(items.where((item) => item.isActive).toList()),
    loading: () => const AsyncValue.loading(),
    error: (e, s) => AsyncValue.error(e, s),
  );
});

final mealItemsByCategoryProvider =
    Provider.family<AsyncValue<List<MealItem>>, String>((ref, category) {
  final itemsAsync = ref.watch(activeMealItemsProvider);

  return itemsAsync.when(
    data: (items) => AsyncValue.data(
      items.where((item) => item.category == category).toList(),
    ),
    loading: () => const AsyncValue.loading(),
    error: (e, s) => AsyncValue.error(e, s),
  );
});
