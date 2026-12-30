import 'package:material_ui/material_ui.dart';

import '../../../core/utils/price_formatter.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/services/booking_service.dart';
import '../widgets/booking_actions.dart';
import '../widgets/booking_status_chip.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final BookingService _service = BookingService();

  late Stream<List<BookingModel>> _bookingsStream;

  @override
  void initState() {
    super.initState();

    _bookingsStream = _service.watchMyBookings();
  }

  // Định dạng ngày dd/MM/yyyy
  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');

    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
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

  // Hiển thị thông tin đơn đặt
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

            // Trạng thái
            BookingStatusChip(status: booking.status),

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

            // Thao tác hủy đơn của Customer
            BookingActions(
              key: ValueKey(booking.id),
              booking: booking,
              isAdmin: false,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đơn đặt của tôi')),

      body: SafeArea(
        child: StreamBuilder<List<BookingModel>>(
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
                            _bookingsStream = _service.watchMyBookings();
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

            // Chưa có đơn đặt
            if (bookings.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Icon(Icons.calendar_month_outlined, size: 64),

                    SizedBox(height: 16),

                    Text('Bạn chưa có đơn đặt căn hộ nào.'),
                  ],
                ),
              );
            }

            // Danh sách đơn đặt
            return ListView.separated(
              padding: const EdgeInsets.all(16),

              itemCount: bookings.length,

              separatorBuilder: (context, index) => const SizedBox(height: 8),

              itemBuilder: (context, index) {
                return _buildBookingCard(bookings[index]);
              },
            );
          },
        ),
      ),
    );
  }
}
