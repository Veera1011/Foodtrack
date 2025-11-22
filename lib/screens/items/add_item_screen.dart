// Replace the Add Item Screen content - lib/screens/items/add_item_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/food_item.dart';
import '../../models/product.dart';
import '../../providers/auth_provider.dart';
import '../../providers/items_provider.dart';
import '../../providers/products_provider.dart';
import '../products/products_screen.dart';

class AddItemScreen extends ConsumerStatefulWidget {
  const AddItemScreen({super.key});

  @override
  ConsumerState<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends ConsumerState<AddItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();

  ProductUnit? _selectedUnit;
  Product? _selectedProduct;
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  bool _isChecking = false;
  FoodItem? _matchingItem;
  FoodItem? _previousMonthItem;

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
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
        if (_selectedProduct != null && _priceController.text.isNotEmpty) {
          _checkForMatching();
        }
      });
    }
  }

  Future<void> _checkForMatching() async {
    if (_selectedProduct == null || _priceController.text.isEmpty) {
      setState(() {
        _matchingItem = null;
        _previousMonthItem = null;
      });
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final price = double.tryParse(_priceController.text);
    if (price == null) return;

    setState(() => _isChecking = true);

    try {
      final matching =
          await ref.read(firestoreServiceProvider).findMatchingItemForPurchase(
                user.uid,
                _selectedProduct!.name,
                _selectedDate,
                price,
              );

      FoodItem? previousItem;
      if (matching != null &&
          matching.isCarriedForward &&
          matching.previousMonthItemId != null) {
        previousItem = await ref
            .read(firestoreServiceProvider)
            .getPreviousMonthItem(user.uid, matching.previousMonthItemId!);
      }

      setState(() {
        _matchingItem = matching;
        _previousMonthItem = previousItem;
        _isChecking = false;
      });

      if (matching != null) {
        _showMatchingItemDialog(matching, previousItem);
      }
    } catch (e) {
      print('Error checking for matching item: $e');
      setState(() => _isChecking = false);
    }
  }

  void _showMatchingItemDialog(FoodItem item, FoodItem? previousItem) {
    final monthFormat = DateFormat('MMMM yyyy');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green[700]),
            const SizedBox(width: 8),
            const Expanded(child: Text('Exact Match Found!')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Found "${item.name}" in ${monthFormat.format(item.datePurchased)} with the same price',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('Current Stock',
                        '${item.quantityPurchased.toStringAsFixed(2)} ${_selectedProduct?.unitShortLabel ?? 'kg'}'),
                    const SizedBox(height: 4),
                    _buildInfoRow('Price',
                        '₹${item.unitPrice.toStringAsFixed(2)}/${_selectedProduct?.unitShortLabel ?? 'kg'}'),
                    const SizedBox(height: 4),
                    _buildInfoRow(
                        'Month', monthFormat.format(item.datePurchased)),
                    if (item.isCarriedForward && previousItem != null) ...[
                      const Divider(height: 16),
                      Row(
                        children: [
                          Icon(Icons.history,
                              size: 14, color: Colors.blue[700]),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Carried from ${monthFormat.format(previousItem.datePurchased)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.blue[700],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.add_circle, color: Colors.blue[700], size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'New stock will be ADDED to this existing entry',
                        style: TextStyle(
                          color: Colors.blue[700],
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _selectedProduct = null;
                _priceController.clear();
                _matchingItem = null;
                _previousMonthItem = null;
              });
            },
            child: const Text('Change Details'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('Add to This Stock'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveItem() async {
    if (!_formKey.currentState!.validate()) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      final name = _selectedProduct!.name;
      final quantity = double.parse(_quantityController.text);
      final price = double.parse(_priceController.text);

      if (_matchingItem != null) {
        await ref
            .read(firestoreServiceProvider)
            .addQuantityToItem(user.uid, _matchingItem!.id, quantity);

        if (mounted) {
          final monthFormat = DateFormat('MMMM yyyy');
          final newTotal = _matchingItem!.quantityPurchased + quantity;

          String message =
              'Added ${quantity.toStringAsFixed(2)} ${_selectedProduct!.unitShortLabel} to $name\n'
              'New total: ${newTotal.toStringAsFixed(2)} ${_selectedProduct!.unitShortLabel} @ ₹${price.toStringAsFixed(2)}/${_selectedProduct!.unitShortLabel}\n'
              'Month: ${monthFormat.format(_selectedDate)}';

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
            ),
          );
          Navigator.of(context).pop();
        }
      } else {
        final item = FoodItem(
          id: '',
          name: name,
          quantityPurchased: quantity,
          unitPrice: price,
          datePurchased: _selectedDate,
          isCarriedForward: false,
          isMonthClosed: false,
        );

        await ref.read(firestoreServiceProvider).addItem(user.uid, item);

        if (mounted) {
          final monthFormat = DateFormat('MMMM yyyy');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'New entry created: $name\n'
                '${quantity.toStringAsFixed(2)} ${_selectedProduct!.unitShortLabel} @ ₹${price.toStringAsFixed(2)}/${_selectedProduct!.unitShortLabel}\n'
                'Month: ${monthFormat.format(_selectedDate)}',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final monthFormat = DateFormat('MMMM yyyy');
    final activeProducts = ref.watch(activeProductsProvider);

    return Scaffold(
      appBar: AppBar(
        title:
            Text(_matchingItem != null ? 'Add More Stock' : 'Add New Purchase'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Manage Products',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProductsScreen()),
              );
            },
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Month Indicator
            Card(
              color: Colors.purple[50],
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.calendar_month, color: Colors.purple[700]),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Purchase Month',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          monthFormat.format(_selectedDate),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.purple[700],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Matching Item Info
            if (_matchingItem != null)
              Card(
                color: Colors.green[50],
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.inventory, color: Colors.green[700]),
                          const SizedBox(width: 8),
                          Text(
                            'Adding to Existing Stock',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green[700],
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      _buildInfoRowWidget('Item', _matchingItem!.name),
                      const SizedBox(height: 6),
                      _buildInfoRowWidget(
                        'Current Stock',
                        '${_matchingItem!.quantityPurchased.toStringAsFixed(2)} ${_selectedProduct?.unitShortLabel ?? 'kg'}',
                      ),
                      const SizedBox(height: 6),
                      _buildInfoRowWidget(
                        'Price',
                        '₹${_matchingItem!.unitPrice.toStringAsFixed(2)}/${_selectedProduct?.unitShortLabel ?? 'kg'}',
                      ),
                    ],
                  ),
                ),
              ),

            // Checking indicator
            if (_isChecking)
              Card(
                color: Colors.blue[50],
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Checking for duplicates...',
                        style: TextStyle(color: Colors.blue[700]),
                      ),
                    ],
                  ),
                ),
              ),

            // Step 1: Unit Selection
            Text(
              'Step 1: Select Unit',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ProductUnit>(
              value: _selectedUnit,
              decoration: const InputDecoration(
                labelText: 'Unit of Measurement',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.straighten),
                helperText: 'Select the unit first, then choose product',
              ),
              items: ProductUnit.values.map((unit) {
                return DropdownMenuItem(
                  value: unit,
                  child: Text(unit.label),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedUnit = value;
                  _selectedProduct = null; // Reset product when unit changes
                });
              },
              validator: (value) {
                if (value == null) {
                  return 'Please select a unit';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Step 2: Product Selection (only shown after unit is selected)
            if (_selectedUnit != null) ...[
              Text(
                'Step 2: Select Product',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (context) {
                  // Filter products by selected unit
                  final filteredProducts = activeProducts
                      .where((p) => p.unit == _selectedUnit)
                      .toList();

                  if (filteredProducts.isEmpty) {
                    return Card(
                      color: Colors.orange[50],
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.warning_amber,
                                    color: Colors.orange[700]),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'No products available for ${_selectedUnit!.label}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orange[900],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add products with this unit in Products Management',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.orange[800],
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ProductsScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Add Products'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange[700],
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<Product>(
                        value: _selectedProduct,
                        decoration: InputDecoration(
                          labelText:
                              'Select Product (${_selectedUnit!.shortLabel})',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.food_bank),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            tooltip: 'Add new product',
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ProductsScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                        items: filteredProducts.map((product) {
                          return DropdownMenuItem(
                            value: product,
                            child: Text(
                                '${product.name} (${product.unitShortLabel})'),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedProduct = value;
                          });
                          if (value != null &&
                              _priceController.text.isNotEmpty) {
                            _checkForMatching();
                          }
                        },
                        validator: (value) {
                          if (value == null) {
                            return 'Please select a product';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.info_outline,
                              size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Don\'t see your product? Tap + to add it',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey[600]),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
            ],

            // Step 3: Quantity and Price (only shown after product is selected)
            if (_selectedProduct != null) ...[
              Text(
                'Step 3: Enter Details',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),

              // Price Input
              TextFormField(
                controller: _priceController,
                decoration: InputDecoration(
                  labelText: 'Unit Price',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.currency_rupee),
                  suffixText: '/${_selectedProduct!.unitShortLabel}',
                  helperText: 'Price per ${_selectedProduct!.unitShortLabel}',
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (value) {
                  setState(() {});
                  if (_selectedProduct != null) {
                    _checkForMatching();
                  }
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter price';
                  }
                  final price = double.tryParse(value);
                  if (price == null) {
                    return 'Please enter a valid number';
                  }
                  if (price <= 0) {
                    return 'Price must be greater than 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Quantity Input
              TextFormField(
                controller: _quantityController,
                decoration: InputDecoration(
                  labelText: _matchingItem != null
                      ? 'Quantity to Add'
                      : 'Quantity Purchased',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.scale),
                  suffixText: _selectedProduct!.unitShortLabel,
                  helperText: _matchingItem != null
                      ? 'Will be added to existing ${_matchingItem!.quantityPurchased.toStringAsFixed(2)} ${_selectedProduct!.unitShortLabel}'
                      : 'Total quantity purchased',
                  helperMaxLines: 2,
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (value) => setState(() {}),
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
              ),
              const SizedBox(height: 16),

              // Total Cost Calculator
              if (_quantityController.text.isNotEmpty &&
                  _priceController.text.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.purple[50]!, Colors.purple[100]!],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.purple[300]!),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.calculate, color: Colors.purple[700]),
                          const SizedBox(width: 8),
                          Text(
                            'Purchase Summary',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.purple[700],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Product:'),
                          Text(
                            _selectedProduct!.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Quantity:'),
                          Text(
                            '${_quantityController.text} ${_selectedProduct!.unitShortLabel}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Price per unit:'),
                          Text(
                            '₹${_priceController.text}/${_selectedProduct!.unitShortLabel}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Cost:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.purple[900],
                            ),
                          ),
                          Text(
                            '₹${_calculateTotalCost().toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Colors.purple[700],
                            ),
                          ),
                        ],
                      ),
                      if (_matchingItem != null) ...[
                        const Divider(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Current Stock:'),
                                  Text(
                                    '${_matchingItem!.quantityPurchased.toStringAsFixed(2)} ${_selectedProduct!.unitShortLabel}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Adding:'),
                                  Text(
                                    '+ ${_quantityController.text} ${_selectedProduct!.unitShortLabel}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.green[700],
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'New Total:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green[900],
                                    ),
                                  ),
                                  Text(
                                    '${(_matchingItem!.quantityPurchased + (double.tryParse(_quantityController.text) ?? 0)).toStringAsFixed(2)} ${_selectedProduct!.unitShortLabel}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.green[700],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // Date Selection
              ListTile(
                title: const Text('Purchase Date'),
                subtitle: Text(
                  '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year} (${monthFormat.format(_selectedDate)})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                leading: const Icon(Icons.calendar_today),
                trailing: const Icon(Icons.edit_calendar),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                onTap: _selectDate,
              ),
              const SizedBox(height: 24),

              // Save Button
              FilledButton.icon(
                onPressed: _isLoading || _isChecking ? null : _saveItem,
                icon: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(_matchingItem != null
                        ? Icons.add_shopping_cart
                        : Icons.save),
                label: Text(
                  _isLoading
                      ? 'Saving...'
                      : _matchingItem != null
                          ? 'Add to Existing Stock'
                          : 'Create New Entry',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  double _calculateTotalCost() {
    final quantity = double.tryParse(_quantityController.text) ?? 0;
    final price = double.tryParse(_priceController.text) ?? 0;
    return quantity * price;
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildInfoRowWidget(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    );
  }
}
