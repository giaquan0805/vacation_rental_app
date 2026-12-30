import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../data/models/apartment_model.dart';
import '../../../data/models/apartment_type_model.dart';
import '../../../data/models/amenity_model.dart';

import '../../../data/services/apartment_service.dart';
import '../../../data/services/apartment_type_service.dart';
import '../../../data/services/amenity_service.dart';

class ApartmentFormScreen extends StatefulWidget {
  final ApartmentModel? apartment;

  const ApartmentFormScreen({super.key, this.apartment});

  @override
  State<ApartmentFormScreen> createState() => _ApartmentFormScreenState();
}

class _ApartmentFormScreenState extends State<ApartmentFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final ApartmentService _service = ApartmentService();
  final ApartmentTypeService _typeService = ApartmentTypeService();
  final AmenityService _amenityService = AmenityService();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _addressController;
  late final TextEditingController _cityController;
  late final TextEditingController _priceController;
  late final TextEditingController _maxGuestsController;
  late final TextEditingController _bedroomsController;
  late final TextEditingController _bathroomsController;
  late final TextEditingController _areaController;
  late final TextEditingController _imageUrlsController;

  List<ApartmentTypeModel> _apartmentTypes = [];
  List<AmenityModel> _amenities = [];

  String? _selectedTypeId;
  Set<String> _selectedAmenityIds = {};

  String _status = 'active';

  bool _isLoadingOptions = true;
  bool _isSaving = false;

  String? _loadError;

  bool get _isEditing => widget.apartment != null;

  @override
  void initState() {
    super.initState();

    final apartment = widget.apartment;

    _nameController = TextEditingController(text: apartment?.name ?? '');

    _descriptionController = TextEditingController(
      text: apartment?.description ?? '',
    );

    _addressController = TextEditingController(text: apartment?.address ?? '');

    _cityController = TextEditingController(text: apartment?.city ?? '');

    _priceController = TextEditingController(
      text: apartment?.pricePerNight.toString() ?? '',
    );

    _maxGuestsController = TextEditingController(
      text: apartment?.maxGuests.toString() ?? '',
    );

    _bedroomsController = TextEditingController(
      text: apartment?.bedrooms.toString() ?? '',
    );

    _bathroomsController = TextEditingController(
      text: apartment?.bathrooms.toString() ?? '',
    );

    _areaController = TextEditingController(
      text: apartment?.area.toString() ?? '',
    );

    _imageUrlsController = TextEditingController(
      text: apartment?.imageUrls.join('\n') ?? '',
    );

    _selectedTypeId = apartment?.apartmentTypeId;

    _selectedAmenityIds = apartment?.amenityIds.toSet() ?? <String>{};

    _status = apartment?.status ?? 'active';

    _loadOptions();
  }

  // Tải danh sách loại căn hộ và tiện nghi
  Future<void> _loadOptions() async {
    setState(() {
      _isLoadingOptions = true;
      _loadError = null;
    });

    try {
      final types = await _typeService.getApartmentTypes();
      final amenities = await _amenityService.getAmenities();

      if (!mounted) return;

      setState(() {
        _apartmentTypes = types;
        _amenities = amenities;

        if (!_apartmentTypes.any((type) => type.id == _selectedTypeId)) {
          _selectedTypeId = null;
        }

        _isLoadingOptions = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadError = 'Không thể tải loại căn hộ và tiện nghi.';
        _isLoadingOptions = false;
      });
    }
  }

  // Chuyển nội dung URL thành danh sách
  List<String> _parseImageUrls(String value) {
    return value
        .split('\n')
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .toList();
  }

  // Lưu căn hộ
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedTypeId == null) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final apartment = ApartmentModel(
        id: widget.apartment?.id ?? '',
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        address: _addressController.text.trim(),
        city: _cityController.text.trim(),

        apartmentTypeId: _selectedTypeId!,
        amenityIds: _selectedAmenityIds.toList(),

        imageUrls: _parseImageUrls(_imageUrlsController.text),

        pricePerNight: int.parse(_priceController.text.trim()),
        maxGuests: int.parse(_maxGuestsController.text.trim()),
        bedrooms: int.parse(_bedroomsController.text.trim()),
        bathrooms: int.parse(_bathroomsController.text.trim()),

        area: double.parse(_areaController.text.trim().replaceAll(',', '.')),

        status: _status,
      );

      if (_isEditing) {
        await _service.updateApartment(apartment);
      } else {
        await _service.addApartment(apartment);
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } on FirebaseException catch (e) {
      _showError('Không thể lưu căn hộ: ${e.code}');
    } on StateError catch (e) {
      _showError(e.message);
    } on ArgumentError catch (e) {
      _showError(e.message.toString());
    } catch (e) {
      _showError('Đã xảy ra lỗi. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Hiển thị lỗi
  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  // Validation trường bắt buộc
  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập thông tin';
    }

    return null;
  }

  // Validation số nguyên
  String? _validateInteger(String? value, {int min = 1}) {
    final number = int.tryParse(value?.trim() ?? '');

    if (number == null || number < min) {
      return 'Vui lòng nhập số nguyên từ $min trở lên';
    }

    return null;
  }

  // Validation diện tích
  String? _validateArea(String? value) {
    final number = double.tryParse((value ?? '').trim().replaceAll(',', '.'));

    if (number == null || !number.isFinite || number <= 0) {
      return 'Diện tích phải lớn hơn 0';
    }

    return null;
  }

  // Validation URL hình ảnh
  String? _validateImageUrls(String? value) {
    final urls = _parseImageUrls(value ?? '');

    for (final url in urls) {
      final uri = Uri.tryParse(url);

      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        return 'Vui lòng nhập URL HTTPS hợp lệ';
      }
    }

    return null;
  }

  // Widget ô nhập liệu dùng chung trong Form
  Widget _input({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int maxLines = 1,
    int? maxLength,
    String? hintText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),

      child: TextFormField(
        controller: controller,
        enabled: !_isSaving,
        keyboardType: keyboardType,
        validator: validator,
        maxLines: maxLines,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          hintText: hintText,
          alignLabelWithHint: maxLines > 1,
        ),
      ),
    );
  }

  // Tiêu đề từng nhóm thông tin
  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),

      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _priceController.dispose();
    _maxGuestsController.dispose();
    _bedroomsController.dispose();
    _bathroomsController.dispose();
    _areaController.dispose();
    _imageUrlsController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving,

      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Chỉnh sửa căn hộ' : 'Thêm căn hộ'),
        ),

        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    // Đang tải dữ liệu danh mục
    if (_isLoadingOptions) {
      return const Center(child: CircularProgressIndicator());
    }

    // Lỗi tải dữ liệu danh mục
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_loadError!),

            const SizedBox(height: 16),

            FilledButton(onPressed: _loadOptions, child: const Text('Thử lại')),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),

      child: Form(
        key: _formKey,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // THÔNG TIN CƠ BẢN
            _sectionTitle('Thông tin cơ bản'),

            _input(
              controller: _nameController,
              label: 'Tên căn hộ',
              validator: _required,
              maxLength: 100,
            ),

            _input(
              controller: _descriptionController,
              label: 'Mô tả',
              maxLines: 4,
            ),

            _input(
              controller: _addressController,
              label: 'Địa chỉ',
              validator: _required,
            ),

            _input(
              controller: _cityController,
              label: 'Tỉnh/thành phố',
              validator: _required,
            ),

            // CHỌN LOẠI CĂN HỘ
            DropdownButtonFormField<String>(
              initialValue: _selectedTypeId,
              isExpanded: true,

              decoration: const InputDecoration(labelText: 'Loại căn hộ'),

              items: _apartmentTypes.map((type) {
                return DropdownMenuItem<String>(
                  value: type.id,
                  child: Text(type.name),
                );
              }).toList(),

              onChanged: _isSaving
                  ? null
                  : (value) {
                      setState(() {
                        _selectedTypeId = value;
                      });
                    },

              validator: (value) {
                if (value == null) {
                  return 'Vui lòng chọn loại căn hộ';
                }

                return null;
              },
            ),

            if (_apartmentTypes.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Chưa có loại căn hộ. Vui lòng tạo loại căn hộ trước.',
                ),
              ),

            const SizedBox(height: 24),

            // THÔNG TIN LƯU TRÚ
            _sectionTitle('Thông tin lưu trú'),

            _input(
              controller: _priceController,
              label: 'Giá thuê mỗi đêm (VNĐ)',
              keyboardType: TextInputType.number,
              validator: (value) => _validateInteger(value),
            ),

            _input(
              controller: _maxGuestsController,
              label: 'Số khách tối đa',
              keyboardType: TextInputType.number,
              validator: (value) => _validateInteger(value),
            ),

            _input(
              controller: _bedroomsController,
              label: 'Số phòng ngủ',
              keyboardType: TextInputType.number,
              validator: (value) => _validateInteger(value, min: 0),
            ),

            _input(
              controller: _bathroomsController,
              label: 'Số phòng tắm',
              keyboardType: TextInputType.number,
              validator: (value) => _validateInteger(value),
            ),

            _input(
              controller: _areaController,
              label: 'Diện tích (m²)',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: _validateArea,
            ),

            const SizedBox(height: 8),

            // CHỌN TIỆN NGHI
            _sectionTitle('Tiện nghi'),

            if (_amenities.isEmpty) const Text('Chưa có tiện nghi nào.'),

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: _amenities.map((amenity) {
                return FilterChip(
                  label: Text(amenity.name),

                  selected: _selectedAmenityIds.contains(amenity.id),

                  onSelected: _isSaving
                      ? null
                      : (selected) {
                          setState(() {
                            if (selected) {
                              _selectedAmenityIds.add(amenity.id);
                            } else {
                              _selectedAmenityIds.remove(amenity.id);
                            }
                          });
                        },
                );
              }).toList(),
            ),

            const SizedBox(height: 24),

            // HÌNH ẢNH
            _sectionTitle('Hình ảnh'),

            _input(
              controller: _imageUrlsController,
              label: 'URL hình ảnh',
              hintText: 'Mỗi dòng một URL HTTPS',
              keyboardType: TextInputType.multiline,
              maxLines: 4,
              validator: _validateImageUrls,
            ),

            // TRẠNG THÁI
            _sectionTitle('Trạng thái'),

            DropdownButtonFormField<String>(
              initialValue: _status,

              decoration: const InputDecoration(
                labelText: 'Trạng thái hoạt động',
              ),

              items: const [
                DropdownMenuItem(
                  value: 'active',
                  child: Text('Đang hoạt động'),
                ),

                DropdownMenuItem(
                  value: 'inactive',
                  child: Text('Ngừng hoạt động'),
                ),

                DropdownMenuItem(
                  value: 'maintenance',
                  child: Text('Đang bảo trì'),
                ),
              ],

              onChanged: _isSaving
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() {
                        _status = value;
                      });
                    },
            ),

            const SizedBox(height: 32),

            // NÚT LƯU
            FilledButton(
              onPressed: _isSaving || _apartmentTypes.isEmpty ? null : _save,

              child: _isSaving
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Lưu'),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
