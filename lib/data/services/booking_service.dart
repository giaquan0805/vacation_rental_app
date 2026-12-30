import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/apartment_model.dart';
import '../models/booking_model.dart';
import '../../core/utils/booking_date_utils.dart';

class BookingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('bookings');

  CollectionReference<Map<String, dynamic>> get _apartments =>
      _firestore.collection('apartments');

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _bookingGuards =>
      _firestore.collection('apartmentBookingGuards');

  // Kiểm tra căn hộ còn trống trong khoảng ngày đã chọn
  Future<bool> isAvailable({
    required String apartmentId,
    required DateTime checkIn,
    required DateTime checkOut,
  }) async {
    _validateApartmentId(apartmentId);

    final nightKeys = _validateDates(checkIn, checkOut);

    final bookingDays = _apartments.doc(apartmentId).collection('bookingDays');

    final snapshots = await Future.wait(
      nightKeys.map(
        (key) =>
            bookingDays.doc(key).get(const GetOptions(source: Source.server)),
      ),
    );

    return snapshots.every((snapshot) => !snapshot.exists);
  }

  // Tạo đơn đặt căn hộ
  Future<String> createBooking({
    required String apartmentId,
    required DateTime checkIn,
    required DateTime checkOut,
    required int guests,
    required int expectedPricePerNight,
  }) async {
    _validateApartmentId(apartmentId);

    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Vui lòng đăng nhập.');
    }

    if (guests <= 0) {
      throw ArgumentError('Số khách phải lớn hơn 0.');
    }

    final startDate = BookingDateUtils.normalize(checkIn);
    final endDate = BookingDateUtils.normalize(checkOut);

    final nightKeys = _validateDates(startDate, endDate);

    final userRef = _users.doc(user.uid);
    final apartmentRef = _apartments.doc(apartmentId);
    final bookingRef = _bookings.doc();
    final guardRef = _bookingGuards.doc(apartmentId);

    final dayRefs = nightKeys.map((key) {
      return apartmentRef.collection('bookingDays').doc(key);
    }).toList();

    await _firestore.runTransaction<void>((transaction) async {
      // Kiểm tra tài khoản Customer
      final userSnapshot = await transaction.get(userRef);
      final userData = userSnapshot.data();

      if (userData == null ||
          userData['role'] != 'customer' ||
          userData['isActive'] != true) {
        throw StateError('Tài khoản không có quyền đặt căn hộ.');
      }

      // Đọc dữ liệu căn hộ mới nhất
      final apartmentSnapshot = await transaction.get(apartmentRef);

      if (!apartmentSnapshot.exists) {
        throw StateError('Không tìm thấy căn hộ.');
      }

      final apartment = ApartmentModel.fromFirestore(apartmentSnapshot);

      if (apartment.status != 'active') {
        throw StateError('Căn hộ hiện không nhận đặt phòng.');
      }

      if (guests > apartment.maxGuests) {
        throw ArgumentError(
          'Căn hộ chỉ cho phép tối đa ${apartment.maxGuests} khách.',
        );
      }

      if (apartment.pricePerNight <= 0) {
        throw StateError('Giá thuê căn hộ không hợp lệ.');
      }

      if (apartment.pricePerNight != expectedPricePerNight) {
        throw StateError(
          'Giá thuê đã thay đổi. '
          'Vui lòng quay lại trang chi tiết để cập nhật giá.',
        );
      }

      // Kiểm tra căn hộ đã từng phát sinh đơn đặt hay chưa
      final guardSnapshot = await transaction.get(guardRef);

      // Kiểm tra từng đêm khách hàng muốn đặt
      for (final dayRef in dayRefs) {
        final daySnapshot = await transaction.get(dayRef);

        if (daySnapshot.exists) {
          throw StateError(
            'Căn hộ đã có người đặt trong khoảng thời gian này. '
            'Vui lòng chọn ngày khác.',
          );
        }
      }

      // Tính tiền dựa trên giá thuê mới nhất trong Firestore
      final totalNights = nightKeys.length;
      final totalPrice = apartment.pricePerNight * totalNights;

      final booking = BookingModel(
        id: bookingRef.id,
        customerId: user.uid,
        apartmentId: apartment.id,
        apartmentName: apartment.name,
        checkIn: startDate,
        checkOut: endDate,
        guests: guests,
        totalNights: totalNights,
        pricePerNight: apartment.pricePerNight,
        totalPrice: totalPrice,
        status: BookingStatus.pending,
      );

      // Sau khi hoàn thành toàn bộ thao tác đọc,
      // bắt đầu thực hiện các thao tác ghi.

      // Lưu đơn đặt căn hộ
      transaction.set(bookingRef, booking.toMap());

      // Ghi nhận căn hộ đã phát sinh đơn đặt
      if (!guardSnapshot.exists) {
        transaction.set(guardRef, {
          'bookingId': bookingRef.id,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Khóa từng đêm thuộc đơn đặt căn hộ
      for (final dayRef in dayRefs) {
        transaction.set(dayRef, {
          'bookingId': bookingRef.id,
          'dayIndex': int.parse(dayRef.id),
        });
      }
    });

    return bookingRef.id;
  }

  // Lấy danh sách đơn đặt của Customer hiện tại
  Stream<List<BookingModel>> watchMyBookings() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream<List<BookingModel>>.error(
        StateError('Vui lòng đăng nhập.'),
      );
    }

    return _bookings.where('customerId', isEqualTo: user.uid).snapshots().map((
      snapshot,
    ) {
      final bookings = snapshot.docs
          .map((doc) => BookingModel.fromFirestore(doc))
          .toList();

      // Sắp xếp đơn đặt mới nhất lên đầu
      bookings.sort((a, b) {
        final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;

        final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;

        return bTime.compareTo(aTime);
      });

      return bookings;
    });
  }

  // Kiểm tra ID căn hộ
  void _validateApartmentId(String apartmentId) {
    if (apartmentId.trim().isEmpty || apartmentId.contains('/')) {
      throw ArgumentError('ID căn hộ không hợp lệ.');
    }
  }

  // Kiểm tra ngày nhận và trả căn hộ
  List<String> _validateDates(DateTime checkIn, DateTime checkOut) {
    final startDate = BookingDateUtils.normalize(checkIn);
    final endDate = BookingDateUtils.normalize(checkOut);

    final today = BookingDateUtils.todayInVietnam();

    if (startDate.isBefore(today)) {
      throw ArgumentError('Ngày nhận căn hộ không được nằm trong quá khứ.');
    }

    return BookingDateUtils.getNightKeys(startDate, endDate);
  }

  // Lấy danh sách tất cả đơn đặt (Admin)
  Stream<List<BookingModel>> watchAllBookings() {
    return _bookings.orderBy('createdAt', descending: true).snapshots().map((
      snapshot,
    ) {
      return snapshot.docs
          .map((doc) => BookingModel.fromFirestore(doc))
          .toList();
    });
  }

  // Lấy tên khách hàng từ customerId (Admin)
  Future<String> getCustomerName(String customerId) async {
    final snapshot = await _users.doc(customerId).get();

    final name = snapshot.data()?['fullName'];

    if (name is String && name.trim().isNotEmpty) {
      return name;
    }

    return customerId;
  }

  // Cập nhật trạng thái đơn đặt
  Future<void> updateBookingStatus({
    required String bookingId,
    required String newStatus,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Vui lòng đăng nhập.');
    }

    if (bookingId.trim().isEmpty || bookingId.contains('/')) {
      throw ArgumentError('ID đơn đặt không hợp lệ.');
    }

    final bookingRef = _bookings.doc(bookingId);
    final userRef = _users.doc(user.uid);

    await _firestore.runTransaction<void>((transaction) async {
      // Kiểm tra tài khoản đang thực hiện
      final userSnapshot = await transaction.get(userRef);
      final userData = userSnapshot.data();

      if (userData == null || userData['isActive'] != true) {
        throw StateError('Tài khoản không còn hoạt động.');
      }

      final role = userData['role'];

      if (role != 'admin' && role != 'customer') {
        throw StateError('Tài khoản không có quyền thực hiện.');
      }

      // Đọc thông tin đơn đặt mới nhất
      final bookingSnapshot = await transaction.get(bookingRef);

      if (!bookingSnapshot.exists) {
        throw StateError('Không tìm thấy đơn đặt căn hộ.');
      }

      final booking = BookingModel.fromFirestore(bookingSnapshot);

      // Kiểm tra quyền và điều kiện chuyển trạng thái
      _validateBookingTransition(
        booking: booking,
        newStatus: newStatus,
        actorId: user.uid,
        actorRole: role as String,
      );

      final shouldReleaseDays =
          newStatus == BookingStatus.cancelled ||
          newStatus == BookingStatus.rejected;

      final dayRefs = <DocumentReference<Map<String, dynamic>>>[];

      // Kiểm tra các ngày đã khóa nếu đơn bị hủy hoặc từ chối
      if (shouldReleaseDays) {
        final nightKeys = BookingDateUtils.getNightKeys(
          booking.checkIn,
          booking.checkOut,
        );

        final bookingDays = _apartments
            .doc(booking.apartmentId)
            .collection('bookingDays');

        for (final key in nightKeys) {
          final dayRef = bookingDays.doc(key);

          final daySnapshot = await transaction.get(dayRef);

          final dayData = daySnapshot.data();

          if (dayData == null ||
              dayData['bookingId'] != booking.id ||
              dayData['dayIndex'] != int.parse(key)) {
            throw StateError('Dữ liệu lịch đặt không nhất quán.');
          }

          dayRefs.add(dayRef);
        }
      }

      // Hoàn thành tất cả thao tác đọc trước khi ghi

      // Cập nhật trạng thái Booking
      transaction.update(bookingRef, {
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Giải phóng các đêm đã đặt
      for (final dayRef in dayRefs) {
        transaction.delete(dayRef);
      }
    });
  }

  // Kiểm tra quyền và điều kiện chuyển trạng thái
  void _validateBookingTransition({
    required BookingModel booking,
    required String newStatus,
    required String actorId,
    required String actorRole,
  }) {
    final today = BookingDateUtils.todayInVietnam();

    final isBeforeCheckIn = today.isBefore(booking.checkIn);

    final canCancel =
        booking.status == BookingStatus.pending ||
        booking.status == BookingStatus.confirmed;

    // Quyền Customer
    if (actorRole == 'customer') {
      if (booking.customerId != actorId) {
        throw StateError('Bạn không có quyền thao tác trên đơn đặt này.');
      }

      if (newStatus != BookingStatus.cancelled) {
        throw StateError('Customer chỉ được phép hủy đơn đặt.');
      }

      if (!canCancel) {
        throw StateError('Không thể hủy đơn đặt ở trạng thái hiện tại.');
      }

      if (!isBeforeCheckIn) {
        throw StateError('Chỉ được hủy trước ngày nhận căn hộ.');
      }

      return;
    }

    // Quyền Admin
    if (actorRole != 'admin') {
      throw StateError('Bạn không có quyền thực hiện.');
    }

    switch (newStatus) {
      case BookingStatus.confirmed:
        if (booking.status != BookingStatus.pending) {
          throw StateError('Chỉ xác nhận được đơn đang chờ xác nhận.');
        }

        if (today.isAfter(booking.checkIn)) {
          throw StateError('Đơn đặt đã qua ngày nhận căn hộ.');
        }

        return;

      case BookingStatus.rejected:
        if (booking.status != BookingStatus.pending) {
          throw StateError('Chỉ từ chối được đơn đang chờ xác nhận.');
        }

        return;

      case BookingStatus.cancelled:
        if (!canCancel) {
          throw StateError('Không thể hủy đơn đặt ở trạng thái hiện tại.');
        }

        if (!isBeforeCheckIn) {
          throw StateError('Chỉ được hủy trước ngày nhận căn hộ.');
        }

        return;

      case BookingStatus.completed:
        if (booking.status != BookingStatus.confirmed) {
          throw StateError('Chỉ hoàn thành được đơn đã xác nhận.');
        }

        if (today.isBefore(booking.checkOut)) {
          throw StateError('Chưa đến ngày trả căn hộ.');
        }

        return;

      default:
        throw ArgumentError('Trạng thái đơn đặt không hợp lệ.');
    }
  }
}
