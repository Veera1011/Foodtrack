// lib/providers/meal_service_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meal_service.dart';
import 'items_provider.dart';
import '../providers/usage_provider.dart';

final mealServicesProvider = StreamProvider<List<MealService>>((ref) {
  // Use shared data - all users see the same meal services
  return ref.watch(firestoreServiceProvider).getMealServices();
});

final todaysMealServicesProvider = StreamProvider<List<MealService>>((ref) {
  // Use shared data - all users see the same meal services
  return ref.watch(firestoreServiceProvider).getTodaysMealServices();
});

// Provider for date range meal services
final dateRangeMealServicesProvider =
    StreamProvider.family<List<MealService>, DateRange>((ref, dateRange) {
  // Use shared data - all users see the same meal services
  return ref.watch(firestoreServiceProvider).getMealServicesByDateRange(
        dateRange.start,
        dateRange.end,
      );
});

// Provider for today's total people served
final todaysTotalPeopleProvider = Provider<int>((ref) {
  final todaysMeals = ref.watch(todaysMealServicesProvider);

  return todaysMeals.when(
    data: (meals) {
      if (meals.isEmpty) return 0;
      return meals.fold<int>(0, (sum, meal) => sum + meal.numberOfPeople);
    },
    loading: () => 0,
    error: (err, stack) {
      print('Error calculating today\'s people: $err');
      return 0;
    },
  );
});
