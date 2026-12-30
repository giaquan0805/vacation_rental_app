import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show StorageException;

import '../../../data/models/apartment_model.dart';
import '../../../data/models/apartment_type_model.dart';
import '../../../data/models/amenity_model.dart';

import '../../../data/services/apartment_service.dart';
import '../../../data/services/apartment_type_service.dart';
import '../../../data/services/amenity_service.dart';
import '../../../data/services/image_storage_service.dart';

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
  final ImageStorageService _imageStorageService = ImageStorageService();
  final ImagePicker _imagePicker = ImagePicker();

  late final String _apartmentId;
  final List<String> _existingImageUrls = [];
  final List<({XFile file, Uint8List bytes})> _newImages = [];
  bool _isPickingImages = false;

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _addressController;
  late final TextEditingController _cityController;
  late final TextEditingController _priceController;
  late final TextEditingController _maxGuestsController;
  late final TextEditingController _bedroomsController;
  late final TextEditingController _bathroomsController;
  late final TextEditingController _areaController;

  List<ApartmentTypeModel> _apartmentTypes = [];
  List<AmenityModel> _amenities = [];

  String? _selectedTypeId;
  Set<String> _selectedAmenityIds = {};

  String _status = 'active';

  bool _isLoadingOptions = true;
  bool _isSaving = false;

  String? _loadError;

  bool get _isEditing => widget.apartment != null;
  bool get _isBusy => _isSaving || _isPickingImages;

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

    _apartmentId = apartment?.id ?? _service.createApartmentId();
    _existingImageUrls.addAll(apartment?.imageUrls ?? const <String>[]);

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

  // Chọn nhiều ảnh từ thư viện; chưa upload ở bước này.
  Future<void> _pickImages() async {
    if (_isBusy) return;

    setState(() {
      _isPickingImages = true;
    });

    try {
      final images = await _imagePicker.pickMultiImage();
      if (!mounted || images.isEmpty) return;

      final selected = <({XFile file, Uint8List bytes})>[];
      var invalidCount = 0;

      for (final image in images) {
        try {
          final length = await image.length();

          if (length <= 0 || length > ImageStorageService.maxFileSize) {
            invalidCount++;
            continue;
          }

          final bytes = await image.readAsBytes();

          if (bytes.isEmpty ||
              bytes.length > ImageStorageService.maxFileSize) {
            invalidCount++;
            continue;
          }

          selected.add((file: image, bytes: bytes));
        } catch (_) {
          invalidCount++;
        }
      }

      if (!mounted) return;

      setState(() {
        _newImages.addAll(selected);
      });

      if (invalidCount > 0) {
        _showError('Đã bỏ qua $invalidCount ảnh không đọc được hoặc vượt 5 MB.');
      }
    } catch (_) {
      _showError('Không thể chọn hình ảnh. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImages = false;
        });
      }
    }
  }

  // Chỉ dọn file do service quản lý và thuộc đúng căn hộ này.
  // Trả về số file chưa xác nhận được đã xóa.
  Future<int> _deleteManagedImages(Iterable<String> urls) async {
    var failedCount = 0;

    for (final url in urls.toSet()) {
      if (!_imageStorageService.isManagedImageUrl(
        imageUrl: url,
        apartmentId: _apartmentId,
      )) {
        continue;
      }

      try {
        final deleted = await _imageStorageService.deleteImage(
          imageUrl: url,
          apartmentId: _apartmentId,
        );

        if (!deleted) failedCount++;
      } catch (_) {
        failedCount++;
      }
    }

    return failedCount;
  }

  // Nếu đã gửi yêu cầu ghi Firestore, kiểm tra dữ liệu trên máy chủ
  // trước khi xóa ảnh mới. Không xóa ảnh vẫn đang được tham chiếu.
  Future<String> _rollbackUploadedImages(
    List<String> uploadedUrls, {
    required bool firestoreWriteStarted,
  }) async {
    if (uploadedUrls.isEmpty) return '';

    final referenced = <String>{};

    if (firestoreWriteStarted) {
      try {
        final serverUrls =
            await _service.readImageUrlsFromServer(_apartmentId);
        if (serverUrls != null) {
          referenced.addAll(serverUrls);
        }
      } catch (_) {
        return ' Chưa xác minh được dữ liệu Firestore; ảnh mới được giữ lại '
            'để tránh mất ảnh. Vui lòng kiểm tra lại danh sách căn hộ.';
      }
    }

    final unusedUrls = uploadedUrls.where(
      (url) => !referenced.contains(url),
    );

    final failedCount = await _deleteManagedImages(unusedUrls);

    final someReferenced = uploadedUrls.any(referenced.contains);

    final notes = <String>[
      if (someReferenced)
        'Một số ảnh mới đã có trong Firestore. Hãy kiểm tra lại căn hộ.',
      if (failedCount > 0)
        'Chưa xác nhận xóa được $failedCount ảnh không được sử dụng.',
    ];

    return notes.isEmpty ? '' : ' ${notes.join(' ')}';
  }

  // Hiển thị lỗi theo loại dịch vụ.
  String _saveErrorMessage(Object error) {
    if (error is FirebaseException) {
      return 'Không thể lưu căn hộ: ${error.code}';
    }
    if (error is StorageException) {
      return 'Không thể xử lý ảnh: ${error.message}';
    }
    if (error is StateError) {
      return error.message;
    }
    if (error is ArgumentError) {
      return error.message.toString();
    }
    return 'Đã xảy ra lỗi. Vui lòng thử lại.';
  }

  // Lưu căn hộ: upload trước, ghi Firestore, rồi dọn ảnh cũ.
  Future<void> _save() async {
    if (_isBusy || !_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedTypeId == null) return;

    setState(() {
      _isSaving = true;
    });

    final uploadedUrls = <String>[];
    var firestoreWriteStarted = false;

    try {
      // Upload từng ảnh mới.
      for (final image in _newImages) {
        final url = await _imageStorageService.uploadImage(
          image: image.file,
          apartmentId: _apartmentId,
        );
        uploadedUrls.add(url);
      }

      final apartment = ApartmentModel(
        id: _apartmentId,
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        address: _addressController.text.trim(),
        city: _cityController.text.trim(),

        apartmentTypeId: _selectedTypeId!,
        amenityIds: _selectedAmenityIds.toList(),

        imageUrls: [..._existingImageUrls, ...uploadedUrls],

        pricePerNight: int.parse(_priceController.text.trim()),
        maxGuests: int.parse(_maxGuestsController.text.trim()),
        bedrooms: int.parse(_bedroomsController.text.trim()),
        bathrooms: int.parse(_bathroomsController.text.trim()),

        area: double.parse(_areaController.text.trim().replaceAll(',', '.')),

        status: _status,
      );

      firestoreWriteStarted = true;

      if (_isEditing) {
        await _service.updateApartment(
          apartment,
          expectedImageUrls: widget.apartment!.imageUrls,
        );
      } else {
        await _service.addApartment(apartment);
      }
    } catch (error) {
      // Chỉ xử lý rollback khi chưa xác nhận lưu thành công.
      final warning = await _rollbackUploadedImages(
        uploadedUrls,
        firestoreWriteStarted: firestoreWriteStarted,
      );
      _showError('${_saveErrorMessage(error)}$warning');

      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
      return;
    }

    // Firestore đã lưu thành công. Không rollback ảnh mới từ đây.
    // Ảnh cũ chỉ được dọn sau khi URL đã bỏ khỏi Firestore.
    final removedUrls = (widget.apartment?.imageUrls ?? const <String>[])
        .where((url) => !_existingImageUrls.contains(url));

    final failedCount = await _deleteManagedImages(removedUrls);

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (failedCount > 0) {
      _showError(
        'Đã lưu căn hộ nhưng chưa xác nhận xóa được $failedCount ảnh cũ.',
      );
    }

    Navigator.pop(context, true);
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

  // Khung hình xem trước có nút loại bỏ.
  Widget _imageTile({
    required Widget preview,
    required VoidCallback onRemove,
  }) {
    final colors = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: colors.surfaceContainerHighest,
            child: preview,
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton.filledTonal(
              tooltip: 'Loại bỏ ảnh',
              onPressed: _isBusy ? null : onRemove,
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageError() {
    return const Center(
      child: Icon(Icons.broken_image_outlined, size: 36),
    );
  }

  // Hiển thị ảnh cũ và ảnh vừa chọn trước khi lưu.
  Widget _buildImages() {
    final count = _existingImageUrls.length + _newImages.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (count == 0)
          const Text('Chưa có hình ảnh.'),
        if (count > 0)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: count,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 4 / 3,
            ),
            itemBuilder: (context, index) {
              if (index < _existingImageUrls.length) {
                return _imageTile(
                  preview: Image.network(
                    _existingImageUrls[index],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        _imageError(),
                  ),
                  onRemove: () {
                    setState(() {
                      _existingImageUrls.removeAt(index);
                    });
                  },
                );
              }

              final newIndex = index - _existingImageUrls.length;
              final image = _newImages[newIndex];

              return _imageTile(
                preview: Image.memory(
                  image.bytes,
                  fit: BoxFit.cover,
                  cacheWidth: 480,
                  errorBuilder: (context, error, stackTrace) =>
                      _imageError(),
                ),
                onRemove: () {
                  setState(() {
                    _newImages.removeAt(newIndex);
                  });
                },
              );
            },
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _isBusy ? null : _pickImages,
          icon: _isPickingImages
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_photo_alternate_outlined),
          label: Text(_isPickingImages ? 'Đang chọn ảnh...' : 'Thêm ảnh'),
        ),
        const SizedBox(height: 8),
        Text(
          'JPEG, PNG, WebP · Tối đa 5 MB mỗi ảnh',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
      ],
    );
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
        enabled: !_isBusy,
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

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isBusy,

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

              onChanged: _isBusy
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

                  onSelected: _isBusy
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

            _buildImages(),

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

              onChanged: _isBusy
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
              onPressed: _isBusy || _apartmentTypes.isEmpty ? null : _save,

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
