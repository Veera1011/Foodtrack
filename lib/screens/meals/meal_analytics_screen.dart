// lib/screens/meals/meal_analytics_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/meal_service.dart';
import '../../models/meal_item.dart';
import '../../models/people_split.dart';
import '../../providers/meal_service_provider.dart';
import '../../providers/meal_item_provider.dart';
import '../../providers/usage_provider.dart';

enum MealAnalyticsPeriod { week, month, year, custom }

class MealAnalyticsScreen extends ConsumerStatefulWidget {
  const MealAnalyticsScreen({super.key});

  @override
  ConsumerState<MealAnalyticsScreen> createState() =>
      _MealAnalyticsScreenState();
}

class _MealAnalyticsScreenState extends ConsumerState<MealAnalyticsScreen> {
  MealAnalyticsPeriod _selectedPeriod = MealAnalyticsPeriod.month;
  DateTime _selectedDate = DateTime.now();
  DateTime _customStartDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _customEndDate = DateTime.now();

  DateRange _getDateRange() {
    final now = _selectedDate;
    switch (_selectedPeriod) {
      case MealAnalyticsPeriod.week:
        final weekStart = now.subtract(Duration(days: now.weekday - 1));
        final start =
            DateTime(weekStart.year, weekStart.month, weekStart.day, 0, 0, 0);
        final end = start
            .add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
        return DateRange(start, end);
      case MealAnalyticsPeriod.month:
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
        return DateRange(start, end);
      case MealAnalyticsPeriod.year:
        final start = DateTime(now.year, 1, 1, 0, 0, 0);
        final end = DateTime(now.year, 12, 31, 23, 59, 59, 999);
        return DateRange(start, end);
      case MealAnalyticsPeriod.custom:
        final start = DateTime(_customStartDate.year, _customStartDate.month,
            _customStartDate.day, 0, 0, 0);
        final end = DateTime(_customEndDate.year, _customEndDate.month,
            _customEndDate.day, 23, 59, 59, 999);
        return DateRange(start, end);
    }
  }

  Future<void> _selectCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange:
          DateTimeRange(start: _customStartDate, end: _customEndDate),
    );
    if (picked != null) {
      setState(() {
        _customStartDate = picked.start;
        _customEndDate = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateRange = _getDateRange();
    final mealsAsync = ref.watch(dateRangeMealServicesProvider(dateRange));
    final mealItemsAsync = ref.watch(mealItemsProvider);

    return Column(
      children: [
        _buildPeriodSelector(),
        Expanded(
          child: mealsAsync.when(
            data: (meals) => mealItemsAsync.when(
              data: (items) => _buildAnalyticsContent(meals, items, dateRange),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, s) => Center(child: Text('Error: $e')),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Center(
                child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text('Error: $e')
              ],
            )),
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodSelector() {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Select Period',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary)),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildPeriodChip('Week', MealAnalyticsPeriod.week),
                  const SizedBox(width: 8),
                  _buildPeriodChip('Month', MealAnalyticsPeriod.month),
                  const SizedBox(width: 8),
                  _buildPeriodChip('Year', MealAnalyticsPeriod.year),
                  const SizedBox(width: 8),
                  _buildPeriodChip('Custom', MealAnalyticsPeriod.custom,
                      onTap: _selectCustomRange),
                ],
              ),
            ),
            if (_selectedPeriod == MealAnalyticsPeriod.custom) ...[
              const SizedBox(height: 8),
              Text(
                '${DateFormat('dd MMM yyyy').format(_customStartDate)} - ${DateFormat('dd MMM yyyy').format(_customEndDate)}',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.primary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodChip(String label, MealAnalyticsPeriod period,
      {VoidCallback? onTap}) {
    final isSelected = _selectedPeriod == period;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (onTap != null) onTap();
        setState(() => _selectedPeriod = period);
      },
      backgroundColor: Colors.grey[100],
      selectedColor: Theme.of(context).colorScheme.primaryContainer,
    );
  }

  Widget _buildAnalyticsContent(
      List<MealService> meals, List<MealItem> allItems, DateRange dateRange) {
    if (meals.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.analytics_outlined, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            const Text('No meal data for this period',
                style: TextStyle(fontSize: 18)),
          ],
        ),
      );
    }

    // Calculate statistics
    final totalPeople =
        meals.fold<int>(0, (sum, meal) => sum + meal.numberOfPeople);
    final totalMeals = meals.length;
    final avgPeoplePerMeal =
        totalMeals > 0 ? (totalPeople / totalMeals).toStringAsFixed(1) : '0';

    // Calculate people split totals
    int totalOfficeStaff = 0;
    int totalPublicSangha = 0;
    int totalPublicDharmshala = 0;
    for (final meal in meals) {
      totalOfficeStaff += meal.peopleSplit.officeStaff;
      totalPublicSangha += meal.peopleSplit.publicSangha;
      totalPublicDharmshala += meal.peopleSplit.publicDharmshala;
    }

    // Meal type stats
    final breakfastCount =
        meals.where((m) => m.mealType == MealType.breakfast).length;
    final lunchCount = meals.where((m) => m.mealType == MealType.lunch).length;
    final dinnerCount =
        meals.where((m) => m.mealType == MealType.dinner).length;

    final breakfastPeople = meals
        .where((m) => m.mealType == MealType.breakfast)
        .fold<int>(0, (sum, m) => sum + m.numberOfPeople);
    final lunchPeople = meals
        .where((m) => m.mealType == MealType.lunch)
        .fold<int>(0, (sum, m) => sum + m.numberOfPeople);
    final dinnerPeople = meals
        .where((m) => m.mealType == MealType.dinner)
        .fold<int>(0, (sum, m) => sum + m.numberOfPeople);

    // Items served frequency
    final Map<String, int> itemFrequency = {};
    for (final meal in meals) {
      for (final itemId in meal.itemsServed) {
        itemFrequency[itemId] = (itemFrequency[itemId] ?? 0) + 1;
      }
    }

    // Daily stats
    final Map<String, int> dailyPeople = {};
    final Map<String, PeopleSplit> dailySplit = {};
    for (final meal in meals) {
      final dateKey = DateFormat('yyyy-MM-dd').format(meal.date);
      dailyPeople[dateKey] = (dailyPeople[dateKey] ?? 0) + meal.numberOfPeople;

      if (!dailySplit.containsKey(dateKey)) {
        dailySplit[dateKey] = PeopleSplit();
      }
      dailySplit[dateKey] = PeopleSplit(
        officeStaff:
            dailySplit[dateKey]!.officeStaff + meal.peopleSplit.officeStaff,
        publicSangha:
            dailySplit[dateKey]!.publicSangha + meal.peopleSplit.publicSangha,
        publicDharmshala: dailySplit[dateKey]!.publicDharmshala +
            meal.peopleSplit.publicDharmshala,
      );
    }

    final maxDailyPeople = dailyPeople.values.isEmpty
        ? 0
        : dailyPeople.values.reduce((a, b) => a > b ? a : b);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(dateRangeMealServicesProvider),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Summary Cards
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              _buildStatCard('Total People', totalPeople.toString(),
                  Icons.people, Colors.blue),
              _buildStatCard('Total Meals', totalMeals.toString(),
                  Icons.restaurant, Colors.green),
              _buildStatCard('Avg per Meal', avgPeoplePerMeal,
                  Icons.trending_up, Colors.orange),
              _buildStatCard('Max Daily', maxDailyPeople.toString(),
                  Icons.leaderboard, Colors.red),
            ],
          ),
          const SizedBox(height: 24),

          // People Split Summary
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.group, color: Colors.purple),
                      const SizedBox(width: 8),
                      Text('People Split Summary',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildPeopleSplitBar('👔 Office Staff', totalOfficeStaff,
                      Colors.blue, totalPeople),
                  const SizedBox(height: 12),
                  _buildPeopleSplitBar('🏛️ Public in Sangha',
                      totalPublicSangha, Colors.green, totalPeople),
                  const SizedBox(height: 12),
                  _buildPeopleSplitBar('🛕 Public in Dharmshala',
                      totalPublicDharmshala, Colors.orange, totalPeople),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Meal Type Breakdown
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.pie_chart, color: Colors.purple),
                      const SizedBox(width: 8),
                      Text('Meal Type Distribution',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildMealTypeBar('🌅 Breakfast', breakfastCount,
                      breakfastPeople, Colors.orange, totalMeals),
                  const SizedBox(height: 12),
                  _buildMealTypeBar('☀️ Lunch', lunchCount, lunchPeople,
                      Colors.green, totalMeals),
                  const SizedBox(height: 12),
                  _buildMealTypeBar('🌙 Dinner', dinnerCount, dinnerPeople,
                      Colors.indigo, totalMeals),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Most Served Items
          if (itemFrequency.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.restaurant_menu, color: Colors.teal),
                        const SizedBox(width: 8),
                        Text('Most Served Items',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ..._buildMostServedItems(itemFrequency, allItems),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),

          // Daily Trend Chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.show_chart, color: Colors.blue),
                      const SizedBox(width: 8),
                      Text('Daily People Served',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                      height: 200,
                      child: _buildDailyChart(
                          dailyPeople, dailySplit, maxDailyPeople)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Recent Meals
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.list_alt, color: Colors.teal),
                      const SizedBox(width: 8),
                      Text('Recent Services',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...meals
                      .take(10)
                      .map((meal) => _buildMealListItem(meal, allItems)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildMostServedItems(
      Map<String, int> itemFrequency, List<MealItem> allItems) {
    final sortedEntries = itemFrequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final topEntries = sortedEntries.take(10);

    return topEntries.map((entry) {
      final item = allItems.firstWhere((i) => i.id == entry.key,
          orElse: () => MealItem(
              id: '',
              name: 'Unknown',
              category: '',
              createdAt: DateTime.now()));

      final maxFreq = itemFrequency.values.reduce((a, b) => a > b ? a : b);

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(item.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${entry.value} times',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: entry.value / maxFreq,
                backgroundColor: Colors.grey[200],
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.teal),
                minHeight: 6,
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _buildStatCard(
      String label, String value, IconData icon, Color color) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 8),
            Text(value,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildPeopleSplitBar(String label, int count, Color color, int total) {
    final percentage = total > 0 ? (count / total) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('$count (${(percentage * 100).toStringAsFixed(1)}%)',
                style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: percentage,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 10),
        ),
      ],
    );
  }

  Widget _buildMealTypeBar(
      String label, int count, int people, Color color, int total) {
    final percentage = total > 0 ? (count / total) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('$count meals • $people people',
                style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: percentage,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8),
        ),
      ],
    );
  }

  Widget _buildDailyChart(Map<String, int> dailyPeople,
      Map<String, PeopleSplit> dailySplit, int maxValue) {
    if (dailyPeople.isEmpty)
      return Center(
          child: Text('No data', style: TextStyle(color: Colors.grey[600])));

    final sortedEntries = dailyPeople.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: sortedEntries.length,
      itemBuilder: (context, index) {
        final entry = sortedEntries[index];
        final split = dailySplit[entry.key] ?? PeopleSplit();
        final date = DateTime.parse(entry.key);
        final total = entry.value;

        return GestureDetector(
          onTap: () => _showDailySplitDialog(date, split, total),
          child: Container(
            width: 60,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(total.toString(),
                    style: const TextStyle(
                        fontSize: 10, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Expanded(
                  child: Container(
                    width: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (split.publicDharmshala > 0)
                          _buildStackedBar(
                              split.publicDharmshala / total, Colors.orange),
                        if (split.publicSangha > 0)
                          _buildStackedBar(
                              split.publicSangha / total, Colors.green),
                        if (split.officeStaff > 0)
                          _buildStackedBar(
                              split.officeStaff / total, Colors.blue),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(DateFormat('dd\nMMM').format(date),
                    style: const TextStyle(fontSize: 9),
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStackedBar(double heightFactor, Color color) {
    return Flexible(
      flex: (heightFactor * 100).toInt().clamp(1, 100),
      child: Container(
        width: double.infinity,
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
      ),
    );
  }

  void _showDailySplitDialog(DateTime date, PeopleSplit split, int total) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(DateFormat('dd MMM yyyy').format(date)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDialogSplitRow(
                '👔 Office Staff', split.officeStaff, Colors.blue),
            _buildDialogSplitRow(
                '🏛️ Public in Sangha', split.publicSangha, Colors.green),
            _buildDialogSplitRow('🛕 Public in Dharmshala',
                split.publicDharmshala, Colors.orange),
            const Divider(),
            _buildDialogSplitRow('Total', total, Colors.purple),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'))
        ],
      ),
    );
  }

  Widget _buildDialogSplitRow(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12)),
            child: Text('$count',
                style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _buildMealListItem(MealService meal, List<MealItem> allItems) {
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');
    final servedItems =
        allItems.where((item) => meal.itemsServed.contains(item.id)).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[200]!)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(meal.getMealTypeEmoji(),
                  style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(meal.getMealTypeLabel(),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(dateFormat.format(meal.date),
                        style:
                            TextStyle(fontSize: 11, color: Colors.grey[600])),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                    color: Colors.blue[100],
                    borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.people, size: 14, color: Colors.blue[700]),
                    const SizedBox(width: 4),
                    Text(meal.numberOfPeople.toString(),
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[700])),
                  ],
                ),
              ),
            ],
          ),
          if (meal.peopleSplit.total > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (meal.peopleSplit.officeStaff > 0)
                  _buildSmallChip(
                      '👔 ${meal.peopleSplit.officeStaff}', Colors.blue),
                if (meal.peopleSplit.publicSangha > 0)
                  _buildSmallChip(
                      '🏛️ ${meal.peopleSplit.publicSangha}', Colors.green),
                if (meal.peopleSplit.publicDharmshala > 0)
                  _buildSmallChip(
                      '🛕 ${meal.peopleSplit.publicDharmshala}', Colors.orange),
              ],
            ),
          ],
          if (servedItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: servedItems
                  .take(5)
                  .map((item) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8)),
                        child: Text(item.name,
                            style: const TextStyle(fontSize: 10)),
                      ))
                  .toList(),
            ),
            if (servedItems.length > 5)
              Text('+${servedItems.length - 5} more',
                  style: TextStyle(fontSize: 10, color: Colors.grey[600])),
          ],
        ],
      ),
    );
  }

  Widget _buildSmallChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8)),
      child: Text(label,
          style: TextStyle(
              fontSize: 10, color: color, fontWeight: FontWeight.w600)),
    );
  }
}
