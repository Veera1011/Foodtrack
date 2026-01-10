import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../providers/items_provider.dart';
import '../../providers/usage_provider.dart';
import '../../models/food_item.dart';
import '../../models/usage_entry.dart';
import '../../widgets/item_card.dart';
import '../items/add_item_screen.dart';
import '../usage/add_usage_screen.dart';
import '../expenses/expense_summary_screen.dart';
import '../items/month_closing_screen.dart';
import '../reports/excel_export_screen.dart';
import '../meals/meal_services_screen.dart';
import '../products/products_screen.dart';
import '../reports/share_report_screen.dart';
import '../../widgets/role_based_button.dart';
import '../../models/app_user.dart';
import '../admin/user_management_screen.dart';

enum DashboardPeriod { today, thisMonth, thisYear, custom, all }

// Provider for selected dashboard period
final dashboardPeriodProvider =
    StateProvider<DashboardPeriod>((ref) => DashboardPeriod.thisMonth);

// Provider for custom date range
final dashboardCustomRangeProvider =
    StateProvider<DateTimeRange?>((ref) => null);

// Provider for filtered items
final filteredItemsProvider = Provider<AsyncValue<List<FoodItem>>>((ref) {
  final period = ref.watch(dashboardPeriodProvider);
  final customRange = ref.watch(dashboardCustomRangeProvider);
  final itemsAsync = ref.watch(itemsProvider);

  return itemsAsync.when(
    data: (items) {
      final filtered = _filterItemsByPeriod(items, period, customRange);
      return AsyncValue.data(filtered);
    },
    loading: () => const AsyncValue.loading(),
    error: (e, s) => AsyncValue.error(e, s),
  );
});

// Provider for filtered usage/expenses
final filteredExpensesProvider = Provider<AsyncValue<double>>((ref) {
  final period = ref.watch(dashboardPeriodProvider);
  final customRange = ref.watch(dashboardCustomRangeProvider);
  final usageAsync = ref.watch(usageProvider);

  return usageAsync.when(
    data: (entries) {
      final filtered = _filterUsageByPeriod(entries, period, customRange);
      final total =
          filtered.fold<double>(0.0, (sum, entry) => sum + entry.expense);
      return AsyncValue.data(total);
    },
    loading: () => const AsyncValue.loading(),
    error: (e, s) => AsyncValue.error(e, s),
  );
});

List<FoodItem> _filterItemsByPeriod(
  List<FoodItem> items,
  DashboardPeriod period,
  DateTimeRange? customRange,
) {
  if (period == DashboardPeriod.all) return items;

  final now = DateTime.now();
  DateTime startDate;
  DateTime endDate;

  switch (period) {
    case DashboardPeriod.today:
      startDate = DateTime(now.year, now.month, now.day);
      endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
      break;
    case DashboardPeriod.thisMonth:
      startDate = DateTime(now.year, now.month, 1);
      endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
      break;
    case DashboardPeriod.thisYear:
      startDate = DateTime(now.year, 1, 1);
      endDate = DateTime(now.year, 12, 31, 23, 59, 59);
      break;
    case DashboardPeriod.custom:
      if (customRange == null) return items;
      startDate = customRange.start;
      endDate = DateTime(customRange.end.year, customRange.end.month,
          customRange.end.day, 23, 59, 59);
      break;
    case DashboardPeriod.all:
      return items;
  }

  return items.where((item) {
    return item.datePurchased
            .isAfter(startDate.subtract(const Duration(seconds: 1))) &&
        item.datePurchased.isBefore(endDate.add(const Duration(seconds: 1)));
  }).toList();
}

List<UsageEntry> _filterUsageByPeriod(
  List<UsageEntry> entries,
  DashboardPeriod period,
  DateTimeRange? customRange,
) {
  if (period == DashboardPeriod.all) return entries;

  final now = DateTime.now();
  DateTime startDate;
  DateTime endDate;

  switch (period) {
    case DashboardPeriod.today:
      startDate = DateTime(now.year, now.month, now.day);
      endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
      break;
    case DashboardPeriod.thisMonth:
      startDate = DateTime(now.year, now.month, 1);
      endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
      break;
    case DashboardPeriod.thisYear:
      startDate = DateTime(now.year, 1, 1);
      endDate = DateTime(now.year, 12, 31, 23, 59, 59);
      break;
    case DashboardPeriod.custom:
      if (customRange == null) return entries;
      startDate = customRange.start;
      endDate = DateTime(customRange.end.year, customRange.end.month,
          customRange.end.day, 23, 59, 59);
      break;
    case DashboardPeriod.all:
      return entries;
  }

  return entries.where((entry) {
    return entry.dateUsed
            .isAfter(startDate.subtract(const Duration(seconds: 1))) &&
        entry.dateUsed.isBefore(endDate.add(const Duration(seconds: 1)));
  }).toList();
}

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Future<void> _showLogoutDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authServiceProvider).signOut();
    }
  }

  void _handleRefresh() {
    ref.invalidate(itemsProvider);
    ref.invalidate(usageProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white),
            SizedBox(width: 12),
            Text('Data refreshed successfully'),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredItemsAsync = ref.watch(filteredItemsProvider);
    final filteredExpensesAsync = ref.watch(filteredExpensesProvider);
    final selectedPeriod = ref.watch(dashboardPeriodProvider);
    final customRange = ref.watch(dashboardCustomRangeProvider);
    final currencyFormat = NumberFormat.currency(symbol: '₹', decimalDigits: 0);

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Row(
          children: [
            Image.asset(
              'assets/images/sanmarkkam-logo1.png',
              height: 32,
            ),
            const SizedBox(width: 12),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _handleRefresh,
          ),
        ],
      ),
      drawer: _buildDrawer(context),
      body: Column(
        children: [
          // Period Filter Card
          _buildPeriodFilter(context, ref, selectedPeriod, customRange),

          // Expense Summary Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primaryContainer,
                  Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withOpacity(0.7),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color:
                      Theme.of(context).colorScheme.primary.withOpacity(0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: filteredExpensesAsync.when(
              data: (expense) => Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _getPeriodLabel(selectedPeriod, customRange),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onPrimaryContainer,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              currencyFormat.format(expense),
                              style: Theme.of(context)
                                  .textTheme
                                  .displaySmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    letterSpacing: -1,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withOpacity(0.15),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          Icons.currency_rupee_rounded,
                          size: 40,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ExpenseSummaryScreen()),
                      );
                    },
                    icon: const Icon(Icons.insights_rounded),
                    label: const Text('View Detailed Analytics'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (e, s) => Text('Error: $e'),
            ),
          ),

          // Header with Item Count
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Inventory',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 4),
                      filteredItemsAsync.when(
                        data: (items) => Text(
                          '${items.length} item${items.length == 1 ? '' : 's'} in ${_getPeriodLabel(selectedPeriod, customRange).toLowerCase().replaceAll(' expense', '')}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        loading: () => const SizedBox(),
                        error: (e, s) => const SizedBox(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Items List
          Expanded(
            child: filteredItemsAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer
                                .withOpacity(0.3),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.inventory_2_rounded,
                            size: 64,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'No items found',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 48),
                          child: Text(
                            selectedPeriod == DashboardPeriod.all
                                ? 'Add your first item to start tracking your inventory'
                                : 'Try selecting a different time period or add new items',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(itemsProvider);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      return ItemCard(item: items[index]);
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('Error: $error'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(itemsProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  // Modern Drawer for Main Navigation
  // Update drawer to show role badge and user info:
  Widget _buildDrawer(BuildContext context) {
    final appUserAsync = ref.watch(currentAppUserProvider);

    return Drawer(
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.primaryContainer,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Image.asset(
                    'assets/images/sanmarkkam-logo1.png',
                    height: 40,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Sanmarkkam',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                appUserAsync.when(
                  data: (appUser) {
                    if (appUser == null) return const SizedBox();
                    return Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: appUser.role == UserRole.admin
                                ? Colors.orange[300]
                                : Colors.blue[300],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                appUser.role == UserRole.admin
                                    ? Icons.admin_panel_settings
                                    : Icons.visibility,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                appUser.role.label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            appUser.email,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    );
                  },
                  loading: () => const SizedBox(),
                  error: (e, s) => const SizedBox(),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // Show products menu item for both roles
                _buildDrawerItem(
                  context,
                  icon: Icons.shopping_bag_outlined,
                  title: 'Products',
                  subtitle: 'View products',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProductsScreen()),
                    );
                  },
                ),

                // Analytics - available for both
                _buildDrawerItem(
                  context,
                  icon: Icons.analytics_rounded,
                  title: 'Analytics',
                  subtitle: 'View expense reports',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const ExpenseSummaryScreen()),
                    );
                  },
                ),

                // Admin-only items
                AdminOnly(
                  child: Column(
                    children: [
                      _buildDrawerItem(
                        context,
                        icon: Icons.file_download_rounded,
                        title: 'Export Data',
                        subtitle: 'Export to Excel',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const ExcelExportScreen()),
                          );
                        },
                      ),
                      _buildDrawerItem(
                        context,
                        icon: Icons.event_available_rounded,
                        title: 'Close Month',
                        subtitle: 'Monthly closing',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const MonthClosingScreen()),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                AdminOnly(
                  child: Column(
                    children: [
                      _buildDrawerItem(
                        context,
                        icon: Icons.group_rounded,
                        title: 'User Management',
                        subtitle: 'Manage user accounts',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const UserManagementScreen(),
                            ),
                          );
                        },
                      ),
                      _buildDrawerItem(
                        context,
                        icon: Icons.event_available_rounded,
                        title: 'Close Month',
                        subtitle: 'Monthly closing',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const MonthClosingScreen()),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // Meal Services - available for both
                _buildDrawerItem(
                  context,
                  icon: Icons.room_service_rounded,
                  title: 'Meal Services',
                  subtitle: 'View services',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const MealServicesScreen()),
                    );
                  },
                ),

                // Share Report - available for both
                _buildDrawerItem(
                  context,
                  icon: Icons.share_rounded,
                  title: 'Share Report',
                  subtitle: 'Share daily reports',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const ShareReportScreen()),
                    );
                  },
                ),

                const Divider(height: 32),
              ],
            ),
          ),
          const Divider(height: 1),
          _buildDrawerItem(
            context,
            icon: Icons.logout_rounded,
            title: 'Logout',
            subtitle: 'Sign out of account',
            iconColor: Colors.red,
            onTap: () {
              Navigator.pop(context);
              _showLogoutDialog();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (iconColor ?? Theme.of(context).colorScheme.primary)
              .withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: iconColor ?? Theme.of(context).colorScheme.primary,
          size: 24,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: Colors.grey[600],
        ),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    );
  }

  // Bottom Navigation for Quick Actions
  Widget _buildBottomNav(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider);

    if (!isAdmin) {
      // Viewers see a simplified or no bottom nav
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.visibility, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Text(
                  'View Only Mode',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Admin sees full bottom nav
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildBottomNavButton(
                context,
                icon: Icons.add_rounded,
                label: 'Add Item',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddItemScreen()),
                  );
                },
                isPrimary: true,
              ),
              _buildBottomNavButton(
                context,
                icon: Icons.remove_rounded,
                label: 'Add Usage',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddUsageScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: isPrimary
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 22,
                    color: isPrimary
                        ? Colors.white
                        : Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isPrimary
                          ? Colors.white
                          : Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodFilter(
    BuildContext context,
    WidgetRef ref,
    DashboardPeriod selectedPeriod,
    DateTimeRange? customRange,
  ) {
    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withOpacity(0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Filter by Period',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildPeriodChip(
                    context,
                    ref,
                    'Today',
                    DashboardPeriod.today,
                    Icons.today_rounded,
                    selectedPeriod,
                  ),
                  const SizedBox(width: 8),
                  _buildPeriodChip(
                    context,
                    ref,
                    'This Month',
                    DashboardPeriod.thisMonth,
                    Icons.calendar_month_rounded,
                    selectedPeriod,
                  ),
                  const SizedBox(width: 8),
                  _buildPeriodChip(
                    context,
                    ref,
                    'This Year',
                    DashboardPeriod.thisYear,
                    Icons.calendar_today_rounded,
                    selectedPeriod,
                  ),
                  const SizedBox(width: 8),
                  _buildPeriodChip(
                    context,
                    ref,
                    'Custom',
                    DashboardPeriod.custom,
                    Icons.date_range_rounded,
                    selectedPeriod,
                    onTap: () async {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                        initialDateRange: customRange,
                        builder: (context, child) {
                          return Theme(
                            data: Theme.of(context).copyWith(
                              dialogTheme: DialogTheme(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null) {
                        ref.read(dashboardCustomRangeProvider.notifier).state =
                            picked;
                        ref.read(dashboardPeriodProvider.notifier).state =
                            DashboardPeriod.custom;
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildPeriodChip(
                    context,
                    ref,
                    'All Time',
                    DashboardPeriod.all,
                    Icons.all_inclusive_rounded,
                    selectedPeriod,
                  ),
                ],
              ),
            ),
            if (selectedPeriod == DashboardPeriod.custom &&
                customRange != null) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${DateFormat('dd MMM yyyy').format(customRange.start)} - ${DateFormat('dd MMM yyyy').format(customRange.end)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodChip(BuildContext context, WidgetRef ref, String label,
      DashboardPeriod period, IconData icon, DashboardPeriod selectedPeriod,
      {VoidCallback? onTap}) {
    final isSelected = selectedPeriod == period;
    return Material(
      color: isSelected
          ? Theme.of(context).colorScheme.primaryContainer
          : Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          if (onTap != null) {
            onTap();
          } else {
            ref.read(dashboardPeriodProvider.notifier).state = period;
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey[700],
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 14,
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey[700],
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.check_circle,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _getPeriodLabel(DashboardPeriod period, DateTimeRange? customRange) {
    switch (period) {
      case DashboardPeriod.today:
        return 'Today\'s Expense';
      case DashboardPeriod.thisMonth:
        return '${DateFormat('MMMM yyyy').format(DateTime.now())} Expense';
      case DashboardPeriod.thisYear:
        return '${DateTime.now().year} Expense';
      case DashboardPeriod.custom:
        if (customRange == null) return 'Custom Period Expense';
        return 'Custom Period Expense';
      case DashboardPeriod.all:
        return 'Total Expense (All Time)';
    }
  }
}
