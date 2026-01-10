// providers/items_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/food_item.dart';
import '../services/firestore_service.dart';
import 'auth_provider.dart';
import 'package:sanmarkkam_foodtrack/app_constants.dart';

final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  return FirestoreService();
});

final itemsProvider = StreamProvider<List<FoodItem>>((ref) {
  // Use shared ID - all users see the same data
  return ref.watch(firestoreServiceProvider).getItems();
});

// Provider to get remaining quantity for each item
final itemRemainingQuantityProvider =
    FutureProvider.family<double, String>((ref, itemId) async {
  return await ref
      .watch(firestoreServiceProvider)
      .getRemainingQuantity(itemId);
});
