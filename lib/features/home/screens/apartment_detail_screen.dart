import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/utils/price_formatter.dart';
import '../../../data/models/apartment_model.dart';

import '../../../data/services/apartment_service.dart';
import '../../../data/services/apartment_type_service.dart';
import '../../../data/services/amenity_service.dart';

import '../../booking/screens/booking_form_screen.dart';

class ApartmentDetailScreen extends StatefulWidget {
  final String apartmentId;

  const ApartmentDetailScreen({super.key, required this.apartmentId});

  @override
  State<ApartmentDetailScreen> createState() => _ApartmentDetailScreenState();
}

class _ApartmentDetailScreenState extends State<ApartmentDetailScreen> {
  final ApartmentService _service = ApartmentService();

  late Stream<ApartmentModel?> _apartmentStream;
  late Future<_CatalogData> _catalogFuture;

  @override
  void initState() {
    super.initState();

    _apartmentStream = _service.watchApartmentById(widget.apartmentId);

    _catalogFuture = _loadCatalog();
  }

  // Tải tên loại căn hộ và tên tiện nghi
  Future<_CatalogData> _loadCatalog() async {
    final types = await ApartmentTypeService().getApartmentTypes();

    final amenities = await AmenityService().getAmenities();

    return _CatalogData(
      typeNames: {for (final type in types) type.id: type.name},

      amenityNames: {for (final amenity in amenities) amenity.id: amenity.name},
    );
  }

  // Mở màn hình đặt căn hộ
  Future<void> _openBookingForm(ApartmentModel apartment) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => BookingFormScreen(apartment: apartment),
      ),
    );

    if (!mounted || result != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đặt căn hộ thành công. Vui lòng chờ Admin xác nhận.'),
      ),
    );
  }

  // Tiêu đề từng phần
  Widget _sectionTitle(String title) {
    return Text(title, style: Theme.of(context).textTheme.titleLarge);
  }

  // Thông tin lưu trú
  Widget _buildAccommodationInfo(ApartmentModel apartment) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,

      children: [
        Chip(
          avatar: const Icon(Icons.people_outline),
          label: Text('${apartment.maxGuests} khách'),
        ),

        Chip(
          avatar: const Icon(Icons.bed_outlined),
          label: Text('${apartment.bedrooms} phòng ngủ'),
        ),

        Chip(
          avatar: const Icon(Icons.bathtub_outlined),
          label: Text('${apartment.bathrooms} phòng tắm'),
        ),

        Chip(
          avatar: const Icon(Icons.square_foot),
          label: Text('${apartment.area} m²'),
        ),
      ],
    );
  }

  // Hiển thị loại căn hộ và tiện nghi
  Widget _buildCatalog(ApartmentModel apartment) {
    return FutureBuilder<_CatalogData>(
      future: _catalogFuture,

      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Text('Không thể tải loại căn hộ và tiện nghi.'),

              TextButton(
                onPressed: () {
                  setState(() {
                    _catalogFuture = _loadCatalog();
                  });
                },

                child: const Text('Thử lại'),
              ),
            ],
          );
        }

        final catalog = snapshot.data!;

        final typeName = catalog.typeNames[apartment.apartmentTypeId];

        final amenityNames = apartment.amenityIds
            .map((id) => catalog.amenityNames[id])
            .whereType<String>()
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            _sectionTitle('Loại căn hộ'),

            const SizedBox(height: 8),

            Text(typeName ?? 'Không có thông tin loại căn hộ'),

            const SizedBox(height: 24),

            _sectionTitle('Tiện nghi'),

            const SizedBox(height: 12),

            if (amenityNames.isEmpty)
              const Text('Chưa có thông tin tiện nghi.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,

                children: amenityNames.map((name) {
                  return Chip(
                    avatar: const Icon(Icons.check_circle_outline),

                    label: Text(name),
                  );
                }).toList(),
              ),
          ],
        );
      },
    );
  }

  // Nội dung chi tiết căn hộ
  Widget _buildDetail(ApartmentModel apartment) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),

      children: [
        // Hình ảnh căn hộ
        _ApartmentGallery(
          key: ValueKey(apartment.imageUrls.join('\n')),
          imageUrls: apartment.imageUrls,
        ),

        Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(apartment.name, style: theme.textTheme.headlineSmall),

              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  const Icon(Icons.location_on_outlined),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text('${apartment.address}, ${apartment.city}'),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              Text(
                '${formatVnd(apartment.pricePerNight)}/đêm',

                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 24),

              const Divider(),

              const SizedBox(height: 16),

              _sectionTitle('Thông tin lưu trú'),

              const SizedBox(height: 12),

              _buildAccommodationInfo(apartment),

              const SizedBox(height: 24),

              _sectionTitle('Mô tả'),

              const SizedBox(height: 8),

              Text(
                apartment.description.trim().isEmpty
                    ? 'Chưa có mô tả căn hộ.'
                    : apartment.description,

                style: theme.textTheme.bodyLarge,
              ),

              const SizedBox(height: 24),

              _buildCatalog(apartment),

              // Nút đặt căn hộ
              if (apartment.status == 'active') ...[
                const SizedBox(height: 24),

                const Divider(),

                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,

                  child: FilledButton.icon(
                    onPressed: () => _openBookingForm(apartment),

                    icon: const Icon(Icons.calendar_month_outlined),

                    label: const Text('Đặt căn hộ'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // Hiển thị thông báo khi không tải được căn hộ
  Widget _buildMessage(String message, {bool canRetry = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.apartment_outlined, size: 64),

            const SizedBox(height: 16),

            Text(message, textAlign: TextAlign.center),

            if (canRetry) ...[
              const SizedBox(height: 16),

              OutlinedButton(
                onPressed: () {
                  setState(() {
                    _apartmentStream = _service.watchApartmentById(
                      widget.apartmentId,
                    );
                  });
                },

                child: const Text('Thử lại'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết căn hộ')),

      body: SafeArea(
        child: StreamBuilder<ApartmentModel?>(
          stream: _apartmentStream,

          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              final error = snapshot.error;

              if (error is FirebaseException &&
                  error.code == 'permission-denied') {
                return _buildMessage(
                  'Căn hộ không còn khả dụng hoặc '
                  'bạn không có quyền truy cập.',
                );
              }

              return _buildMessage(
                'Không thể tải thông tin căn hộ.',
                canRetry: true,
              );
            }

            final apartment = snapshot.data;

            if (apartment == null || apartment.status != 'active') {
              return _buildMessage('Căn hộ không còn khả dụng.');
            }

            return _buildDetail(apartment);
          },
        ),
      ),
    );
  }
}

// Dữ liệu danh mục phục vụ hiển thị
class _CatalogData {
  final Map<String, String> typeNames;
  final Map<String, String> amenityNames;

  const _CatalogData({required this.typeNames, required this.amenityNames});
}

// Thư viện hình ảnh vuốt ngang
class _ApartmentGallery extends StatefulWidget {
  final List<String> imageUrls;

  const _ApartmentGallery({super.key, required this.imageUrls});

  @override
  State<_ApartmentGallery> createState() => _ApartmentGalleryState();
}

class _ApartmentGalleryState extends State<_ApartmentGallery> {
  int _currentIndex = 0;

  Widget _buildPlaceholder() {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,

      child: const Center(child: Icon(Icons.apartment_outlined, size: 80)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) {
      return AspectRatio(aspectRatio: 4 / 3, child: _buildPlaceholder());
    }

    return AspectRatio(
      aspectRatio: 4 / 3,

      child: Stack(
        fit: StackFit.expand,

        children: [
          PageView.builder(
            itemCount: widget.imageUrls.length,

            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },

            itemBuilder: (context, index) {
              return Image.network(
                widget.imageUrls[index],

                fit: BoxFit.cover,

                errorBuilder: (context, error, stackTrace) {
                  return _buildPlaceholder();
                },

                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) {
                    return child;
                  }

                  return const Center(child: CircularProgressIndicator());
                },
              );
            },
          ),

          // Chỉ số hình ảnh hiện tại
          Positioned(
            right: 12,
            bottom: 12,

            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),

              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(20),
              ),

              child: Text(
                '${_currentIndex + 1}/${widget.imageUrls.length}',

                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
