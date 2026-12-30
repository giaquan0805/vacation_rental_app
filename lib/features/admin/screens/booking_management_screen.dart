import 'package:material_ui/material_ui.dart';

import '../../../core/utils/price_formatter.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/services/booking_service.dart';
import '../../booking/widgets/booking_actions.dart';
import '../../booking/widgets/booking_status_chip.dart';

class BookingManagementScreen extends StatefulWidget {
  const BookingManagementScreen({super.key});

  @override
  State<BookingManagementScreen> createState() =>
      _BookingManagementScreenState();
}

class _BookingManagementScreenState extends State<BookingManagementScreen> {
  final BookingService _service = BookingService();

  late Stream<List<BookingModel>> _bookingsStream;

  String _selectedStatus = 'all';

  // Lưu lại Future lấy tên khách hàng,
  // tránh đọc Firestore nhiều lần khi giao diện rebuild.
  final Map<String, Future<String>> _customerNames = {};

  static const Map<String, String> _statusFilters = {
    'all': 'Tất cả',
    BookingStatus.pending: 'Chờ xác nhận',
    BookingStatus.confirmed: 'Đã xác nhận',
    BookingStatus.rejected: 'Đã từ chối',
    BookingStatus.cancelled: 'Đã hủy',
    BookingStatus.completed: 'Đã hoàn thành',
  };

  @override
  void initState() {
    super.initState();

    _bookingsStream = _service.watchAllBookings();
  }

  // Định dạng ngày dd/MM/yyyy
  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');

    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  // Lấy tên khách hàng
  Future<String> _getCustomerName(String customerId) {
    return _customerNames.putIfAbsent(
      customerId,
      () => _service.getCustomerName(customerId),
    );
  }

  // Lọc đơn đặt theo trạng thái
  List<BookingModel> _filterBookings(List<BookingModel> bookings) {
    if (_selectedStatus == 'all') {
      return bookings;
    }

    return bookings.where((booking) {
      return booking.status == _selectedStatus;
    }).toList();
  }

  // Hiển thị bộ lọc trạng thái
  Widget _buildStatusFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),

      child: Row(
        children: _statusFilters.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),

            child: ChoiceChip(
              label: Text(entry.value),

              selected: _selectedStatus == entry.key,

              onSelected: (_) {
                setState(() {
                  _selectedStatus = entry.key;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  // Hiển thị một dòng thông tin
  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),

        const SizedBox(width: 8),

        Expanded(child: Text(text)),
      ],
    );
  }

  // Hiển thị thông tin khách hàng
  Widget _buildCustomerInfo(String customerId) {
    return FutureBuilder<String>(
      future: _getCustomerName(customerId),

      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildInfoRow(
            Icons.person_outline,
            'Đang tải thông tin khách hàng...',
          );
        }

        if (snapshot.hasError) {
          return _buildInfoRow(
            Icons.person_outline,
            'Mã khách hàng: $customerId',
          );
        }

        return _buildInfoRow(Icons.person_outline, snapshot.data ?? customerId);
      },
    );
  }

  // Hiển thị một đơn đặt
  Widget _buildBookingCard(BookingModel booking) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // Tên căn hộ
            Text(booking.apartmentName, style: theme.textTheme.titleLarge),

            const SizedBox(height: 8),

            // Trạng thái đơn đặt
            BookingStatusChip(status: booking.status),

            const SizedBox(height: 12),

            // Tên khách hàng
            _buildCustomerInfo(booking.customerId),

            const SizedBox(height: 12),

            // Ngày nhận và trả căn hộ
            _buildInfoRow(
              Icons.date_range_outlined,
              '${_formatDate(booking.checkIn)}'
              ' - '
              '${_formatDate(booking.checkOut)}',
            ),

            const SizedBox(height: 12),

            // Số khách
            _buildInfoRow(Icons.people_outline, '${booking.guests} khách'),

            const SizedBox(height: 12),

            // Số đêm
            _buildInfoRow(
              Icons.nights_stay_outlined,
              '${booking.totalNights} đêm',
            ),

            const SizedBox(height: 12),

            // Giá mỗi đêm tại thời điểm đặt
            _buildInfoRow(
              Icons.payments_outlined,
              '${formatVnd(booking.pricePerNight)} / đêm',
            ),

            const Divider(height: 24),

            // Tổng tiền
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,

              children: [
                const Text('Tổng tiền'),

                Text(
                  formatVnd(booking.totalPrice),

                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            // Các thao tác quản lý đơn đặt của Admin
            BookingActions(
              key: ValueKey(booking.id),
              booking: booking,
              isAdmin: true,
            ),
          ],
        ),
      ),
    );
  }

  // Hiển thị danh sách đơn đặt
  Widget _buildBookingList() {
    return StreamBuilder<List<BookingModel>>(
      stream: _bookingsStream,

      builder: (context, snapshot) {
        // Đang tải dữ liệu
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // Xảy ra lỗi
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  const Icon(Icons.error_outline, size: 48),

                  const SizedBox(height: 16),

                  const Text(
                    'Không thể tải danh sách đơn đặt.',
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 12),

                  OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _customerNames.clear();

                        _bookingsStream = _service.watchAllBookings();
                      });
                    },

                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          );
        }

        final bookings = snapshot.data ?? [];

        final filteredBookings = _filterBookings(bookings);

        // Chưa có đơn đặt
        if (bookings.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(Icons.calendar_month_outlined, size: 64),

                SizedBox(height: 16),

                Text('Chưa có đơn đặt căn hộ nào.'),
              ],
            ),
          );
        }

        // Không có đơn đặt phù hợp với bộ lọc
        if (filteredBookings.isEmpty) {
          return const Center(
            child: Text('Không có đơn đặt thuộc trạng thái này.'),
          );
        }

        // Danh sách đơn đặt
        return ListView.separated(
          padding: const EdgeInsets.all(16),

          itemCount: filteredBookings.length,

          separatorBuilder: (context, index) => const SizedBox(height: 8),

          itemBuilder: (context, index) {
            return _buildBookingCard(filteredBookings[index]);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý đơn đặt')),

      body: SafeArea(
        child: Column(
          children: [
            _buildStatusFilters(),

            Expanded(child: _buildBookingList()),
          ],
        ),
      ),
    );
  }
}
