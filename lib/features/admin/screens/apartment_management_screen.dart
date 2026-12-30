import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/models/apartment_model.dart';
import '../../../data/services/apartment_service.dart';

import 'apartment_form_screen.dart';

class ApartmentManagementScreen extends StatefulWidget {
  const ApartmentManagementScreen({super.key});

  @override
  State<ApartmentManagementScreen> createState() =>
      _ApartmentManagementScreenState();
}

class _ApartmentManagementScreenState extends State<ApartmentManagementScreen> {
  final ApartmentService _service = ApartmentService();

  late Stream<List<ApartmentModel>> _apartmentsStream;

  String _searchKeyword = '';
  String _selectedStatus = 'all';

  @override
  void initState() {
    super.initState();

    _apartmentsStream = _service.watchApartments();
  }

  // Mở Form thêm hoặc chỉnh sửa
  Future<void> _openForm([ApartmentModel? apartment]) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ApartmentFormScreen(apartment: apartment),
      ),
    );

    if (!mounted || result != true) return;

    _showMessage(
      apartment == null
          ? 'Thêm căn hộ thành công.'
          : 'Cập nhật căn hộ thành công.',
    );
  }

  // Xóa căn hộ
  Future<void> _deleteApartment(ApartmentModel apartment) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),

        content: Text(
          'Bạn có chắc chắn muốn xóa căn hộ '
          '"${apartment.name}" không?',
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
      final failedCount = await _service.deleteApartment(apartment.id);

      if (failedCount == 0) {
        _showMessage('Xóa căn hộ thành công.');
      } else {
        _showMessage(
          'Đã xóa căn hộ nhưng chưa xác nhận xóa được '
          '$failedCount hình ảnh.',
          isError: true,
        );
      }
    } on FirebaseException catch (e) {
      _showMessage('Không thể xóa căn hộ: ${e.code}', isError: true);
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

  // Định dạng giá thuê
  String _formatPrice(int price) {
    return price.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );
  }

  // Tên trạng thái
  String _statusLabel(String status) {
    switch (status) {
      case 'active':
        return 'Đang hoạt động';

      case 'inactive':
        return 'Ngừng hoạt động';

      case 'maintenance':
        return 'Đang bảo trì';

      default:
        return 'Không xác định';
    }
  }

  // Màu sắc trạng thái
  Color _statusColor(String status) {
    switch (status) {
      case 'active':
        return AppColors.success;

      case 'maintenance':
        return AppColors.warning;

      default:
        return AppColors.textSecondary;
    }
  }

  // Lọc danh sách căn hộ
  List<ApartmentModel> _filterApartments(List<ApartmentModel> apartments) {
    final keyword = _searchKeyword.trim().toLowerCase();

    return apartments.where((apartment) {
      final matchesKeyword =
          apartment.name.toLowerCase().contains(keyword) ||
          apartment.city.toLowerCase().contains(keyword) ||
          apartment.address.toLowerCase().contains(keyword);

      final matchesStatus =
          _selectedStatus == 'all' || apartment.status == _selectedStatus;

      return matchesKeyword && matchesStatus;
    }).toList();
  }

  // Hình ảnh mặc định
  Widget _placeholderImage() {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,

      child: const Center(child: Icon(Icons.apartment_outlined, size: 32)),
    );
  }

  // Hiển thị hình ảnh căn hộ
  Widget _buildImage(ApartmentModel apartment) {
    return SizedBox(
      width: 88,
      height: 88,

      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),

        child: apartment.imageUrls.isEmpty
            ? _placeholderImage()
            : Image.network(
                apartment.imageUrls.first,
                fit: BoxFit.cover,

                errorBuilder: (context, error, stackTrace) {
                  return _placeholderImage();
                },

                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) {
                    return child;
                  }

                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                },
              ),
      ),
    );
  }

  // Hiển thị một căn hộ
  Widget _buildApartmentCard(ApartmentModel apartment) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildImage(apartment),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    apartment.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),

                  const SizedBox(height: 4),

                  Text(
                    apartment.city,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    '${_formatPrice(apartment.pricePerNight)} ₫/đêm',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    _statusLabel(apartment.status),
                    style: TextStyle(
                      color: _statusColor(apartment.status),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  _openForm(apartment);
                } else if (value == 'delete') {
                  _deleteApartment(apartment);
                }
              },

              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),

                PopupMenuItem(value: 'delete', child: Text('Xóa')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý căn hộ')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Thêm mới'),
      ),

      body: SafeArea(
        child: Column(
          children: [
            // Tìm kiếm căn hộ
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),

              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Tìm theo tên hoặc địa điểm',
                  prefixIcon: Icon(Icons.search),
                ),

                onChanged: (value) {
                  setState(() {
                    _searchKeyword = value;
                  });
                },
              ),
            ),

            // Lọc trạng thái
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),

              child: DropdownButtonFormField<String>(
                initialValue: _selectedStatus,

                decoration: const InputDecoration(labelText: 'Trạng thái'),

                items: const [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text('Tất cả trạng thái'),
                  ),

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

                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _selectedStatus = value;
                  });
                },
              ),
            ),

            // Danh sách căn hộ
            Expanded(
              child: StreamBuilder<List<ApartmentModel>>(
                stream: _apartmentsStream,

                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Không thể tải danh sách căn hộ.'),

                          TextButton(
                            onPressed: () {
                              setState(() {
                                _apartmentsStream = _service.watchApartments();
                              });
                            },
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    );
                  }

                  final apartments = snapshot.data ?? [];

                  final filteredApartments = _filterApartments(apartments);

                  if (filteredApartments.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.apartment_outlined, size: 64),

                          const SizedBox(height: 16),

                          Text(
                            apartments.isEmpty
                                ? 'Chưa có căn hộ nào.'
                                : 'Không tìm thấy căn hộ phù hợp.',
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),

                    itemCount: filteredApartments.length,

                    itemBuilder: (context, index) {
                      return _buildApartmentCard(filteredApartments[index]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
