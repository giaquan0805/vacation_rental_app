import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../data/models/amenity_model.dart';
import '../../../data/services/amenity_service.dart';

class AmenityFormScreen extends StatefulWidget {
  final AmenityModel? amenity;

  const AmenityFormScreen({super.key, this.amenity});

  @override
  State<AmenityFormScreen> createState() => _AmenityFormScreenState();
}

class _AmenityFormScreenState extends State<AmenityFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final AmenityService _service = AmenityService();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  bool _isLoading = false;

  bool get _isEditing => widget.amenity != null;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.amenity?.name ?? '');

    _descriptionController = TextEditingController(
      text: widget.amenity?.description ?? '',
    );
  }

  // Lưu thông tin tiện nghi
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      if (_isEditing) {
        await _service.updateAmenity(
          id: widget.amenity!.id,
          name: _nameController.text,
          description: _descriptionController.text,
        );
      } else {
        await _service.addAmenity(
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
          title: Text(_isEditing ? 'Chỉnh sửa tiện nghi' : 'Thêm tiện nghi'),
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
                    Icons.room_service_outlined,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),

                  const SizedBox(height: 24),

                  TextFormField(
                    controller: _nameController,
                    enabled: !_isLoading,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Tên tiện nghi',
                      prefixIcon: Icon(Icons.room_service_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Vui lòng nhập tên tiện nghi';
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
