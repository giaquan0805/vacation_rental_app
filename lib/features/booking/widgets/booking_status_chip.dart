import 'package:material_ui/material_ui.dart';

import '../../../data/models/booking_model.dart';

class BookingStatusChip extends StatelessWidget {
  final String status;

  const BookingStatusChip({super.key, required this.status});

  String get _label {
    switch (status) {
      case BookingStatus.pending:
        return 'Chờ xác nhận';

      case BookingStatus.confirmed:
        return 'Đã xác nhận';

      case BookingStatus.rejected:
        return 'Đã từ chối';

      case BookingStatus.cancelled:
        return 'Đã hủy';

      case BookingStatus.completed:
        return 'Đã hoàn thành';

      default:
        return 'Không xác định';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final backgroundColor = switch (status) {
      BookingStatus.pending => colors.tertiaryContainer,

      BookingStatus.confirmed => colors.primaryContainer,

      BookingStatus.rejected => colors.errorContainer,

      BookingStatus.cancelled => colors.surfaceContainerHighest,

      BookingStatus.completed => colors.secondaryContainer,

      _ => colors.surfaceContainerHighest,
    };

    final foregroundColor = switch (status) {
      BookingStatus.pending => colors.onTertiaryContainer,

      BookingStatus.confirmed => colors.onPrimaryContainer,

      BookingStatus.rejected => colors.onErrorContainer,

      BookingStatus.cancelled => colors.onSurfaceVariant,

      BookingStatus.completed => colors.onSecondaryContainer,

      _ => colors.onSurfaceVariant,
    };

    return Chip(
      label: Text(_label),

      backgroundColor: backgroundColor,

      labelStyle: TextStyle(color: foregroundColor),

      side: BorderSide.none,
    );
  }
}
