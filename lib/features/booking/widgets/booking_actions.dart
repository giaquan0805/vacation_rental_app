import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/utils/booking_date_utils.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/services/booking_service.dart';

class BookingActions extends StatefulWidget {
  final BookingModel booking;
  final bool isAdmin;

  const BookingActions({
    super.key,
    required this.booking,
    this.isAdmin = false,
  });

  @override
  State<BookingActions> createState() => _BookingActionsState();
}

class _BookingActionsState extends State<BookingActions> {
  final BookingService _service = BookingService();

  bool _isProcessing = false;

  // Lấy tên thao tác tương ứng với trạng thái
  String _getActionLabel(String status) {
    switch (status) {
      case BookingStatus.confirmed:
        return 'Xác nhận';

      case BookingStatus.rejected:
        return 'Từ chối';

      case BookingStatus.cancelled:
        return 'Hủy đơn';

      case BookingStatus.completed:
        return 'Hoàn thành';

      default:
        return 'Cập nhật';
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

  // Xác nhận và cập nhật trạng thái đơn đặt
  Future<void> _changeStatus(String newStatus) async {
    if (_isProcessing) return;

    final actionLabel = _getActionLabel(newStatus);

    final shouldReleaseDays =
        newStatus == BookingStatus.cancelled ||
        newStatus == BookingStatus.rejected;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (context) => AlertDialog(
        title: Text('$actionLabel đơn đặt?'),

        content: Text(
          shouldReleaseDays
              ? 'Bạn có chắc chắn muốn '
                    '${actionLabel.toLowerCase()} đơn đặt căn hộ '
                    '"${widget.booking.apartmentName}" không? '
                    'Các đêm đã đặt sẽ được giải phóng.'
              : 'Bạn có chắc chắn muốn '
                    '${actionLabel.toLowerCase()} đơn đặt căn hộ '
                    '"${widget.booking.apartmentName}" không?',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),

          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true || _isProcessing) {
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      await _service.updateBookingStatus(
        bookingId: widget.booking.id,
        newStatus: newStatus,
      );

      _showMessage('$actionLabel thành công.');
    } on FirebaseException catch (e) {
      _showMessage('Không thể cập nhật đơn đặt: ${e.code}', isError: true);
    } on StateError catch (e) {
      _showMessage(e.message, isError: true);
    } on ArgumentError catch (e) {
      _showMessage('${e.message}', isError: true);
    } catch (e) {
      _showMessage('Đã xảy ra lỗi. Vui lòng thử lại.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;

    final today = BookingDateUtils.todayInVietnam();

    final isPending = booking.status == BookingStatus.pending;

    final isConfirmed = booking.status == BookingStatus.confirmed;

    // Admin xác nhận đơn đang chờ
    final canConfirm =
        widget.isAdmin && isPending && !today.isAfter(booking.checkIn);

    // Admin từ chối đơn đang chờ
    final canReject = widget.isAdmin && isPending;

    // Admin hoặc Customer hủy trước ngày nhận căn hộ
    final canCancel =
        (isPending || isConfirmed) && today.isBefore(booking.checkIn);

    // Admin hoàn thành đơn đã đến ngày trả căn hộ
    final canComplete =
        widget.isAdmin && isConfirmed && !today.isBefore(booking.checkOut);

    // Đang thực hiện thao tác
    if (_isProcessing) {
      return const Padding(
        padding: EdgeInsets.only(top: 16),

        child: Center(child: CircularProgressIndicator()),
      );
    }

    // Không có thao tác hợp lệ
    if (!canConfirm && !canReject && !canCancel && !canComplete) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 16),

      child: Align(
        alignment: Alignment.centerRight,

        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,

          children: [
            // Hủy đơn
            if (canCancel)
              TextButton(
                onPressed: () => _changeStatus(BookingStatus.cancelled),

                child: const Text('Hủy đơn'),
              ),

            // Admin từ chối
            if (canReject)
              OutlinedButton(
                onPressed: () => _changeStatus(BookingStatus.rejected),

                child: const Text('Từ chối'),
              ),

            // Admin xác nhận
            if (canConfirm)
              FilledButton(
                onPressed: () => _changeStatus(BookingStatus.confirmed),

                child: const Text('Xác nhận'),
              ),

            // Admin hoàn thành đơn đặt
            if (canComplete)
              FilledButton(
                onPressed: () => _changeStatus(BookingStatus.completed),

                child: const Text('Hoàn thành'),
              ),
          ],
        ),
      ),
    );
  }
}
