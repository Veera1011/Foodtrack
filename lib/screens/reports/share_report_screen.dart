// lib/screens/reports/share_report_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/meal_service_provider.dart';
import '../../providers/items_provider.dart';
import '../../providers/usage_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/meal_item_provider.dart';
import '../../models/meal_service.dart';
import '../../models/food_item.dart';
import '../../models/usage_entry.dart';
import '../../models/meal_item.dart';

class ShareReportScreen extends ConsumerStatefulWidget {
  const ShareReportScreen({super.key});

  @override
  ConsumerState<ShareReportScreen> createState() => _ShareReportScreenState();
}

class _ShareReportScreenState extends ConsumerState<ShareReportScreen> {
  DateTime _selectedDate = DateTime.now();
  bool _includePurchases = true;
  bool _includeMealServices = true;
  bool _includeCostPerPerson = true;
  bool _isGenerating = false;

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  String _generateReport(
    List<FoodItem> items,
    List<UsageEntry> usage,
    List<MealService> meals,
    List<MealItem> mealItems,
  ) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final dayName = DateFormat('EEEE').format(_selectedDate);

    StringBuffer report = StringBuffer();

    // Header
    report.writeln('═══════════════════════');
    report.writeln('🙏 *SANSERVE*');
    report.writeln('_Service & Inventory Management_');
    report.writeln('📅 ${dateFormat.format(_selectedDate)} ($dayName)');
    report.writeln('═══════════════════════');
    report.writeln();

    // Meal Services Section
    if (_includeMealServices && meals.isNotEmpty) {
      report.writeln('🍽️ *MEAL SERVICES*');
      report.writeln('─────────────────────');

      int totalPeople = 0;
      int totalStaff = 0;
      int totalSangha = 0;
      int totalDharmshala = 0;

      for (final meal in meals) {
        final emoji = meal.getMealTypeEmoji();
        final label = meal.getMealTypeLabel();
        final time = DateFormat('hh:mm a').format(meal.date);

        report.writeln();
        report.writeln('$emoji *$label* ($time)');
        report.writeln('👥 Total: ${meal.numberOfPeople} persons');

        if (meal.peopleSplit.officeStaff > 0) {
          report.writeln('   👔 Staff: ${meal.peopleSplit.officeStaff}');
        }
        if (meal.peopleSplit.publicSangha > 0) {
          report.writeln('   🏛️ Sangha: ${meal.peopleSplit.publicSangha}');
        }
        if (meal.peopleSplit.publicDharmshala > 0) {
          report.writeln(
              '   🛕 Dharmshala: ${meal.peopleSplit.publicDharmshala}');
        }

        // Items served
        if (meal.itemsServed.isNotEmpty) {
          final servedItems = mealItems
              .where((item) => meal.itemsServed.contains(item.id))
              .toList();
          if (servedItems.isNotEmpty) {
            report.writeln('   📋 Menu:');
            for (final item in servedItems) {
              report.writeln('      • ${item.name}');
            }
          }
        }

        totalPeople += meal.numberOfPeople;
        totalStaff += meal.peopleSplit.officeStaff;
        totalSangha += meal.peopleSplit.publicSangha;
        totalDharmshala += meal.peopleSplit.publicDharmshala;
      }

      report.writeln();
      report.writeln('📊 *Day Summary*');
      report.writeln('   Total Served: $totalPeople persons');
      if (totalStaff > 0) report.writeln('   👔 Staff: $totalStaff');
      if (totalSangha > 0) report.writeln('   🏛️ Sangha: $totalSangha');
      if (totalDharmshala > 0)
        report.writeln('   🛕 Dharmshala: $totalDharmshala');
      report.writeln();
    }

    // Purchases Section
    if (_includePurchases && items.isNotEmpty) {
      report.writeln('🛒 *PURCHASES*');
      report.writeln('─────────────────────');

      double totalCost = 0;
      for (final item in items) {
        final cost = item.quantityPurchased * item.unitPrice;
        totalCost += cost;
        report.writeln('• ${item.name}');
        report.writeln(
            '  ${item.quantityPurchased.toStringAsFixed(2)} kg × ₹${item.unitPrice.toStringAsFixed(0)} = ₹${cost.toStringAsFixed(0)}');
      }

      report.writeln();
      report.writeln('💰 *Total Purchase: ₹${totalCost.toStringAsFixed(0)}*');
      report.writeln();
    }

    // Usage/Expense Section
    if (usage.isNotEmpty) {
      final totalExpense = usage.fold<double>(0, (sum, e) => sum + e.expense);
      report.writeln('📉 *TODAY\'S USAGE*');
      report.writeln('─────────────────────');
      report.writeln('💵 Total Expense: ₹${totalExpense.toStringAsFixed(0)}');
      report.writeln();
    }

    // Cost Per Person Section
    if (_includeCostPerPerson && meals.isNotEmpty) {
      final totalPeople =
          meals.fold<int>(0, (sum, m) => sum + m.numberOfPeople);
      final totalExpense = usage.fold<double>(0, (sum, e) => sum + e.expense);

      report.writeln('📈 *COST ANALYSIS*');
      report.writeln('─────────────────────');
      report.writeln('👥 Total People Served: $totalPeople');

      if (totalExpense > 0 && totalPeople > 0) {
        final costPerPerson = totalExpense / totalPeople;
        report
            .writeln('💵 Total Food Cost: ₹${totalExpense.toStringAsFixed(0)}');
        report.writeln(
            '💰 *Cost Per Person: ₹${costPerPerson.toStringAsFixed(2)}*');
      } else {
        report.writeln('⚠️ No usage/expense data recorded for this day');
        report.writeln(
            '💡 Please add usage entries to calculate cost per person');
      }
      report.writeln();
    }

    // Footer
    report.writeln('═══════════════════════');
    report.writeln('🔗 www.sanmarkkam.org');
    report.writeln('_Generated by Sanserve_');
    report.writeln('© ${DateTime.now().year} Sanmarkkam.org');

    return report.toString();
  }

  Future<void> _shareToWhatsAppContact(String text) async {
    // Open WhatsApp with pre-filled message
    final encodedText = Uri.encodeComponent(text);
    final whatsappUrl = 'https://wa.me/?text=$encodedText';

    try {
      final uri = Uri.parse(whatsappUrl);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      // Fallback to whatsapp:// scheme
      _shareViaWhatsApp(text);
    }
  }

  Future<void> _shareViaWhatsApp(String text) async {
    final encodedText = Uri.encodeComponent(text);
    final whatsappUrl = 'whatsapp://send?text=$encodedText';

    try {
      final uri = Uri.parse(whatsappUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          _showErrorSnackBar('WhatsApp is not installed');
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Error opening WhatsApp: $e');
      }
    }
  }

  Future<void> _shareViaSMS(String text) async {
    final encodedText = Uri.encodeComponent(text);
    final smsUrl = 'sms:?body=$encodedText';

    try {
      final uri = Uri.parse(smsUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          _showErrorSnackBar('Cannot open SMS app');
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Error opening SMS: $e');
      }
    }
  }

  Future<void> _shareViaEmail(String text) async {
    final subject = Uri.encodeComponent(
        'Sanserve Report - ${DateFormat('dd MMM yyyy').format(_selectedDate)}');
    final body = Uri.encodeComponent(text);
    final emailUrl = 'mailto:?subject=$subject&body=$body';

    try {
      final uri = Uri.parse(emailUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          _showErrorSnackBar('Cannot open email app');
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Error opening email: $e');
      }
    }
  }

  Future<void> _copyToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 12),
              Text('Report copied to clipboard'),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showShareOptions(String report) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.all(isTablet ? 24 : 16),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(height: isTablet ? 24 : 16),
              Text(
                'Share Report',
                style: TextStyle(
                  fontSize: isTablet ? 22 : 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: isTablet ? 24 : 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildShareOption(
                    icon: Icons.message,
                    label: 'WhatsApp',
                    color: const Color(0xFF25D366),
                    onTap: () {
                      Navigator.pop(context);
                      _shareViaWhatsApp(report);
                    },
                    isTablet: isTablet,
                  ),
                  _buildShareOption(
                    icon: Icons.sms,
                    label: 'SMS',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.pop(context);
                      _shareViaSMS(report);
                    },
                    isTablet: isTablet,
                  ),
                  _buildShareOption(
                    icon: Icons.email,
                    label: 'Email',
                    color: Colors.red,
                    onTap: () {
                      Navigator.pop(context);
                      _shareViaEmail(report);
                    },
                    isTablet: isTablet,
                  ),
                  _buildShareOption(
                    icon: Icons.copy,
                    label: 'Copy',
                    color: Colors.purple,
                    onTap: () {
                      Navigator.pop(context);
                      _copyToClipboard(report);
                    },
                    isTablet: isTablet,
                  ),
                ],
              ),
              SizedBox(height: isTablet ? 24 : 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShareOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    required bool isTablet,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: EdgeInsets.all(isTablet ? 16 : 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(isTablet ? 16 : 12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: isTablet ? 32 : 28),
            ),
            SizedBox(height: isTablet ? 10 : 8),
            Text(
              label,
              style: TextStyle(
                fontSize: isTablet ? 14 : 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;
    final isDesktop = size.width > 1024;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Share Report')),
        body: const Center(child: Text('Please log in')),
      );
    }

    final dateFormat = DateFormat('dd MMM yyyy');
    final startOfDay =
        DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final endOfDay = DateTime(_selectedDate.year, _selectedDate.month,
        _selectedDate.day, 23, 59, 59, 999);
    final dateRange = DateRange(startOfDay, endOfDay);

    final mealsAsync = ref.watch(dateRangeMealServicesProvider(dateRange));
    final itemsAsync = ref.watch(itemsProvider);
    final usageAsync = ref.watch(dateRangeUsageProvider(dateRange));
    final mealItemsAsync = ref.watch(mealItemsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Share Report'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Container(
            constraints:
                BoxConstraints(maxWidth: isDesktop ? 800 : double.infinity),
            padding: EdgeInsets.all(isTablet ? 24 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // App Header Card
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isTablet ? 24 : 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFFFD84E),
                        const Color(0xFFFFC400),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFFD84E).withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(isTablet ? 12 : 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Image.asset(
                          'assets/images/sanmarkkam-logo1.png',
                          height: isTablet ? 48 : 36,
                        ),
                      ),
                      SizedBox(width: isTablet ? 16 : 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SANSERVE',
                              style: TextStyle(
                                fontSize: isTablet ? 24 : 20,
                                fontWeight: FontWeight.w900,
                                color: Colors.black87,
                                letterSpacing: 1,
                              ),
                            ),
                            Text(
                              'Service & Inventory Management',
                              style: TextStyle(
                                fontSize: isTablet ? 14 : 12,
                                color: Colors.black54,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: isTablet ? 6 : 4),
                            Row(
                              children: [
                                Icon(Icons.link,
                                    size: isTablet ? 14 : 12,
                                    color: Colors.black54),
                                SizedBox(width: isTablet ? 6 : 4),
                                Text(
                                  'www.sanmarkkam.org',
                                  style: TextStyle(
                                    fontSize: isTablet ? 12 : 10,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: isTablet ? 24 : 16),

                // Date Selection
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 20 : 16,
                      vertical: isTablet ? 12 : 8,
                    ),
                    leading: Container(
                      padding: EdgeInsets.all(isTablet ? 12 : 10),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.calendar_today,
                          color: Colors.blue[700], size: isTablet ? 24 : 20),
                    ),
                    title: Text(
                      'Report Date',
                      style: TextStyle(
                        fontSize: isTablet ? 16 : 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      dateFormat.format(_selectedDate),
                      style: TextStyle(
                        fontSize: isTablet ? 18 : 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[700],
                      ),
                    ),
                    trailing: IconButton(
                      icon: Icon(Icons.edit_calendar, size: isTablet ? 28 : 24),
                      onPressed: _selectDate,
                    ),
                    onTap: _selectDate,
                  ),
                ),
                SizedBox(height: isTablet ? 24 : 16),

                // Options Section
                Text(
                  'Include in Report',
                  style: TextStyle(
                    fontSize: isTablet ? 18 : 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: isTablet ? 12 : 8),
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      _buildOptionTile(
                        icon: Icons.restaurant,
                        title: 'Meal Services',
                        subtitle: 'People served & menu items',
                        value: _includeMealServices,
                        onChanged: (v) =>
                            setState(() => _includeMealServices = v ?? true),
                        color: Colors.orange,
                        isTablet: isTablet,
                      ),
                      const Divider(height: 1),
                      _buildOptionTile(
                        icon: Icons.shopping_cart,
                        title: 'Purchases',
                        subtitle: 'Items bought & costs',
                        value: _includePurchases,
                        onChanged: (v) =>
                            setState(() => _includePurchases = v ?? true),
                        color: Colors.green,
                        isTablet: isTablet,
                      ),
                      const Divider(height: 1),
                      _buildOptionTile(
                        icon: Icons.analytics,
                        title: 'Cost Per Person',
                        subtitle: 'Cost analysis & breakdown',
                        value: _includeCostPerPerson,
                        onChanged: (v) =>
                            setState(() => _includeCostPerPerson = v ?? true),
                        color: Colors.purple,
                        isTablet: isTablet,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: isTablet ? 24 : 16),

                // Preview Section
                Text(
                  'Preview',
                  style: TextStyle(
                    fontSize: isTablet ? 18 : 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: isTablet ? 12 : 8),
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  color: Colors.grey[50],
                  child: Container(
                    width: double.infinity,
                    constraints:
                        BoxConstraints(maxHeight: isTablet ? 400 : 300),
                    padding: EdgeInsets.all(isTablet ? 16 : 12),
                    child: mealsAsync.when(
                      data: (meals) => itemsAsync.when(
                        data: (allItems) {
                          final items = allItems.where((item) {
                            return item.datePurchased.year ==
                                    _selectedDate.year &&
                                item.datePurchased.month ==
                                    _selectedDate.month &&
                                item.datePurchased.day == _selectedDate.day;
                          }).toList();

                          return usageAsync.when(
                            data: (usage) => mealItemsAsync.when(
                              data: (mealItems) {
                                final report = _generateReport(
                                    items, usage, meals, mealItems);
                                return SingleChildScrollView(
                                  child: Text(
                                    report,
                                    style: TextStyle(
                                      fontSize: isTablet ? 13 : 11,
                                      fontFamily: 'monospace',
                                      height: 1.4,
                                    ),
                                  ),
                                );
                              },
                              loading: () => const Center(
                                  child: CircularProgressIndicator()),
                              error: (e, s) => Center(child: Text('Error: $e')),
                            ),
                            loading: () => const Center(
                                child: CircularProgressIndicator()),
                            error: (e, s) => Center(child: Text('Error: $e')),
                          );
                        },
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (e, s) => Center(child: Text('Error: $e')),
                      ),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, s) => Center(child: Text('Error: $e')),
                    ),
                  ),
                ),
                SizedBox(height: isTablet ? 32 : 24),

                // Share Button
                mealsAsync.when(
                  data: (meals) => itemsAsync.when(
                    data: (allItems) {
                      final items = allItems.where((item) {
                        return item.datePurchased.year == _selectedDate.year &&
                            item.datePurchased.month == _selectedDate.month &&
                            item.datePurchased.day == _selectedDate.day;
                      }).toList();

                      return usageAsync.when(
                        data: (usage) => mealItemsAsync.when(
                          data: (mealItems) {
                            final hasData = meals.isNotEmpty ||
                                items.isNotEmpty ||
                                usage.isNotEmpty;
                            return SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: hasData
                                    ? () {
                                        final report = _generateReport(
                                            items, usage, meals, mealItems);
                                        _showShareOptions(report);
                                      }
                                    : null,
                                icon:
                                    Icon(Icons.share, size: isTablet ? 24 : 20),
                                label: Text(
                                  'Share Report',
                                  style: TextStyle(
                                    fontSize: isTablet ? 18 : 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF25D366),
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(
                                      vertical: isTablet ? 18 : 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  elevation: 3,
                                ),
                              ),
                            );
                          },
                          loading: () => const SizedBox(),
                          error: (e, s) => const SizedBox(),
                        ),
                        loading: () => const SizedBox(),
                        error: (e, s) => const SizedBox(),
                      );
                    },
                    loading: () => const SizedBox(),
                    error: (e, s) => const SizedBox(),
                  ),
                  loading: () => const SizedBox(),
                  error: (e, s) => const SizedBox(),
                ),
                SizedBox(height: isTablet ? 24 : 16),

                // Info Card
                Container(
                  padding: EdgeInsets.all(isTablet ? 16 : 12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          color: Colors.blue[700], size: isTablet ? 24 : 20),
                      SizedBox(width: isTablet ? 16 : 12),
                      Expanded(
                        child: Text(
                          'The report includes data from the selected date. Share directly to WhatsApp or copy to clipboard.',
                          style: TextStyle(
                            fontSize: isTablet ? 14 : 12,
                            color: Colors.blue[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool?> onChanged,
    required Color color,
    required bool isTablet,
  }) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.symmetric(
        horizontal: isTablet ? 20 : 16,
        vertical: isTablet ? 8 : 4,
      ),
      secondary: Container(
        padding: EdgeInsets.all(isTablet ? 10 : 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: isTablet ? 24 : 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: isTablet ? 16 : 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: isTablet ? 13 : 11,
          color: Colors.grey[600],
        ),
      ),
      value: value,
      onChanged: onChanged,
      activeColor: color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }
}
