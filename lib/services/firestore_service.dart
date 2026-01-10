import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/food_item.dart';
import '../models/usage_entry.dart';
import '../models/meal_service.dart';
import '../models/product.dart';
import '../models/meal_item.dart';
import '../app_constants.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Shared collections - all users access the same data
  CollectionReference get _itemsCollection {
    return _db.collection('users').doc(AppConstants.sharedDataUserId).collection('items');
  }

  CollectionReference get _usageCollection {
    return _db.collection('users').doc(AppConstants.sharedDataUserId).collection('usage');
  }

  // Add new food item (with duplication check)
  Future<void> addItem(FoodItem item) async {
    // Double-check for duplicates before adding
    final existing = await findMatchingItemForPurchase(
      item.name,
      item.datePurchased,
      item.unitPrice,
    );

    if (existing != null) {
      throw Exception(
        'Duplicate item found: ${item.name} already exists for this month with same price. '
        'Please use the update function instead.',
      );
    }

    await _itemsCollection.add(item.toMap());
  }

  // Update existing food item
  Future<void> updateItem(FoodItem item) async {
    await _itemsCollection.doc(item.id).update(item.toMap());
  }

  // Add quantity to existing item (atomic operation)
  Future<void> addQuantityToItem(
    String itemId,
    double quantityToAdd,
  ) async {
    await _db.runTransaction((transaction) async {
      final itemRef = _itemsCollection.doc(itemId);
      final snapshot = await transaction.get(itemRef);

      if (!snapshot.exists) {
        throw Exception('Item not found');
      }

      final item = FoodItem.fromFirestore(snapshot);

      if (item.isMonthClosed) {
        throw Exception('Cannot add quantity to closed month');
      }

      final newQuantity = item.quantityPurchased + quantityToAdd;
      transaction.update(itemRef, {'quantityPurchased': newQuantity});
    });
  }

  // Get all items stream
  Stream<List<FoodItem>> getItems() {
    return _itemsCollection
        .orderBy('datePurchased', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => FoodItem.fromFirestore(doc)).toList());
  }

  // Add usage entry with validation
  Future<void> addUsage(UsageEntry usage) async {
    // Validate that item exists and has sufficient quantity
    final itemDoc = await _itemsCollection.doc(usage.itemId).get();
    if (!itemDoc.exists) {
      throw Exception('Item not found');
    }

    final item = FoodItem.fromFirestore(itemDoc);

    if (item.isMonthClosed) {
      throw Exception('Cannot add usage to a closed month');
    }

    final remaining = await getRemainingQuantity(usage.itemId);
    if (usage.quantityUsed > remaining) {
      throw Exception(
        'Insufficient quantity. Available: ${remaining.toStringAsFixed(2)} kg',
      );
    }

    await _usageCollection.add(usage.toMap());
  }

  // Get all usage entries stream
  Stream<List<UsageEntry>> getUsage() {
    return _usageCollection
        .orderBy('dateUsed', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => UsageEntry.fromFirestore(doc)).toList());
  }

  // Get usage for specific item
  Stream<List<UsageEntry>> getUsageForItem(String itemId) {
    return _usageCollection
        .where('itemId', isEqualTo: itemId)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => UsageEntry.fromFirestore(doc)).toList());
  }

  // Get today's usage
  Stream<List<UsageEntry>> getTodaysUsage() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 0, 0, 0);
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 0, 0, 0);

    return _usageCollection
        .where('dateUsed', isGreaterThanOrEqualTo: Timestamp.fromDate(today))
        .where('dateUsed', isLessThan: Timestamp.fromDate(tomorrow))
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => UsageEntry.fromFirestore(doc)).toList());
  }

  // Get usage for a date range
  Stream<List<UsageEntry>> getUsageByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final normalizedStart =
        DateTime(startDate.year, startDate.month, startDate.day, 0, 0, 0);
    final normalizedEnd =
        DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);

    final startTimestamp = Timestamp.fromDate(normalizedStart);
    final endTimestamp = Timestamp.fromDate(normalizedEnd);

    return _usageCollection
        .where('dateUsed', isGreaterThanOrEqualTo: startTimestamp)
        .where('dateUsed', isLessThanOrEqualTo: endTimestamp)
        .orderBy('dateUsed', descending: true)
        .snapshots()
        .map((snapshot) {
      final entries =
          snapshot.docs.map((doc) => UsageEntry.fromFirestore(doc)).toList();
      entries.sort((a, b) => b.dateUsed.compareTo(a.dateUsed));
      return entries;
    });
  }

  // Calculate remaining quantity for an item
  Future<double> getRemainingQuantity(String itemId) async {
    final itemDoc = await _itemsCollection.doc(itemId).get();
    if (!itemDoc.exists) return 0;

    final item = FoodItem.fromFirestore(itemDoc);

    final usageSnapshot =
        await _usageCollection.where('itemId', isEqualTo: itemId).get();

    final totalUsed = usageSnapshot.docs.fold<double>(
      0,
      (sum, doc) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) return sum;

        final usageTimestamp = data['dateUsed'] as Timestamp;
        final usageDate = usageTimestamp.toDate();

        final isSameMonth = item.datePurchased.year == usageDate.year &&
            item.datePurchased.month == usageDate.month;

        if (isSameMonth) {
          final quantityUsed = (data['quantityUsed'] ?? 0) as num;
          return sum + quantityUsed.toDouble();
        }

        return sum;
      },
    );

    return item.quantityPurchased - totalUsed;
  }

  // Close month for an item and carry forward remaining stock (with transaction)
  // Close month for an item and carry forward remaining stock (with transaction)
  Future<String?> closeMonthForItem(String itemId) async {
    return await _db.runTransaction<String?>((transaction) async {
      final itemRef = _itemsCollection.doc(itemId);
      final itemDoc = await transaction.get(itemRef);

      if (!itemDoc.exists) {
        throw Exception('Item not found');
      }

      final item = FoodItem.fromFirestore(itemDoc);

      // Check if already closed
      if (item.isMonthClosed) {
        throw Exception('This month is already closed for this item');
      }

      // Calculate remaining quantity
      final remaining = await getRemainingQuantity(itemId);

      // Mark original item as closed
      transaction.update(itemRef, {'isMonthClosed': true});

      if (remaining < 0.01) {
        // No stock to carry forward
        return null;
      }

      // Create next month's entry with carryforward
      final currentDate = item.datePurchased;
      final nextMonth = DateTime(
        currentDate.month == 12 ? currentDate.year + 1 : currentDate.year,
        currentDate.month == 12 ? 1 : currentDate.month + 1,
        1, // First day of next month
      );

      final carryForwardItem = FoodItem(
        id: '',
        name: item.name,
        quantityPurchased: remaining,
        unitPrice: item.unitPrice,
        datePurchased: nextMonth,
        isCarriedForward: true,
        previousMonthItemId: itemId,
        isMonthClosed: false,
      );

      // Add carryforward item
      final newDocRef = _itemsCollection.doc();
      transaction.set(newDocRef, carryForwardItem.toMap());

      print('✅ Month closed: ${item.name}');
      print('   Remaining: ${remaining.toStringAsFixed(2)} kg');
      print('   Carried to: ${nextMonth.year}-${nextMonth.month}');

      return newDocRef.id;
    });
  }

  // Check if item can accept more stock (same name, same month, same price)
  Future<FoodItem?> findMatchingItemForPurchase(
    String name,
    DateTime purchaseDate,
    double unitPrice,
  ) async {
    final startOfMonth = DateTime(purchaseDate.year, purchaseDate.month, 1);
    final endOfMonth =
        DateTime(purchaseDate.year, purchaseDate.month + 1, 0, 23, 59, 59);

    final snapshot = await _itemsCollection
        .where('name', isEqualTo: name)
        .where('datePurchased',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
        .where('datePurchased',
            isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
        .get();

    for (var doc in snapshot.docs) {
      final item = FoodItem.fromFirestore(doc);

      // Check if price matches (within 0.01 tolerance)
      final isSamePrice = (item.unitPrice - unitPrice).abs() < 0.01;

      // Check if not closed
      if (isSamePrice && !item.isMonthClosed) {
        return item;
      }
    }

    return null;
  }

  // Get items by month
  Future<List<FoodItem>> getItemsByMonth(DateTime month) async {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 0, 23, 59, 59);

    final snapshot = await _itemsCollection
        .where('datePurchased',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
        .where('datePurchased',
            isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
        .get();

    return snapshot.docs.map((doc) => FoodItem.fromFirestore(doc)).toList();
  }

  // Get unclosed items for a month
  Future<List<FoodItem>> getUnclosedItemsForMonth(DateTime month) async {
    final items = await getItemsByMonth(month);
    return items.where((item) => !item.isMonthClosed).toList();
  }

  // Get previous month item details (for carryforward tracking)
  Future<FoodItem?> getPreviousMonthItem(String previousMonthItemId) async {
    try {
      final doc = await _itemsCollection.doc(previousMonthItemId).get();
      if (doc.exists) {
        return FoodItem.fromFirestore(doc);
      }
    } catch (e) {
      print('Error fetching previous month item: $e');
    }
    return null;
  }

  // Delete item (only if not closed and no usage)
  Future<void> deleteItem(String itemId) async {
    final item = await _itemsCollection.doc(itemId).get();
    if (!item.exists) {
      throw Exception('Item not found');
    }

    final itemData = FoodItem.fromFirestore(item);
    if (itemData.isMonthClosed) {
      throw Exception('Cannot delete closed month items');
    }

    // Check if there's any usage
    final usageSnapshot = await _usageCollection
        .where('itemId', isEqualTo: itemId)
        .limit(1)
        .get();

    if (usageSnapshot.docs.isNotEmpty) {
      throw Exception('Cannot delete item with usage history');
    }

    await _itemsCollection.doc(itemId).delete();
  }
  // Add these methods to lib/services/firestore_service.dart

  // Meal Services Collection
  CollectionReference get _mealServicesCollection {
    return _db.collection('users').doc(AppConstants.sharedDataUserId).collection('meal_services');
  }

  // Add meal service
  Future<void> addMealService(MealService mealService) async {
    await _mealServicesCollection.add(mealService.toMap());
  }

  // Update meal service
  Future<void> updateMealService(MealService mealService) async {
    await _mealServicesCollection
        .doc(mealService.id)
        .update(mealService.toMap());
  }

  // Delete meal service
  Future<void> deleteMealService(String mealServiceId) async {
    await _mealServicesCollection.doc(mealServiceId).delete();
  }

  // Get all meal services stream
  Stream<List<MealService>> getMealServices() {
    return _mealServicesCollection
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MealService.fromFirestore(doc))
            .toList());
  }

  // Get meal services by date range
  Stream<List<MealService>> getMealServicesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final normalizedStart =
        DateTime(startDate.year, startDate.month, startDate.day, 0, 0, 0);
    final normalizedEnd =
        DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);

    return _mealServicesCollection
        .where('date',
            isGreaterThanOrEqualTo: Timestamp.fromDate(normalizedStart))
        .where('date', isLessThanOrEqualTo: Timestamp.fromDate(normalizedEnd))
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MealService.fromFirestore(doc))
            .toList());
  }

  // Get today's meal services
  Stream<List<MealService>> getTodaysMealServices() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 0, 0, 0);
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 0, 0, 0);

    return _mealServicesCollection
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(today))
        .where('date', isLessThan: Timestamp.fromDate(tomorrow))
        .orderBy('date', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MealService.fromFirestore(doc))
            .toList());
  }

  // Check if meal service exists for a specific date and meal type
  Future<MealService?> getMealServiceByDateAndType(
    DateTime date,
    MealType mealType,
  ) async {
    final normalizedDate = DateTime(date.year, date.month, date.day, 0, 0, 0);
    final nextDay = DateTime(date.year, date.month, date.day + 1, 0, 0, 0);

    final snapshot = await _mealServicesCollection
        .where('date',
            isGreaterThanOrEqualTo: Timestamp.fromDate(normalizedDate))
        .where('date', isLessThan: Timestamp.fromDate(nextDay))
        .where('mealType', isEqualTo: mealType.toString())
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;
    return MealService.fromFirestore(snapshot.docs.first);
  }

  // Add these methods to lib/services/firestore_service.dart

  // Products Collection
  CollectionReference get _productsCollection {
    return _db.collection('users').doc(AppConstants.sharedDataUserId).collection('products');
  }

  // Add product
  Future<void> addProduct(Product product) async {
    // Check for duplicate
    final existing = await _productsCollection
        .where('name', isEqualTo: product.name)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      throw Exception('Product with this name already exists');
    }

    await _productsCollection.add(product.toMap());
  }

  // Update product
  Future<void> updateProduct(Product product) async {
    await _productsCollection.doc(product.id).update(product.toMap());
  }

  // Delete product
  Future<void> deleteProduct(String productId) async {
    await _productsCollection.doc(productId).delete();
  }

  // Get all products stream
  Stream<List<Product>> getProducts() {
    return _productsCollection.orderBy('name').snapshots().map(
        (snapshot) =>
            snapshot.docs.map((doc) => Product.fromFirestore(doc)).toList());
  }

  // Get active products only
  Future<List<Product>> getActiveProducts() async {
    final snapshot = await _productsCollection
        .where('isActive', isEqualTo: true)
        .orderBy('name')
        .get();

    return snapshot.docs.map((doc) => Product.fromFirestore(doc)).toList();
  }
  // Add these methods to lib/services/firestore_service.dart

// Import at top:
// import '../models/meal_item.dart';

// Meal Items Master Data Collection
CollectionReference get _mealItemsCollection {
  return _db.collection('users').doc(AppConstants.sharedDataUserId).collection('meal_items');
}

// Add meal item to master data
Future<void> addMealItem(MealItem item) async {
  await _mealItemsCollection.add(item.toMap());
}

// Update meal item
Future<void> updateMealItem(MealItem item) async {
  await _mealItemsCollection.doc(item.id).update(item.toMap());
}

// Delete meal item (soft delete - set isActive to false)
Future<void> deleteMealItem(String itemId) async {
  await _mealItemsCollection.doc(itemId).update({'isActive': false});
}

// Hard delete meal item
Future<void> hardDeleteMealItem(String itemId) async {
  await _mealItemsCollection.doc(itemId).delete();
}

// Get all meal items stream
Stream<List<MealItem>> getMealItems() {
  return _mealItemsCollection
      .orderBy('name')
      .snapshots()
      .map((snapshot) =>
          snapshot.docs.map((doc) => MealItem.fromFirestore(doc)).toList());
}

// Get active meal items
Stream<List<MealItem>> getActiveMealItems() {
  return _mealItemsCollection
      .where('isActive', isEqualTo: true)
      .orderBy('name')
      .snapshots()
      .map((snapshot) =>
          snapshot.docs.map((doc) => MealItem.fromFirestore(doc)).toList());
}

// Get meal items by category
Future<List<MealItem>> getMealItemsByCategory(String category) async {
  final snapshot = await _mealItemsCollection
      .where('category', isEqualTo: category)
      .where('isActive', isEqualTo: true)
      .get();
  
  return snapshot.docs.map((doc) => MealItem.fromFirestore(doc)).toList();
}

// Get meal item by ID
Future<MealItem?> getMealItemById(String itemId) async {
  final doc = await _mealItemsCollection.doc(itemId).get();
  if (!doc.exists) return null;
  return MealItem.fromFirestore(doc);
}

// Get multiple meal items by IDs
Future<List<MealItem>> getMealItemsByIds(List<String> itemIds) async {
  if (itemIds.isEmpty) return [];
  
  final List<MealItem> items = [];
  for (final id in itemIds) {
    final item = await getMealItemById(id);
    if (item != null) items.add(item);
  }
  return items;
}

// Check if meal item exists by name
Future<bool> mealItemExistsByName(String name) async {
  final snapshot = await _mealItemsCollection
      .where('name', isEqualTo: name)
      .limit(1)
      .get();
  
  return snapshot.docs.isNotEmpty;
}

// Get meal service statistics by people split
Future<Map<String, dynamic>> getMealServiceStatsByPeopleSplit(
  DateTime startDate,
  DateTime endDate,
) async {
  final normalizedStart = DateTime(startDate.year, startDate.month, startDate.day, 0, 0, 0);
  final normalizedEnd = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);

  final snapshot = await _mealServicesCollection
      .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(normalizedStart))
      .where('date', isLessThanOrEqualTo: Timestamp.fromDate(normalizedEnd))
      .get();

  int totalOfficeStaff = 0;
  int totalPublicSangha = 0;
  int totalPublicDharmshala = 0;
  int totalPeople = 0;
  int totalMeals = snapshot.docs.length;

  for (final doc in snapshot.docs) {
    final data = doc.data() as Map<String, dynamic>;
    final splitData = data['peopleSplit'] as Map<String, dynamic>?;
    
    if (splitData != null) {
      totalOfficeStaff += (splitData['officeStaff'] ?? 0) as int;
      totalPublicSangha += (splitData['publicSangha'] ?? 0) as int;
      totalPublicDharmshala += (splitData['publicDharmshala'] ?? 0) as int;
    }
    totalPeople += (data['numberOfPeople'] ?? 0) as int;
  }

  return {
    'totalMeals': totalMeals,
    'totalPeople': totalPeople,
    'totalOfficeStaff': totalOfficeStaff,
    'totalPublicSangha': totalPublicSangha,
    'totalPublicDharmshala': totalPublicDharmshala,
  };
}
}
