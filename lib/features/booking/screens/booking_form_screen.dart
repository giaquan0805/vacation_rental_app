import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/utils/booking_date_utils.dart';
import '../../../core/utils/price_formatter.dart';
import '../../../data/models/apartment_model.dart';
import '../../../data/services/booking_service.dart';

class BookingFormScreen extends StatefulWidget {
  final ApartmentModel apartment;

  const BookingFormScreen({super.key, required this.apartment});

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final BookingService _service = BookingService();

  final _formKey = GlobalKey<FormState>();

  final _guestsController = TextEditingController(text: '1');

  DateTimeRange? _dateRange;

  bool _isLoading = false;

  bool? _isAvailable;

  int get _totalNights {
    if (_dateRange == null) return 0;

    return BookingDateUtils.calculateNights(_dateRange!.start, _dateRange!.end);
  }

  int get _totalPrice => _totalNights * widget.apartment.pricePerNight;

  @override
  void dispose() {
    _guestsController.dispose();

    super.dispose();
  }

  // Định dạng ngày dd/MM/yyyy
  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  // Chọn khoảng thời gian đặt căn hộ
  Future<void> _selectDateRange() async {
    final today = BookingDateUtils.todayInVietnam();

    final firstDate = DateTime(today.year, today.month, today.day);

    final initialRange =
        _dateRange != null && !_dateRange!.start.isBefore(firstDate)
        ? _dateRange
        : null;

    final selectedRange = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: DateTime(9999, 12, 31),
      initialDateRange: initialRange,
      helpText: 'Chọn ngày nhận và trả căn hộ',
      cancelText: 'Hủy',
      saveText: 'Xác nhận',
    );

    if (!mounted || selectedRange == null) return;

    final nights = BookingDateUtils.calculateNights(
      selectedRange.start,
      selectedRange.end,
    );

    if (nights < 1 || nights > BookingDateUtils.maxNights) {
      _showMessage(
        'Vui lòng chọn thời gian từ 1 đến '
        '${BookingDateUtils.maxNights} đêm.',
        isError: true,
      );

      return;
    }

    setState(() {
      _dateRange = selectedRange;

      // Khi thay đổi ngày, cần kiểm tra lịch lại
      _isAvailable = null;
    });
  }

  // Kiểm tra lịch trống
  Future<void> _checkAvailability() async {
    if (_dateRange == null) {
      _showMessage('Vui lòng chọn ngày nhận và trả căn hộ.', isError: true);

      return;
    }

    setState(() {
      _isLoading = true;
      _isAvailable = null;
    });

    try {
      final available = await _service.isAvailable(
        apartmentId: widget.apartment.id,
        checkIn: _dateRange!.start,
        checkOut: _dateRange!.end,
      );

      if (!mounted) return;

      setState(() {
        _isAvailable = available;
      });
    } on FirebaseException catch (e) {
      _showMessage('Không thể kiểm tra lịch trống: ${e.code}', isError: true);
    } on ArgumentError catch (e) {
      _showMessage('${e.message}', isError: true);
    } catch (e) {
      _showMessage('Đã xảy ra lỗi. Vui lòng thử lại.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Xác nhận đặt căn hộ
  Future<void> _submitBooking() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    if (_dateRange == null || _isAvailable != true) {
      _showMessage(
        'Vui lòng kiểm tra lịch trống trước khi đặt.',
        isError: true,
      );

      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await _service.createBooking(
        apartmentId: widget.apartment.id,
        checkIn: _dateRange!.start,
        checkOut: _dateRange!.end,
        guests: int.parse(_guestsController.text.trim()),
        expectedPricePerNight: widget.apartment.pricePerNight,
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } on FirebaseException catch (e) {
      _showMessage('Không thể đặt căn hộ: ${e.code}', isError: true);
    } on StateError catch (e) {
      _showMessage(e.message, isError: true);
    } on ArgumentError catch (e) {
      _showMessage('${e.message}', isError: true);
    } catch (e) {
      _showMessage('Đã xảy ra lỗi. Vui lòng thử lại.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isAvailable = null;
        });
      }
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
    final apartment = widget.apartment;
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_isLoading,
      child: Scaffold(
        appBar: AppBar(title: const Text('Đặt căn hộ')),

        body: SafeArea(
          child: Form(
            key: _formKey,

            child: ListView(
              padding: const EdgeInsets.all(16),

              children: [
                // Thông tin căn hộ
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.apartment_outlined),
                    ),

                    title: Text(apartment.name),

                    subtitle: Text(
                      '${formatVnd(apartment.pricePerNight)} / đêm',
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                Text('Thông tin đặt căn hộ', style: theme.textTheme.titleLarge),

                const SizedBox(height: 16),

                // Chọn ngày nhận và trả căn hộ
                OutlinedButton.icon(
                  onPressed: _isLoading ? null : _selectDateRange,

                  icon: const Icon(Icons.date_range_outlined),

                  label: Text(
                    _dateRange == null
                        ? 'Chọn ngày nhận và trả căn hộ'
                        : '${_formatDate(_dateRange!.start)}'
                              ' - '
                              '${_formatDate(_dateRange!.end)}',
                  ),
                ),

                const SizedBox(height: 16),

                // Nhập số khách
                TextFormField(
                  controller: _guestsController,

                  enabled: !_isLoading,

                  keyboardType: TextInputType.number,

                  decoration: InputDecoration(
                    labelText: 'Số khách',
                    prefixIcon: const Icon(Icons.people_outline),
                    helperText: 'Tối đa ${apartment.maxGuests} khách',
                    border: const OutlineInputBorder(),
                  ),

                  validator: (value) {
                    final guests = int.tryParse(value?.trim() ?? '');

                    if (guests == null || guests <= 0) {
                      return 'Số khách phải lớn hơn 0.';
                    }

                    if (guests > apartment.maxGuests) {
                      return 'Vượt quá số khách tối đa.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 24),

                // Chi tiết giá thuê
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          'Chi tiết giá thuê',
                          style: theme.textTheme.titleMedium,
                        ),

                        const SizedBox(height: 16),

                        _buildPriceRow(
                          'Giá mỗi đêm',
                          formatVnd(apartment.pricePerNight),
                        ),

                        const SizedBox(height: 12),

                        _buildPriceRow('Số đêm', '$_totalNights đêm'),

                        const Divider(height: 32),

                        _buildPriceRow(
                          'Tạm tính',
                          formatVnd(_totalPrice),
                          isTotal: true,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Kiểm tra lịch trống
                OutlinedButton.icon(
                  onPressed: _isLoading || _dateRange == null
                      ? null
                      : _checkAvailability,

                  icon: const Icon(Icons.event_available_outlined),

                  label: const Text('Kiểm tra lịch trống'),
                ),

                // Kết quả kiểm tra lịch
                if (_isAvailable != null) ...[
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Icon(
                        _isAvailable!
                            ? Icons.check_circle_outline
                            : Icons.error_outline,

                        color: _isAvailable!
                            ? theme.colorScheme.primary
                            : theme.colorScheme.error,
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: Text(
                          _isAvailable!
                              ? 'Căn hộ còn trống trong thời gian đã chọn.'
                              : 'Căn hộ đã có người đặt. Vui lòng chọn ngày khác.',
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 24),

                const Text(
                  'Đơn đặt căn hộ sẽ được gửi đến Admin '
                  'để chờ xác nhận.',
                ),

                const SizedBox(height: 16),

                // Nút xác nhận đặt căn hộ
                FilledButton.icon(
                  onPressed: _isLoading || _isAvailable != true
                      ? null
                      : _submitBooking,

                  icon: const Icon(Icons.check),

                  label: const Text('Xác nhận đặt căn hộ'),
                ),

                if (_isLoading) ...[
                  const SizedBox(height: 16),

                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Hiển thị dòng thông tin giá
  Widget _buildPriceRow(String label, String value, {bool isTotal = false}) {
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,

      children: [
        Text(label),

        Text(
          value,

          style: isTotal
              ? theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                )
              : theme.textTheme.bodyLarge,
        ),
      ],
    );
  }
}
