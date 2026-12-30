import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../data/models/apartment_type_model.dart';
import '../../../data/services/apartment_type_service.dart';

class ApartmentTypeFormScreen extends StatefulWidget {
  final ApartmentTypeModel? apartmentType;

  const ApartmentTypeFormScreen({super.key, this.apartmentType});

  @override
  State<ApartmentTypeFormScreen> createState() =>
      _ApartmentTypeFormScreenState();
}

class _ApartmentTypeFormScreenState extends State<ApartmentTypeFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final ApartmentTypeService _service = ApartmentTypeService();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  bool _isLoading = false;

  // Kiểm tra đang thêm mới hay chỉnh sửa
  bool get _isEditing => widget.apartmentType != null;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.apartmentType?.name ?? '',
    );

    _descriptionController = TextEditingController(
      text: widget.apartmentType?.description ?? '',
    );
  }

  // Lưu thông tin
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      if (_isEditing) {
        await _service.updateApartmentType(
          id: widget.apartmentType!.id,
          name: _nameController.text,
          description: _descriptionController.text,
        );
      } else {
        await _service.addApartmentType(
          name: _nameController.text,
          description: _descriptionController.text,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } on FirebaseException catch (e) {
      _showError('Không thể lưu dữ liệu: ${e.code}');
    } catch (e) {
      _showError('Đã xảy ra lỗi. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isLoading,

      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isEditing ? 'Chỉnh sửa loại căn hộ' : 'Thêm loại căn hộ',
          ),
        ),

        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: Form(
              key: _formKey,

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.apartment_outlined,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),

                  const SizedBox(height: 24),

                  TextFormField(
                    controller: _nameController,
                    enabled: !_isLoading,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Tên loại căn hộ',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Vui lòng nhập tên loại căn hộ';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _descriptionController,
                    enabled: !_isLoading,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      labelText: 'Mô tả',
                      alignLabelWithHint: true,
                    ),
                  ),

                  const SizedBox(height: 24),

                  FilledButton(
                    onPressed: _isLoading ? null : _save,
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Lưu'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
