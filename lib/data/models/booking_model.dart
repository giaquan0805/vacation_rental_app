import 'package:cloud_firestore/cloud_firestore.dart';

// Các trạng thái đơn đặt căn hộ
class BookingStatus {
  BookingStatus._();

  static const String pending = 'pending';
  static const String confirmed = 'confirmed';
  static const String rejected = 'rejected';
  static const String cancelled = 'cancelled';
  static const String completed = 'completed';
}

class BookingModel {
  final String id;

  final String customerId;

  final String apartmentId;
  final String apartmentName;

  final DateTime checkIn;
  final DateTime checkOut;

  final int guests;
  final int totalNights;

  final int pricePerNight;
  final int totalPrice;

  final String status;

  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  BookingModel({
    required this.id,
    required this.customerId,
    required this.apartmentId,
    required this.apartmentName,
    required this.checkIn,
    required this.checkOut,
    required this.guests,
    required this.totalNights,
    required this.pricePerNight,
    required this.totalPrice,
    this.status = BookingStatus.pending,
    this.createdAt,
    this.updatedAt,
  });

  // Chuyển dữ liệu Firestore thành BookingModel
  factory BookingModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    if (data == null) {
      throw StateError('Không tìm thấy đơn đặt căn hộ.');
    }

    return BookingModel(
      id: doc.id,

      customerId: data['customerId'] as String,

      apartmentId: data['apartmentId'] as String,
      apartmentName: data['apartmentName'] as String,

      checkIn: (data['checkIn'] as Timestamp).toDate().toUtc(),

      checkOut: (data['checkOut'] as Timestamp).toDate().toUtc(),

      guests: data['guests'] as int,
      totalNights: data['totalNights'] as int,

      pricePerNight: data['pricePerNight'] as int,
      totalPrice: data['totalPrice'] as int,

      status: data['status'] as String,

      createdAt: data['createdAt'] as Timestamp?,
      updatedAt: data['updatedAt'] as Timestamp?,
    );
  }

  // Chuyển BookingModel thành Map để lưu Firestore
  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,

      'apartmentId': apartmentId,
      'apartmentName': apartmentName,

      'checkIn': Timestamp.fromDate(checkIn),
      'checkOut': Timestamp.fromDate(checkOut),

      'guests': guests,
      'totalNights': totalNights,

      'pricePerNight': pricePerNight,
      'totalPrice': totalPrice,

      'status': status,

      'createdAt': createdAt ?? FieldValue.serverTimestamp(),

      'updatedAt': updatedAt ?? FieldValue.serverTimestamp(),
    };
  }
}
