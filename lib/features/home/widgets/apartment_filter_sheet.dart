import 'package:material_ui/material_ui.dart';

import '../../../data/models/apartment_model.dart';
import '../../../data/models/apartment_type_model.dart';
import '../../../data/services/apartment_type_service.dart';

// Lưu các điều kiện lọc
class ApartmentFilter {
  final String? typeId;
  final int? minPrice;
  final int? maxPrice;
  final int? minGuests;

  const ApartmentFilter({
    this.typeId,
    this.minPrice,
    this.maxPrice,
    this.minGuests,
  });

  bool get isActive =>
      typeId != null ||
      minPrice != null ||
      maxPrice != null ||
      minGuests != null;

  // Kiểm tra căn hộ có phù hợp với bộ lọc không
  bool matches(ApartmentModel apartment) {
    if (typeId != null && apartment.apartmentTypeId != typeId) {
      return false;
    }

    if (minPrice != null && apartment.pricePerNight < minPrice!) {
      return false;
    }

    if (maxPrice != null && apartment.pricePerNight > maxPrice!) {
      return false;
    }

    if (minGuests != null && apartment.maxGuests < minGuests!) {
      return false;
    }

    return true;
  }
}

class ApartmentFilterSheet extends StatefulWidget {
  final ApartmentFilter initialFilter;

  const ApartmentFilterSheet({super.key, required this.initialFilter});

  @override
  State<ApartmentFilterSheet> createState() => _ApartmentFilterSheetState();
}

class _ApartmentFilterSheetState extends State<ApartmentFilterSheet> {
  final _formKey = GlobalKey<FormState>();

  final ApartmentTypeService _typeService = ApartmentTypeService();

  late Future<List<ApartmentTypeModel>> _typesFuture;

  late final TextEditingController _minPriceController;
  late final TextEditingController _maxPriceController;
  late final TextEditingController _guestsController;

  String? _selectedTypeId;

  @override
  void initState() {
    super.initState();

    final filter = widget.initialFilter;

    _selectedTypeId = filter.typeId;

    _minPriceController = TextEditingController(
      text: filter.minPrice?.toString() ?? '',
    );

    _maxPriceController = TextEditingController(
      text: filter.maxPrice?.toString() ?? '',
    );

    _guestsController = TextEditingController(
      text: filter.minGuests?.toString() ?? '',
    );

    _typesFuture = _typeService.getApartmentTypes();
  }

  // Chuyển giá trị nhập thành số nguyên
  int? _parseNumber(String value) {
    return int.tryParse(value.trim());
  }

  // Kiểm tra dữ liệu số, cho phép bỏ trống
  String? _validateNumber(String? value, {int min = 0}) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final number = int.tryParse(value.trim());

    if (number == null || number < min) {
      return 'Vui lòng nhập số từ $min trở lên';
    }

    return null;
  }

  // Áp dụng bộ lọc
  void _applyFilters(List<ApartmentTypeModel> types) {
    if (!_formKey.currentState!.validate()) return;

    final validType = types.any((type) => type.id == _selectedTypeId);

    Navigator.pop(
      context,
      ApartmentFilter(
        typeId: validType ? _selectedTypeId : null,
        minPrice: _parseNumber(_minPriceController.text),
        maxPrice: _parseNumber(_maxPriceController.text),
        minGuests: _parseNumber(_guestsController.text),
      ),
    );
  }

  // Xóa tất cả điều kiện lọc
  void _resetFilters() {
    Navigator.pop(context, const ApartmentFilter());
  }

  @override
  void dispose() {
    _minPriceController.dispose();
    _maxPriceController.dispose();
    _guestsController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),

        child: FutureBuilder<List<ApartmentTypeModel>>(
          future: _typesFuture,

          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (snapshot.hasError) {
              return Column(
                children: [
                  const Text('Không thể tải loại căn hộ.'),

                  TextButton(
                    onPressed: () {
                      setState(() {
                        _typesFuture = _typeService.getApartmentTypes();
                      });
                    },

                    child: const Text('Thử lại'),
                  ),
                ],
              );
            }

            final types = snapshot.data ?? [];

            final selectedType = types.any((type) => type.id == _selectedTypeId)
                ? _selectedTypeId!
                : '';

            return Form(
              key: _formKey,

              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  Text(
                    'Bộ lọc căn hộ',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),

                  const SizedBox(height: 24),

                  // Lọc loại căn hộ
                  DropdownButtonFormField<String>(
                    initialValue: selectedType,
                    isExpanded: true,

                    decoration: const InputDecoration(
                      labelText: 'Loại căn hộ',
                      border: OutlineInputBorder(),
                    ),

                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Tất cả loại căn hộ'),
                      ),

                      ...types.map(
                        (type) => DropdownMenuItem(
                          value: type.id,
                          child: Text(type.name),
                        ),
                      ),
                    ],

                    onChanged: (value) {
                      setState(() {
                        _selectedTypeId = value == '' ? null : value;
                      });
                    },
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'Giá thuê mỗi đêm (VNĐ)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),

                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _minPriceController,
                    keyboardType: TextInputType.number,

                    decoration: const InputDecoration(
                      labelText: 'Giá tối thiểu',
                      border: OutlineInputBorder(),
                    ),

                    validator: _validateNumber,
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _maxPriceController,
                    keyboardType: TextInputType.number,

                    decoration: const InputDecoration(
                      labelText: 'Giá tối đa',
                      border: OutlineInputBorder(),
                    ),

                    validator: (value) {
                      final error = _validateNumber(value);

                      if (error != null) return error;

                      final minPrice = _parseNumber(_minPriceController.text);

                      final maxPrice = _parseNumber(value ?? '');

                      if (minPrice != null &&
                          maxPrice != null &&
                          maxPrice < minPrice) {
                        return 'Giá tối đa phải >= giá tối thiểu';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Lọc theo sức chứa
                  TextFormField(
                    controller: _guestsController,
                    keyboardType: TextInputType.number,

                    decoration: const InputDecoration(
                      labelText: 'Số khách',
                      prefixIcon: Icon(Icons.people_outline),
                      border: OutlineInputBorder(),
                    ),

                    validator: (value) => _validateNumber(value, min: 1),
                  ),

                  const SizedBox(height: 24),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _resetFilters,
                          child: const Text('Đặt lại'),
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: FilledButton(
                          onPressed: () => _applyFilters(types),
                          child: const Text('Áp dụng'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
