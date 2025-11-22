import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/food_item.dart';
import '../../models/product.dart';
import '../../models/usage_entry.dart';
import '../../providers/auth_provider.dart';
import '../../providers/items_provider.dart';
import '../../providers/products_provider.dart';
import '../../providers/usage_provider.dart';

class AddUsageScreen extends ConsumerStatefulWidget {
  const AddUsageScreen({super.key});

  @override
  ConsumerState<AddUsageScreen> createState() => _AddUsageScreenState();
}

class _AddUsageScreenState extends ConsumerState<AddUsageScreen> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  FoodItem? _selectedItem;
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  List<FoodItem> _availableItems = [];
  Map<String, double> _remainingStocks = {};

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  bool _isSameMonth(DateTime date1, DateTime date2) {
    return date1.year == date2.year && date1.month == date2.month;
  }

  Future<void> _loadRemainingStocks(List<FoodItem> items) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final stocks = <String, double>{};
    for (final item in items) {
      final remaining = await _getRemainingQuantityForMonth(item.id);
      stocks[item.id] = remaining;
    }

    if (mounted) {
      setState(() {
        _remainingStocks = stocks;
      });
    }
  }

  List<FoodItem> _filterAndSortItems(List<FoodItem> allItems) {
    final itemsByName = <String, List<FoodItem>>{};

    for (final item in allItems) {
      if (!item.isMonthClosed && (_remainingStocks[item.id] ?? 0) > 0) {
        if (!itemsByName.containsKey(item.name)) {
          itemsByName[item.name] = [];
        }
        itemsByName[item.name]!.add(item);
      }
    }

    final sortedItems = <FoodItem>[];
    for (final items in itemsByName.values) {
      items.sort((a, b) => a.datePurchased.compareTo(b.datePurchased));
      sortedItems.addAll(items);
    }

    return sortedItems;
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _onItemSelected(FoodItem? item) {
    setState(() {
      _selectedItem = item;
    });
  }

  double _calculateExpense() {
    final quantity = double.tryParse(_quantityController.text) ?? 0;
    final price = _selectedItem?.unitPrice ?? 0;
    return quantity * price;
  }

  Future<double> _getRemainingQuantityForMonth(String itemId) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return 0;

    final itemsAsync = await ref.read(itemsProvider.future);
    final item = itemsAsync.firstWhere((i) => i.id == itemId);

    final usageAsync = await ref.read(usageProvider.future);
    final monthlyUsage = usageAsync
        .where((usage) =>
            usage.itemId == itemId &&
            _isSameMonth(usage.dateUsed, item.datePurchased))
        .toList();

    final totalUsed = monthlyUsage.fold<double>(
      0.0,
      (sum, usage) => sum + usage.quantityUsed,
    );

    final remaining = item.quantityPurchased - totalUsed;
    return remaining;
  }

  Product? _getProductForItem(FoodItem item, List<Product> products) {
    // Try to find product by matching the item name with product display name
    return products.firstWhere(
      (p) => item.name == p.displayName || item.name.startsWith(p.name),
      orElse: () => products.first, // fallback to first product
    );
  }

  String _getUnitLabel(FoodItem item, List<Product> products) {
    final product = _getProductForItem(item, products);
    return product?.unitShortLabel ?? 'kg'; // Add null check with fallback
  }

  Future<void> _saveUsage() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedItem == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an item')),
      );
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      final products = await ref.read(productsProvider.future);
      final quantityUsed = double.parse(_quantityController.text);
      final unitPrice = _selectedItem!.unitPrice;
      final expense = quantityUsed * unitPrice;

      final remaining = await _getRemainingQuantityForMonth(_selectedItem!.id);

      if (quantityUsed > remaining) {
        if (mounted) {
          final monthFormat = DateFormat('MMMM yyyy');
          final unit = _getUnitLabel(_selectedItem!, products);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Insufficient quantity in ${monthFormat.format(_selectedItem!.datePurchased)} stock.\n'
                'Available: ${remaining.toStringAsFixed(2)} $unit\n'
                'Requested: ${quantityUsed.toStringAsFixed(2)} $unit',
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
        setState(() => _isLoading = false);
        return;
      }

      final usage = UsageEntry(
        id: '',
        itemId: _selectedItem!.id,
        quantityUsed: quantityUsed,
        dateUsed: _selectedDate,
        expense: expense,
      );

      await ref.read(firestoreServiceProvider).addUsage(user.uid, usage);

      if (mounted) {
        final monthFormat = DateFormat('MMMM yyyy');
        final unit = _getUnitLabel(_selectedItem!, products);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Usage recorded from ${monthFormat.format(_selectedItem!.datePurchased)} stock:\n'
              '${quantityUsed.toStringAsFixed(2)} $unit @ ₹${unitPrice.toStringAsFixed(2)}/$unit\n'
              'Remaining: ${(remaining - quantityUsed).toStringAsFixed(2)} $unit',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(itemsProvider);
    final productsAsync = ref.watch(productsProvider);
    final dateFormat = DateFormat('dd MMM yyyy');
    final monthFormat = DateFormat('MMM yyyy');
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Usage'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('FIFO Stock Usage'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'First In, First Out (FIFO) Method:\n\n'
                          '• Always use oldest stock first\n'
                          '• Items are sorted by purchase date\n'
                          '• Dropdown shows all available stocks with dates\n'
                          '• Oldest stock appears first for each item\n'
                          '• Only items with remaining stock are shown\n\n',
                          style: TextStyle(fontSize: 14),
                        ),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Example:\nIf you have Rice from Oct and Nov, use October stock first before moving to November stock.',
                            style: TextStyle(
                                fontSize: 13, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Got it'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: productsAsync.when(
        data: (products) {
          return Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.all(isTablet ? 24 : 16),
              children: [
                // FIFO Notice
                Card(
                  color: Colors.blue[50],
                  child: Padding(
                    padding: EdgeInsets.all(isTablet ? 16 : 12),
                    child: Row(
                      children: [
                        Icon(Icons.priority_high,
                            color: Colors.blue[700], size: isTablet ? 28 : 24),
                        SizedBox(width: isTablet ? 16 : 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'FIFO Stock Management',
                                style: TextStyle(
                                  fontSize: isTablet ? 16 : 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue[700],
                                ),
                              ),
                              SizedBox(height: isTablet ? 6 : 4),
                              Text(
                                'Always select the oldest stock first (First In, First Out)',
                                style: TextStyle(
                                  fontSize: isTablet ? 14 : 12,
                                  color: Colors.blue[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: isTablet ? 24 : 16),

                // Item Selection
                itemsAsync.when(
                  data: (allItems) {
                    if (_remainingStocks.isEmpty) {
                      _loadRemainingStocks(allItems);
                    }

                    final availableItems = _filterAndSortItems(allItems);
                    _availableItems = availableItems;

                    if (availableItems.isEmpty) {
                      return Card(
                        color: Colors.orange[50],
                        child: Padding(
                          padding: EdgeInsets.all(isTablet ? 20 : 16),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.warning_amber,
                                      color: Colors.orange,
                                      size: isTablet ? 28 : 24),
                                  SizedBox(width: isTablet ? 16 : 12),
                                  Expanded(
                                    child: Text(
                                      'No items with available stock',
                                      style: TextStyle(
                                        color: Colors.orange,
                                        fontWeight: FontWeight.bold,
                                        fontSize: isTablet ? 16 : 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isTablet ? 16 : 12),
                              Text(
                                'All items are either fully consumed or from closed months.',
                                style: TextStyle(fontSize: isTablet ? 15 : 13),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<FoodItem>(
                          value: _selectedItem,
                          decoration: InputDecoration(
                            labelText: 'Select Item & Stock',
                            labelStyle: TextStyle(fontSize: isTablet ? 16 : 14),
                            border: const OutlineInputBorder(),
                            prefixIcon:
                                Icon(Icons.inventory, size: isTablet ? 28 : 24),
                            helperText: 'Select oldest stock first (FIFO)',
                            helperStyle:
                                TextStyle(fontSize: isTablet ? 14 : 12),
                            helperMaxLines: 2,
                          ),
                          isExpanded: true,
                          items: availableItems.map((item) {
                            final remaining = _remainingStocks[item.id] ?? 0;
                            final isOldest =
                                _isOldestStock(item, availableItems);
                            final unit = _getUnitLabel(item, products);

                            return DropdownMenuItem(
                              value: item,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                    vertical: isTablet ? 8 : 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.name,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: isTablet ? 16 : 14,
                                            ),
                                          ),
                                        ),
                                        if (isOldest)
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isTablet ? 8 : 6,
                                              vertical: isTablet ? 4 : 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.green[100],
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'USE FIRST',
                                              style: TextStyle(
                                                fontSize: isTablet ? 11 : 9,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.green[700],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    SizedBox(height: isTablet ? 4 : 2),
                                    Row(
                                      children: [
                                        Icon(Icons.calendar_today,
                                            size: isTablet ? 14 : 11,
                                            color: Colors.grey[600]),
                                        SizedBox(width: isTablet ? 6 : 4),
                                        Text(
                                          'Purchased: ${dateFormat.format(item.datePurchased)}',
                                          style: TextStyle(
                                            fontSize: isTablet ? 13 : 11,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                        SizedBox(width: isTablet ? 12 : 8),
                                        Icon(Icons.event,
                                            size: isTablet ? 14 : 11,
                                            color: Colors.grey[600]),
                                        SizedBox(width: isTablet ? 6 : 4),
                                        Text(
                                          monthFormat
                                              .format(item.datePurchased),
                                          style: TextStyle(
                                            fontSize: isTablet ? 13 : 11,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blue[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: isTablet ? 4 : 2),
                                    Row(
                                      children: [
                                        Text(
                                          '₹${item.unitPrice.toStringAsFixed(2)}/$unit',
                                          style: TextStyle(
                                            fontSize: isTablet ? 13 : 11,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                        SizedBox(width: isTablet ? 12 : 8),
                                        Text('•',
                                            style: TextStyle(
                                                color: Colors.grey[400])),
                                        SizedBox(width: isTablet ? 12 : 8),
                                        Text(
                                          'Available: ${remaining.toStringAsFixed(2)} $unit',
                                          style: TextStyle(
                                            fontSize: isTablet ? 13 : 11,
                                            fontWeight: FontWeight.bold,
                                            color: remaining > 0
                                                ? Colors.green[700]
                                                : Colors.red[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (item.isCarriedForward) ...[
                                      SizedBox(height: isTablet ? 4 : 2),
                                      Row(
                                        children: [
                                          Icon(Icons.forward,
                                              size: isTablet ? 12 : 10,
                                              color: Colors.blue[600]),
                                          SizedBox(width: isTablet ? 6 : 4),
                                          Text(
                                            'Carried forward from previous month',
                                            style: TextStyle(
                                              fontSize: isTablet ? 12 : 10,
                                              fontStyle: FontStyle.italic,
                                              color: Colors.blue[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: _onItemSelected,
                          validator: (value) {
                            if (value == null) {
                              return 'Please select an item';
                            }
                            return null;
                          },
                          menuMaxHeight: 400,
                        ),
                        SizedBox(height: isTablet ? 12 : 8),
                        // FIFO Warning
                        if (_selectedItem != null &&
                            !_isOldestStock(_selectedItem!, availableItems))
                          Container(
                            padding: EdgeInsets.all(isTablet ? 12 : 8),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.orange[300]!),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber,
                                    size: isTablet ? 20 : 16,
                                    color: Colors.orange[700]),
                                SizedBox(width: isTablet ? 12 : 8),
                                Expanded(
                                  child: Text(
                                    '⚠️ Consider using older stock first (FIFO principle)',
                                    style: TextStyle(
                                      fontSize: isTablet ? 13 : 11,
                                      color: Colors.orange[900],
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) => Text('Error: $error'),
                ),
                SizedBox(height: isTablet ? 24 : 16),

                // Item Details Card
                if (_selectedItem != null)
                  Card(
                    color: Colors.blue[50],
                    child: Padding(
                      padding: EdgeInsets.all(isTablet ? 20 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.info,
                                  color: Colors.blue[700],
                                  size: isTablet ? 24 : 20),
                              SizedBox(width: isTablet ? 12 : 8),
                              Text(
                                'Selected Stock Information',
                                style: TextStyle(
                                  fontSize: isTablet ? 16 : 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue[700],
                                ),
                              ),
                            ],
                          ),
                          Divider(height: isTablet ? 20 : 16),
                          _buildInfoRow(
                            'Purchase Date',
                            dateFormat.format(_selectedItem!.datePurchased),
                            isTablet,
                          ),
                          SizedBox(height: isTablet ? 12 : 8),
                          _buildInfoRow(
                            'Stock Month',
                            monthFormat.format(_selectedItem!.datePurchased),
                            isTablet,
                          ),
                          SizedBox(height: isTablet ? 12 : 8),
                          _buildInfoRow(
                            'Purchase Price',
                            '₹${_selectedItem!.unitPrice.toStringAsFixed(2)}/${_getUnitLabel(_selectedItem!, products)}',
                            isTablet,
                          ),
                          SizedBox(height: isTablet ? 12 : 8),
                          _buildInfoRow(
                            'Purchased Quantity',
                            '${_selectedItem!.quantityPurchased.toStringAsFixed(2)} ${_getUnitLabel(_selectedItem!, products)}',
                            isTablet,
                          ),
                          SizedBox(height: isTablet ? 12 : 8),
                          FutureBuilder<double>(
                            future: _getRemainingQuantityForMonth(
                                _selectedItem!.id),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Available Stock',
                                        style: TextStyle(
                                            fontSize: isTablet ? 15 : 13)),
                                    SizedBox(
                                      width: isTablet ? 20 : 16,
                                      height: isTablet ? 20 : 16,
                                      child: const CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ],
                                );
                              }
                              if (snapshot.hasError) {
                                return _buildInfoRow('Available Stock',
                                    'Error loading', isTablet,
                                    color: Colors.red);
                              }
                              final remaining = snapshot.data ?? 0;
                              return Column(
                                children: [
                                  _buildInfoRow(
                                    'Available Stock',
                                    '${remaining.toStringAsFixed(2)} ${_getUnitLabel(_selectedItem!, products)}',
                                    isTablet,
                                    color: remaining > 0
                                        ? Colors.green
                                        : Colors.red,
                                  ),
                                  SizedBox(height: isTablet ? 12 : 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: remaining /
                                          _selectedItem!.quantityPurchased,
                                      backgroundColor: Colors.grey[300],
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        remaining >
                                                _selectedItem!
                                                        .quantityPurchased *
                                                    0.5
                                            ? Colors.green
                                            : remaining >
                                                    _selectedItem!
                                                            .quantityPurchased *
                                                        0.2
                                                ? Colors.orange
                                                : Colors.red,
                                      ),
                                      minHeight: isTablet ? 8 : 6,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                SizedBox(height: isTablet ? 24 : 16),

                // Quantity Input
                TextFormField(
                  controller: _quantityController,
                  decoration: InputDecoration(
                    labelText: 'Quantity Used',
                    labelStyle: TextStyle(fontSize: isTablet ? 16 : 14),
                    border: const OutlineInputBorder(),
                    prefixIcon: Icon(Icons.scale, size: isTablet ? 28 : 24),
                    suffixText: _selectedItem != null
                        ? _getUnitLabel(_selectedItem!, products)
                        : '',
                    helperText: 'Enter the amount to use from this stock',
                    helperStyle: TextStyle(fontSize: isTablet ? 14 : 12),
                    helperMaxLines: 2,
                  ),
                  style: TextStyle(fontSize: isTablet ? 16 : 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter quantity';
                    }
                    final quantity = double.tryParse(value);
                    if (quantity == null) {
                      return 'Please enter a valid number';
                    }
                    if (quantity <= 0) {
                      return 'Quantity must be greater than 0';
                    }
                    return null;
                  },
                  onChanged: (value) => setState(() {}),
                ),
                SizedBox(height: isTablet ? 24 : 16),

                // Expense Preview
                if (_selectedItem != null &&
                    _quantityController.text.isNotEmpty)
                  Container(
                    padding: EdgeInsets.all(isTablet ? 20 : 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.green[50]!, Colors.green[100]!],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green[300]!),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calculate,
                                color: Colors.green[700],
                                size: isTablet ? 24 : 20),
                            SizedBox(width: isTablet ? 12 : 8),
                            Text(
                              'Expense Calculation',
                              style: TextStyle(
                                fontSize: isTablet ? 16 : 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.green[700],
                              ),
                            ),
                          ],
                        ),
                        Divider(height: isTablet ? 20 : 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Quantity:',
                                style: TextStyle(fontSize: isTablet ? 15 : 13)),
                            Text(
                              '${_quantityController.text} ${_getUnitLabel(_selectedItem!, products)}',
                              style: TextStyle(
                                  fontSize: isTablet ? 15 : 13,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        SizedBox(height: isTablet ? 8 : 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                                'Price per ${_getUnitLabel(_selectedItem!, products)}:',
                                style: TextStyle(fontSize: isTablet ? 15 : 13)),
                            Text(
                              '₹${_selectedItem!.unitPrice.toStringAsFixed(2)}',
                              style: TextStyle(
                                  fontSize: isTablet ? 15 : 13,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        Divider(height: isTablet ? 20 : 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Expense:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: isTablet ? 18 : 16,
                                color: Colors.green[900],
                              ),
                            ),
                            Text(
                              '₹${_calculateExpense().toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: isTablet ? 22 : 20,
                                color: Colors.green[700],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: isTablet ? 12 : 8),
                        Container(
                          padding: EdgeInsets.all(isTablet ? 12 : 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.inventory_2,
                                  size: isTablet ? 16 : 14,
                                  color: Colors.grey[600]),
                              SizedBox(width: isTablet ? 8 : 6),
                              Expanded(
                                child: Text(
                                  'From ${monthFormat.format(_selectedItem!.datePurchased)} stock (${dateFormat.format(_selectedItem!.datePurchased)})',
                                  style: TextStyle(
                                      fontSize: isTablet ? 13 : 11,
                                      color: Colors.grey[700]),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(height: isTablet ? 24 : 16),

                // Date Selection
                ListTile(
                  title: Text('Usage Date',
                      style: TextStyle(fontSize: isTablet ? 16 : 14)),
                  subtitle: Text(
                    dateFormat.format(_selectedDate),
                    style: TextStyle(
                        fontSize: isTablet ? 15 : 13,
                        fontWeight: FontWeight.bold),
                  ),
                  leading: Icon(Icons.calendar_today, size: isTablet ? 28 : 24),
                  trailing: Icon(Icons.edit_calendar, size: isTablet ? 28 : 24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                  onTap: _selectDate,
                ),
                SizedBox(height: isTablet ? 32 : 24),

                // Save Button
                FilledButton.icon(
                  onPressed:
                      _isLoading || _availableItems.isEmpty ? null : _saveUsage,
                  icon: _isLoading
                      ? SizedBox(
                          height: isTablet ? 24 : 20,
                          width: isTablet ? 24 : 20,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(Icons.save, size: isTablet ? 24 : 20),
                  label: Text(
                    _isLoading ? 'Saving...' : 'Save Usage Entry',
                    style: TextStyle(fontSize: isTablet ? 16 : 14),
                  ),
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: isTablet ? 20 : 16),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Text('Error loading products: $error'),
        ),
      ),
    );
  }

  bool _isOldestStock(FoodItem item, List<FoodItem> allItems) {
    final sameNameItems = allItems.where((i) => i.name == item.name).toList();
    if (sameNameItems.isEmpty) return false;

    sameNameItems.sort((a, b) => a.datePurchased.compareTo(b.datePurchased));
    return sameNameItems.first.id == item.id;
  }

  Widget _buildInfoRow(String label, String value, bool isTablet,
      {Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: isTablet ? 15 : 13)),
        Text(
          value,
          style: TextStyle(
            fontSize: isTablet ? 15 : 13,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
