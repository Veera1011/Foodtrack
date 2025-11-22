// lib/screens/meals/add_meal_service_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/meal_service.dart';
import '../../models/meal_item.dart';
import '../../models/people_split.dart';
import '../../providers/auth_provider.dart';
import '../../providers/items_provider.dart';
import '../../providers/meal_item_provider.dart';

class AddMealServiceScreen extends ConsumerStatefulWidget {
  final MealService? mealService;

  const AddMealServiceScreen({super.key, this.mealService});

  @override
  ConsumerState<AddMealServiceScreen> createState() =>
      _AddMealServiceScreenState();
}

class _AddMealServiceScreenState extends ConsumerState<AddMealServiceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _officeStaffController = TextEditingController();
  final _publicSanghaController = TextEditingController();
  final _publicDharmshalaController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  MealType _selectedMealType = MealType.lunch;
  List<String> _selectedItemIds = [];
  bool _isLoading = false;

  int get _totalPeople {
    final staff = int.tryParse(_officeStaffController.text) ?? 0;
    final sangha = int.tryParse(_publicSanghaController.text) ?? 0;
    final dharmshala = int.tryParse(_publicDharmshalaController.text) ?? 0;
    return staff + sangha + dharmshala;
  }

  @override
  void initState() {
    super.initState();
    if (widget.mealService != null) {
      _selectedDate = widget.mealService!.date;
      _selectedTime = TimeOfDay.fromDateTime(widget.mealService!.date);
      _selectedMealType = widget.mealService!.mealType;
      _officeStaffController.text =
          widget.mealService!.peopleSplit.officeStaff.toString();
      _publicSanghaController.text =
          widget.mealService!.peopleSplit.publicSangha.toString();
      _publicDharmshalaController.text =
          widget.mealService!.peopleSplit.publicDharmshala.toString();
      _selectedItemIds = List.from(widget.mealService!.itemsServed);
      _notesController.text = widget.mealService!.notes ?? '';
    } else {
      _officeStaffController.text = '0';
      _publicSanghaController.text = '0';
      _publicDharmshalaController.text = '0';
    }
  }

  @override
  void dispose() {
    _officeStaffController.dispose();
    _publicSanghaController.dispose();
    _publicDharmshalaController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _selectTime() async {
    final picked =
        await showTimePicker(context: context, initialTime: _selectedTime);
    if (picked != null) setState(() => _selectedTime = picked);
  }

  void _showItemSelectionDialog() {
    final mealItemsAsync = ref.read(activeMealItemsProvider);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Select Items Served'),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child: mealItemsAsync.when(
                data: (items) {
                  final categoryItems = items.where((item) {
                    final cat = item.category;
                    if (_selectedMealType == MealType.breakfast &&
                        cat == 'breakfast') return true;
                    if (_selectedMealType == MealType.lunch && cat == 'lunch')
                      return true;
                    if (_selectedMealType == MealType.dinner && cat == 'dinner')
                      return true;
                    if (cat == 'snack' || cat == 'beverage') return true;
                    return cat == _selectedMealType.toString().split('.').last;
                  }).toList();

                  final otherItems = items
                      .where((item) => !categoryItems.contains(item))
                      .toList();
                  final allItems = [...categoryItems, ...otherItems];

                  if (allItems.isEmpty) {
                    return const Center(
                        child: Text(
                            'No items available.\nAdd items in Master Data first.'));
                  }

                  return ListView.builder(
                    itemCount: allItems.length,
                    itemBuilder: (context, index) {
                      final item = allItems[index];
                      final isSelected = _selectedItemIds.contains(item.id);
                      final isRecommended = categoryItems.contains(item);

                      return CheckboxListTile(
                        value: isSelected,
                        onChanged: (value) {
                          setDialogState(() {
                            if (value == true) {
                              _selectedItemIds.add(item.id);
                            } else {
                              _selectedItemIds.remove(item.id);
                            }
                          });
                          setState(() {});
                        },
                        title: Row(
                          children: [
                            Text(item.name),
                            if (isRecommended) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.green[100],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text('Recommended',
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.green[700])),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(item.category.toUpperCase(),
                            style: const TextStyle(fontSize: 11)),
                        secondary: CircleAvatar(
                          radius: 16,
                          backgroundColor:
                              _getCategoryColor(item.category).withOpacity(0.2),
                          child: Text(item.name[0].toUpperCase(),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: _getCategoryColor(item.category))),
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, s) => Center(child: Text('Error: $e')),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done')),
            ],
          );
        },
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'breakfast':
        return Colors.orange;
      case 'lunch':
        return Colors.green;
      case 'dinner':
        return Colors.indigo;
      case 'snack':
        return Colors.amber;
      case 'beverage':
        return Colors.brown;
      default:
        return Colors.grey;
    }
  }

  Future<void> _saveMealService() async {
    if (!_formKey.currentState!.validate()) return;
    if (_totalPeople == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter at least one person'),
            backgroundColor: Colors.orange),
      );
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      final dateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final peopleSplit = PeopleSplit(
        officeStaff: int.tryParse(_officeStaffController.text) ?? 0,
        publicSangha: int.tryParse(_publicSanghaController.text) ?? 0,
        publicDharmshala: int.tryParse(_publicDharmshalaController.text) ?? 0,
      );

      if (widget.mealService == null) {
        final existing = await ref
            .read(firestoreServiceProvider)
            .getMealServiceByDateAndType(user.uid, dateTime, _selectedMealType);

        if (existing != null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    '${_selectedMealType.toString().split('.').last} already recorded for ${DateFormat('dd MMM yyyy').format(_selectedDate)}'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          setState(() => _isLoading = false);
          return;
        }

        final mealService = MealService(
          id: '',
          date: dateTime,
          mealType: _selectedMealType,
          numberOfPeople: peopleSplit.total,
          peopleSplit: peopleSplit,
          itemsServed: _selectedItemIds,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          createdAt: DateTime.now(),
        );

        await ref
            .read(firestoreServiceProvider)
            .addMealService(user.uid, mealService);
      } else {
        final updated = widget.mealService!.copyWith(
          date: dateTime,
          mealType: _selectedMealType,
          numberOfPeople: peopleSplit.total,
          peopleSplit: peopleSplit,
          itemsServed: _selectedItemIds,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );

        await ref
            .read(firestoreServiceProvider)
            .updateMealService(user.uid, updated);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.mealService == null
                ? 'Meal service recorded successfully'
                : 'Meal service updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final isEdit = widget.mealService != null;
    final mealItemsAsync = ref.watch(activeMealItemsProvider);

    return Scaffold(
      appBar: AppBar(
          title: Text(isEdit ? 'Edit Meal Service' : 'Add Meal Service')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Meal Type Selection
            Text('Meal Type',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            SegmentedButton<MealType>(
              segments: const [
                ButtonSegment(
                    value: MealType.breakfast,
                    label: Text('Breakfast'),
                    icon: Icon(Icons.wb_sunny)),
                ButtonSegment(
                    value: MealType.lunch,
                    label: Text('Lunch'),
                    icon: Icon(Icons.wb_sunny_outlined)),
                ButtonSegment(
                    value: MealType.dinner,
                    label: Text('Dinner'),
                    icon: Icon(Icons.nightlight)),
              ],
              selected: {_selectedMealType},
              onSelectionChanged: (Set<MealType> selected) {
                setState(() => _selectedMealType = selected.first);
              },
            ),
            const SizedBox(height: 24),

            // Date and Time Selection
            Text('Date & Time',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ListTile(
                    title: const Text('Date'),
                    subtitle: Text(dateFormat.format(_selectedDate),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    leading: const Icon(Icons.calendar_today),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.grey.shade300)),
                    onTap: _selectDate,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ListTile(
                    title: const Text('Time'),
                    subtitle: Text(_selectedTime.format(context),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    leading: const Icon(Icons.access_time),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.grey.shade300)),
                    onTap: _selectTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // People Split Section
            Text('People Served',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildPeopleSplitField(
                        '👔 Office Staff', _officeStaffController, Colors.blue),
                    const SizedBox(height: 12),
                    _buildPeopleSplitField('🏛️ Public in Sangha',
                        _publicSanghaController, Colors.green),
                    const SizedBox(height: 12),
                    _buildPeopleSplitField('🛕 Public in Dharmshala',
                        _publicDharmshalaController, Colors.orange),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total People',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.grey[800])),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                              color: Colors.purple[100],
                              borderRadius: BorderRadius.circular(20)),
                          child: Text('$_totalPeople',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                  color: Colors.purple[700])),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Items Served Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Items Served',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  onPressed: _showItemSelectionDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Select Items'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            mealItemsAsync.when(
              data: (allItems) {
                final selectedItems = allItems
                    .where((item) => _selectedItemIds.contains(item.id))
                    .toList();
                if (selectedItems.isEmpty) {
                  return Card(
                    color: Colors.grey[100],
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(Icons.restaurant_menu,
                              size: 40, color: Colors.grey[400]),
                          const SizedBox(height: 8),
                          Text('No items selected',
                              style: TextStyle(color: Colors.grey[600])),
                          const SizedBox(height: 4),
                          Text('Tap "Select Items" to add',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[500])),
                        ],
                      ),
                    ),
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: selectedItems.map((item) {
                    return Chip(
                      avatar: CircleAvatar(
                        backgroundColor: _getCategoryColor(item.category),
                        child: Text(item.name[0].toUpperCase(),
                            style: const TextStyle(
                                fontSize: 10, color: Colors.white)),
                      ),
                      label: Text(item.name),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () {
                        setState(() => _selectedItemIds.remove(item.id));
                      },
                    );
                  }).toList(),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, s) => Text('Error: $e'),
            ),
            const SizedBox(height: 24),

            // Notes
            Text('Notes (Optional)',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.note),
                  hintText: 'Any additional notes'),
              maxLines: 3,
            ),
            const SizedBox(height: 32),

            // Save Button
            FilledButton.icon(
              onPressed: _isLoading ? null : _saveMealService,
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save),
              label: Text(_isLoading
                  ? 'Saving...'
                  : isEdit
                      ? 'Update Meal Service'
                      : 'Save Meal Service'),
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeopleSplitField(
      String label, TextEditingController controller, Color color) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(label,
              style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        ),
        Expanded(
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.remove_circle_outline, color: color),
                onPressed: () {
                  final current = int.tryParse(controller.text) ?? 0;
                  if (current > 0) {
                    controller.text = (current - 1).toString();
                    setState(() {});
                  }
                },
              ),
              Expanded(
                child: TextFormField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              IconButton(
                icon: Icon(Icons.add_circle_outline, color: color),
                onPressed: () {
                  final current = int.tryParse(controller.text) ?? 0;
                  controller.text = (current + 1).toString();
                  setState(() {});
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
