import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../data/models/apartment_type_model.dart';
import '../../../data/services/apartment_type_service.dart';
import 'apartment_type_form_screen.dart';

class ApartmentTypeManagementScreen extends StatefulWidget {
  const ApartmentTypeManagementScreen({super.key});

  @override
  State<ApartmentTypeManagementScreen> createState() =>
      _ApartmentTypeManagementScreenState();
}

class _ApartmentTypeManagementScreenState
    extends State<ApartmentTypeManagementScreen> {
  final ApartmentTypeService _service = ApartmentTypeService();

  late Stream<List<ApartmentTypeModel>> _apartmentTypesStream;

  @override
  void initState() {
    super.initState();

    _apartmentTypesStream = _service.watchApartmentTypes();
  }

  // Mở Form thêm hoặc chỉnh sửa
  Future<void> _openForm([ApartmentTypeModel? apartmentType]) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ApartmentTypeFormScreen(apartmentType: apartmentType),
      ),
    );

    if (!mounted || result != true) return;

    _showMessage(
      apartmentType == null
          ? 'Thêm loại căn hộ thành công.'
          : 'Cập nhật loại căn hộ thành công.',
    );
  }

  // Xóa loại căn hộ
  Future<void> _deleteApartmentType(ApartmentTypeModel apartmentType) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),

        content: Text(
          'Bạn có chắc chắn muốn xóa loại căn hộ '
          '"${apartmentType.name}" không?',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),

          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    try {
      await _service.deleteApartmentType(apartmentType.id);

      _showMessage('Xóa loại căn hộ thành công.');
    } on FirebaseException catch (e) {
      _showMessage('Không thể xóa loại căn hộ: ${e.code}', isError: true);
    } on StateError catch (e) {
      _showMessage(e.message, isError: true);
    } catch (e) {
      _showMessage('Đã xảy ra lỗi. Vui lòng thử lại.', isError: true);
    }
  }

  // Hiển thị thông báo
  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý loại căn hộ')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Thêm mới'),
      ),

      body: StreamBuilder<List<ApartmentTypeModel>>(
        stream: _apartmentTypesStream,

        builder: (context, snapshot) {
          // Đang tải dữ liệu
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // Xảy ra lỗi
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Không thể tải danh sách loại căn hộ.'),

                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: () {
                      setState(() {
                        _apartmentTypesStream = _service.watchApartmentTypes();
                      });
                    },
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }

          final apartmentTypes = snapshot.data ?? [];

          // Danh sách rỗng
          if (apartmentTypes.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.apartment_outlined, size: 64),
                  SizedBox(height: 16),
                  Text('Chưa có loại căn hộ nào.'),
                ],
              ),
            );
          }

          // Hiển thị danh sách
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: apartmentTypes.length,

            itemBuilder: (context, index) {
              final apartmentType = apartmentTypes[index];

              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.apartment_outlined),
                  ),

                  title: Text(apartmentType.name),

                  subtitle: apartmentType.description.isEmpty
                      ? null
                      : Text(
                          apartmentType.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        _openForm(apartmentType);
                      } else if (value == 'delete') {
                        _deleteApartmentType(apartmentType);
                      }
                    },

                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),

                      PopupMenuItem(value: 'delete', child: Text('Xóa')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
