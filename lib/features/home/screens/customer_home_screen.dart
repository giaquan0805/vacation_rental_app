import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_model.dart';
import '../../../data/models/apartment_model.dart';

import '../../../data/services/auth_service.dart';
import '../../../data/services/apartment_service.dart';

import '../widgets/apartment_filter_sheet.dart';
import '../../../core/utils/price_formatter.dart';
import '../../booking/screens/my_bookings_screen.dart';

import 'apartment_detail_screen.dart';

class CustomerHomeScreen extends StatefulWidget {
  final UserModel user;

  const CustomerHomeScreen({super.key, required this.user});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final ApartmentService _apartmentService = ApartmentService();

  final TextEditingController _searchController = TextEditingController();

  late Stream<List<ApartmentModel>> _apartmentsStream;

  String _searchQuery = '';

  ApartmentFilter _filter = const ApartmentFilter();

  @override
  void initState() {
    super.initState();

    _apartmentsStream = _apartmentService.watchActiveApartments();
  }

  // Đăng xuất
  Future<void> _logout() async {
    try {
      await AuthService().logout();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đăng xuất thất bại.')));
    }
  }

  // Mở Bottom Sheet bộ lọc
  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<ApartmentFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,

      builder: (context) {
        return ApartmentFilterSheet(initialFilter: _filter);
      },
    );

    if (!mounted || result == null) return;

    setState(() {
      _filter = result;
    });
  }

  // Tìm kiếm theo tên, địa chỉ hoặc tỉnh/thành phố
  // Kết hợp tìm kiếm với bộ lọc
  List<ApartmentModel> _filterApartments(List<ApartmentModel> apartments) {
    final query = _searchQuery.trim().toLowerCase();

    return apartments.where((apartment) {
      final matchesSearch =
          query.isEmpty ||
          apartment.name.toLowerCase().contains(query) ||
          apartment.address.toLowerCase().contains(query) ||
          apartment.city.toLowerCase().contains(query);

      final matchesFilter = _filter.matches(apartment);

      return matchesSearch && matchesFilter;
    }).toList();
  }

  // Định dạng giá tiền
  String _formatPrice(int price) {
    return '${formatVnd(price)}/đêm';
  }

  // Mở trang chi tiết căn hộ
  void _openApartmentDetail(ApartmentModel apartment) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ApartmentDetailScreen(apartmentId: apartment.id),
      ),
    );
  }

  // Hiển thị khi không có hình ảnh
  Widget _buildImagePlaceholder() {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.apartment_outlined, size: 64)),
    );
  }

  // Hiển thị hình ảnh đại diện căn hộ
  Widget _buildApartmentImage(ApartmentModel apartment) {
    return AspectRatio(
      aspectRatio: 16 / 9,

      child: apartment.imageUrls.isEmpty
          ? _buildImagePlaceholder()
          : Image.network(
              apartment.imageUrls.first,
              fit: BoxFit.cover,

              errorBuilder: (context, error, stackTrace) {
                return _buildImagePlaceholder();
              },

              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;

                return const Center(child: CircularProgressIndicator());
              },
            ),
    );
  }

  // Hiển thị thông tin kèm biểu tượng
  Widget _buildInfo(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Icon(
          icon,
          size: 18,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),

        const SizedBox(width: 6),

        Text(label),
      ],
    );
  }

  // Card hiển thị căn hộ
  Widget _buildApartmentCard(ApartmentModel apartment) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: () => _openApartmentDetail(apartment),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _buildApartmentImage(apartment),

            Padding(
              padding: const EdgeInsets.all(16),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    apartment.name,
                    style: theme.textTheme.titleLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 18),

                      const SizedBox(width: 6),

                      Expanded(
                        child: Text(
                          apartment.city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 16,
                    runSpacing: 8,

                    children: [
                      _buildInfo(
                        Icons.people_outline,
                        '${apartment.maxGuests} khách',
                      ),

                      _buildInfo(
                        Icons.bed_outlined,
                        '${apartment.bedrooms} phòng ngủ',
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  Text(
                    _formatPrice(apartment.pricePerNight),

                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Hiển thị danh sách căn hộ
  Widget _buildApartmentList() {
    return StreamBuilder<List<ApartmentModel>>(
      stream: _apartmentsStream,

      builder: (context, snapshot) {
        // Đang tải
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // Lỗi tải dữ liệu
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                const Icon(Icons.error_outline, size: 48),

                const SizedBox(height: 12),

                const Text('Không thể tải danh sách căn hộ.'),

                const SizedBox(height: 12),

                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _apartmentsStream = _apartmentService
                          .watchActiveApartments();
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

        // Chưa có căn hộ hoạt động
        if (apartments.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(Icons.apartment_outlined, size: 64),

                SizedBox(height: 12),

                Text('Hiện chưa có căn hộ nào.'),
              ],
            ),
          );
        }

        // Không có kết quả tìm kiếm
        if (filteredApartments.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(Icons.search_off, size: 48),

                SizedBox(height: 12),

                Text('Không tìm thấy căn hộ phù hợp.'),
              ],
            ),
          );
        }

        // Danh sách căn hộ
        return ListView.separated(
          padding: const EdgeInsets.only(bottom: 16),

          itemCount: filteredApartments.length,

          separatorBuilder: (context, index) => const SizedBox(height: 12),

          itemBuilder: (context, index) {
            return _buildApartmentCard(filteredApartments[index]);
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vacation Rental'),

        actions: [
          // Đơn đặt của tôi
          IconButton(
            tooltip: 'Đơn đặt của tôi',

            icon: const Icon(Icons.receipt_long_outlined),

            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MyBookingsScreen(),
                ),
              );
            },
          ),

          // Đăng xuất
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              Text(
                'Xin chào, ${widget.user.fullName}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),

              const SizedBox(height: 8),

              const Text('Khám phá căn hộ nghỉ dưỡng phù hợp với bạn.'),

              const SizedBox(height: 16),

              // Thanh tìm kiếm
              TextField(
                controller: _searchController,

                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },

                decoration: InputDecoration(
                  hintText: 'Tìm căn hộ, địa điểm...',
                  prefixIcon: const Icon(Icons.search),

                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xóa tìm kiếm',

                          onPressed: () {
                            _searchController.clear();

                            setState(() {
                              _searchQuery = '';
                            });
                          },

                          icon: const Icon(Icons.close),
                        ),

                  border: const OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Căn hộ nghỉ dưỡng',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),

                  if (_filter.isActive)
                    IconButton(
                      tooltip: 'Xóa bộ lọc',

                      onPressed: () {
                        setState(() {
                          _filter = const ApartmentFilter();
                        });
                      },

                      icon: const Icon(Icons.filter_alt_off_outlined),
                    ),

                  OutlinedButton.icon(
                    onPressed: _openFilters,

                    icon: Icon(
                      _filter.isActive ? Icons.filter_alt : Icons.tune,
                    ),

                    label: const Text('Bộ lọc'),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Expanded(child: _buildApartmentList()),
            ],
          ),
        ),
      ),
    );
  }
}
