class BookingDateUtils {
  BookingDateUtils._();

  static const int maxNights = 7;

  // Chuẩn hóa ngày, chỉ sử dụng năm/tháng/ngày
  static DateTime normalize(DateTime date) {
    return DateTime.utc(date.year, date.month, date.day);
  }

  // Lấy ngày hôm nay theo múi giờ Việt Nam
  static DateTime todayInVietnam() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));

    return normalize(now);
  }

  // Tính số đêm thuê
  static int calculateNights(DateTime checkIn, DateTime checkOut) {
    final start = normalize(checkIn);
    final end = normalize(checkOut);

    return end.difference(start).inDays;
  }

  // Tạo khóa duy nhất cho một ngày
  static String dayKey(DateTime date) {
    final normalizedDate = normalize(date);

    final dayNumber =
        normalizedDate.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

    return dayNumber.toString();
  }

  // Lấy danh sách khóa ngày cần giữ chỗ
  static List<String> getNightKeys(DateTime checkIn, DateTime checkOut) {
    final nights = calculateNights(checkIn, checkOut);

    if (nights <= 0 || nights > maxNights) {
      throw ArgumentError('Thời gian thuê phải từ 1 đến $maxNights đêm.');
    }

    final start = normalize(checkIn);

    return List.generate(nights, (index) {
      final date = start.add(Duration(days: index));

      return dayKey(date);
    });
  }
}
