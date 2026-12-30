import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../data/models/amenity_model.dart';
import '../../../data/services/amenity_service.dart';
import 'amenity_form_screen.dart';

class AmenityManagementScreen extends StatefulWidget {
  const AmenityManagementScreen({super.key});

  @override
  State<AmenityManagementScreen> createState() =>
      _AmenityManagementScreenState();
}

class _AmenityManagementScreenState extends State<AmenityManagementScreen> {
  final AmenityService _service = AmenityService();

  late Stream<List<AmenityModel>> _amenitiesStream;

  @override
  void initState() {
    super.initState();

    _amenitiesStream = _service.watchAmenities();
  }

  // Mở Form thêm hoặc chỉnh sửa
  Future<void> _openForm([AmenityModel? amenity]) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => AmenityFormScreen(amenity: amenity),
      ),
    );

    if (!mounted || result != true) return;

    _showMessage(
      amenity == null
          ? 'Thêm tiện nghi thành công.'
          : 'Cập nhật tiện nghi thành công.',
    );
  }

  // Xóa tiện nghi
  Future<void> _deleteAmenity(AmenityModel amenity) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),

        content: Text(
          'Bạn có chắc chắn muốn xóa tiện nghi '
          '"${amenity.name}" không?',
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
      await _service.deleteAmenity(amenity.id);

      _showMessage('Xóa tiện nghi thành công.');
    } on FirebaseException catch (e) {
      _showMessage('Không thể xóa tiện nghi: ${e.code}', isError: true);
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
      appBar: AppBar(title: const Text('Quản lý tiện nghi')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Thêm mới'),
      ),

      body: StreamBuilder<List<AmenityModel>>(
        stream: _amenitiesStream,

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
                  const Text('Không thể tải danh sách tiện nghi.'),

                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: () {
                      setState(() {
                        _amenitiesStream = _service.watchAmenities();
                      });
                    },
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }

          final amenities = snapshot.data ?? [];

          // Danh sách rỗng
          if (amenities.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.room_service_outlined, size: 64),
                  SizedBox(height: 16),
                  Text('Chưa có tiện nghi nào.'),
                ],
              ),
            );
          }

          // Hiển thị danh sách
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: amenities.length,

            itemBuilder: (context, index) {
              final amenity = amenities[index];

              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.room_service_outlined),
                  ),

                  title: Text(amenity.name),

                  subtitle: amenity.description.isEmpty
                      ? null
                      : Text(
                          amenity.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        _openForm(amenity);
                      } else if (value == 'delete') {
                        _deleteAmenity(amenity);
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
