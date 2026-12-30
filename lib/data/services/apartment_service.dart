import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'image_storage_service.dart';
import '../models/apartment_model.dart';

class ApartmentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _apartments =>
      _firestore.collection('apartments');

  CollectionReference<Map<String, dynamic>> get _apartmentTypes =>
      _firestore.collection('apartmentTypes');

  CollectionReference<Map<String, dynamic>> get _amenities =>
      _firestore.collection('amenities');

  // Tạo trước ID căn hộ
  String createApartmentId() {
    return _apartments.doc().id;
  }

  // Lấy danh sách căn hộ theo thời gian thực (Admin)
  Stream<List<ApartmentModel>> watchApartments() {
    return _apartments.orderBy('name').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => ApartmentModel.fromFirestore(doc))
          .toList();
    });
  }

  // Lấy danh sách căn hộ đang hoạt động (Customer)
  Stream<List<ApartmentModel>> watchActiveApartments() {
    return _apartments.where('status', isEqualTo: 'active').snapshots().map((
      snapshot,
    ) {
      final apartments = snapshot.docs
          .map((doc) => ApartmentModel.fromFirestore(doc))
          .toList();

      apartments.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

      return apartments;
    });
  }

  // Thêm căn hộ
  Future<void> addApartment(ApartmentModel apartment) async {
    _validate(apartment);

    final apartmentRef = apartment.id.isEmpty
        ? _apartments.doc()
        : _apartments.doc(apartment.id);

    await _firestore.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(apartmentRef);

      if (snapshot.exists) {
        throw StateError('ID căn hộ đã tồn tại.');
      }

      // Danh sách Document cần tăng usageCount
      final changes = <DocumentReference<Map<String, dynamic>>, int>{
        _apartmentTypes.doc(apartment.apartmentTypeId): 1,

        for (final id in apartment.amenityIds) _amenities.doc(id): 1,
      };

      await _updateUsageCounts(transaction, changes);

      // Lưu căn hộ mới
      transaction.set(apartmentRef, _prepareData(apartment, isCreate: true));
    });
  }

  // Cập nhật căn hộ
  Future<void> updateApartment(
    ApartmentModel apartment, {
    List<String>? expectedImageUrls,
  }) async {
    _validate(apartment);

    final apartmentRef = _apartments.doc(apartment.id);

    await _firestore.runTransaction<void>((transaction) async {
      // Đọc dữ liệu căn hộ cũ
      final snapshot = await transaction.get(apartmentRef);

      if (!snapshot.exists) {
        throw StateError('Không tìm thấy căn hộ.');
      }

      final oldApartment = ApartmentModel.fromFirestore(snapshot);

      // Kiểm tra hình ảnh có bị thay đổi bởi lần chỉnh sửa khác không
      if (expectedImageUrls != null &&
          !listEquals(oldApartment.imageUrls, expectedImageUrls)) {
        throw StateError(
          'Hình ảnh căn hộ đã thay đổi. '
          'Vui lòng mở lại form và thử lại.',
        );
      }

      final changes = <DocumentReference<Map<String, dynamic>>, int>{};

      // Kiểm tra thay đổi loại căn hộ
      if (oldApartment.apartmentTypeId != apartment.apartmentTypeId) {
        changes[_apartmentTypes.doc(oldApartment.apartmentTypeId)] = -1;

        changes[_apartmentTypes.doc(apartment.apartmentTypeId)] = 1;
      } else {
        // Loại căn hộ không thay đổi, chỉ kiểm tra tồn tại
        changes[_apartmentTypes.doc(apartment.apartmentTypeId)] = 0;
      }

      // Chuyển danh sách tiện nghi thành Set
      final oldAmenityIds = oldApartment.amenityIds.toSet();
      final newAmenityIds = apartment.amenityIds.toSet();

      // Các tiện nghi bị loại bỏ
      final removedAmenities = oldAmenityIds.difference(newAmenityIds);

      for (final id in removedAmenities) {
        changes[_amenities.doc(id)] = -1;
      }

      // Các tiện nghi được thêm hoặc giữ nguyên
      for (final id in newAmenityIds) {
        changes[_amenities.doc(id)] = oldAmenityIds.contains(id) ? 0 : 1;
      }

      await _updateUsageCounts(transaction, changes);

      // Cập nhật thông tin căn hộ
      transaction.update(
        apartmentRef,
        _prepareData(apartment, isCreate: false),
      );
    });
  }

  // Xóa căn hộ
  // Xóa căn hộ và hình ảnh liên quan
  // Xóa căn hộ và hình ảnh liên quan
  Future<int> deleteApartment(String id) async {
    final apartmentRef = _apartments.doc(id);

    // Document ghi nhận lịch sử đặt căn hộ
    final guardRef = _firestore.collection('apartmentBookingGuards').doc(id);

    // Xóa dữ liệu căn hộ trước, đồng thời lấy danh sách ảnh
    final imageUrls = await _firestore.runTransaction<List<String>>((
      transaction,
    ) async {
      final snapshot = await transaction.get(apartmentRef);

      if (!snapshot.exists) {
        throw StateError('Không tìm thấy căn hộ.');
      }

      // Kiểm tra căn hộ đã có lịch sử đặt phòng hay chưa
      final guardSnapshot = await transaction.get(guardRef);

      if (guardSnapshot.exists) {
        throw StateError(
          'Không thể xóa căn hộ đã có lịch sử đặt phòng. '
          'Bạn có thể chuyển căn hộ sang trạng thái ngừng hoạt động.',
        );
      }

      final apartment = ApartmentModel.fromFirestore(snapshot);

      // Giảm usageCount của các dữ liệu liên quan
      final changes = <DocumentReference<Map<String, dynamic>>, int>{
        _apartmentTypes.doc(apartment.apartmentTypeId): -1,

        for (final amenityId in apartment.amenityIds.toSet())
          _amenities.doc(amenityId): -1,
      };

      await _updateUsageCounts(transaction, changes);

      // Xóa căn hộ
      transaction.delete(apartmentRef);

      // Trả về danh sách URL ảnh sau khi Transaction thành công
      return apartment.imageUrls.toList();
    });

    // Xóa hình ảnh sau khi Firestore đã thành công
    final imageStorageService = ImageStorageService();

    int failedCount = 0;

    for (final imageUrl in imageUrls.toSet()) {
      // Bỏ qua những ảnh không thuộc Storage của căn hộ
      if (!imageStorageService.isManagedImageUrl(
        imageUrl: imageUrl,
        apartmentId: id,
      )) {
        continue;
      }

      try {
        final deleted = await imageStorageService.deleteImage(
          imageUrl: imageUrl,
          apartmentId: id,
        );

        if (!deleted) {
          failedCount++;
        }
      } catch (_) {
        failedCount++;
      }
    }

    return failedCount;
  }

  // Xử lý tăng giảm usageCount
  Future<void> _updateUsageCounts(
    Transaction transaction,
    Map<DocumentReference<Map<String, dynamic>>, int> changes,
  ) async {
    final newCounts = <DocumentReference<Map<String, dynamic>>, int>{};

    // Đọc toàn bộ dữ liệu trước khi thực hiện ghi
    for (final entry in changes.entries) {
      final snapshot = await transaction.get(entry.key);

      if (!snapshot.exists) {
        throw StateError('Dữ liệu liên quan không tồn tại: ${entry.key.path}');
      }

      final oldCount = snapshot.data()?['usageCount'] ?? 0;

      if (oldCount is! int || oldCount < 0) {
        throw StateError('Bộ đếm sử dụng không hợp lệ.');
      }

      final newCount = oldCount + entry.value;

      if (newCount < 0) {
        throw StateError('Bộ đếm sử dụng không thể âm.');
      }

      // Chỉ ghi khi bộ đếm thực sự thay đổi
      if (entry.value != 0) {
        newCounts[entry.key] = newCount;
      }
    }

    // Cập nhật các bộ đếm
    for (final entry in newCounts.entries) {
      transaction.update(entry.key, {
        'usageCount': entry.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // Chuẩn bị dữ liệu trước khi lưu
  Map<String, dynamic> _prepareData(
    ApartmentModel apartment, {
    required bool isCreate,
  }) {
    final data = apartment.toMap();

    data['name'] = apartment.name.trim();
    data['description'] = apartment.description.trim();
    data['address'] = apartment.address.trim();
    data['city'] = apartment.city.trim();

    data['imageUrls'] = apartment.imageUrls.map((url) => url.trim()).toList();

    data['updatedAt'] = FieldValue.serverTimestamp();

    if (isCreate) {
      data['createdAt'] = FieldValue.serverTimestamp();
    } else {
      data.remove('createdAt');
    }

    return data;
  }

  // Kiểm tra dữ liệu đầu vào
  void _validate(ApartmentModel apartment) {
    if (apartment.name.trim().isEmpty) {
      throw ArgumentError('Tên căn hộ không được để trống.');
    }

    if (apartment.name.trim().length > 100) {
      throw ArgumentError('Tên căn hộ không vượt quá 100 ký tự.');
    }

    if (apartment.address.trim().isEmpty) {
      throw ArgumentError('Địa chỉ không được để trống.');
    }

    if (apartment.city.trim().isEmpty) {
      throw ArgumentError('Tỉnh/thành phố không được để trống.');
    }

    if (apartment.apartmentTypeId.isEmpty ||
        apartment.apartmentTypeId.contains('/')) {
      throw ArgumentError('Vui lòng chọn loại căn hộ hợp lệ.');
    }

    if (apartment.pricePerNight <= 0) {
      throw ArgumentError('Giá thuê phải lớn hơn 0.');
    }

    if (apartment.maxGuests <= 0) {
      throw ArgumentError('Số khách tối đa phải lớn hơn 0.');
    }

    if (apartment.bedrooms < 0) {
      throw ArgumentError('Số phòng ngủ không hợp lệ.');
    }

    if (apartment.bathrooms <= 0) {
      throw ArgumentError('Số phòng tắm phải lớn hơn 0.');
    }

    if (!apartment.area.isFinite || apartment.area <= 0) {
      throw ArgumentError('Diện tích phải lớn hơn 0.');
    }

    if (!['active', 'inactive', 'maintenance'].contains(apartment.status)) {
      throw ArgumentError('Trạng thái căn hộ không hợp lệ.');
    }

    if (apartment.amenityIds.toSet().length != apartment.amenityIds.length) {
      throw ArgumentError('Danh sách tiện nghi bị trùng lặp.');
    }

    for (final id in apartment.amenityIds) {
      if (id.isEmpty || id.contains('/')) {
        throw ArgumentError('ID tiện nghi không hợp lệ.');
      }
    }

    for (final imageUrl in apartment.imageUrls) {
      final uri = Uri.tryParse(imageUrl.trim());

      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw ArgumentError('URL hình ảnh phải là HTTPS hợp lệ.');
      }
    }
  }

  // Đọc URL hình ảnh trực tiếp từ Firestore Server
  Future<List<String>?> readImageUrlsFromServer(String id) async {
    final snapshot = await _apartments
        .doc(id)
        .get(const GetOptions(source: Source.server));

    if (!snapshot.exists) {
      return null;
    }

    return List<String>.from(snapshot.data()?['imageUrls'] ?? []);
  }

  // Theo dõi thông tin chi tiết của một căn hộ
  Stream<ApartmentModel?> watchApartmentById(String id) {
    return _apartments.doc(id).snapshots().map((snapshot) {
      if (!snapshot.exists) {
        return null;
      }

      return ApartmentModel.fromFirestore(snapshot);
    });
  }
}
