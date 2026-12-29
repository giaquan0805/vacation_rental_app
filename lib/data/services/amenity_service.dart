import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/amenity_model.dart';

class AmenityService {
  final CollectionReference<Map<String, dynamic>> _collection =
      FirebaseFirestore.instance.collection('amenities');

  // Lấy danh sách tiện nghi theo thời gian thực
  Stream<List<AmenityModel>> watchAmenities() {
    return _collection.orderBy('name').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => AmenityModel.fromFirestore(doc))
          .toList();
    });
  }

  // Thêm tiện nghi
  Future<void> addAmenity({
    required String name,
    String description = '',
  }) async {
    _validate(name, description);

    final doc = _collection.doc();

    final amenity = AmenityModel(
      id: doc.id,
      name: name.trim(),
      description: description.trim(),
    );

    await doc.set(amenity.toMap());
  }

  // Cập nhật tiện nghi
  Future<void> updateAmenity({
    required String id,
    required String name,
    String description = '',
  }) async {
    _validate(name, description);

    await _collection.doc(id).update({
      'name': name.trim(),
      'description': description.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Xóa tiện nghi
  Future<void> deleteAmenity(String id) async {
    final doc = _collection.doc(id);

    await FirebaseFirestore.instance.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(doc);

      if (!snapshot.exists) {
        throw StateError('Không tìm thấy tiện nghi.');
      }

      final usageCount = snapshot.data()?['usageCount'] ?? 0;

      if (usageCount is! int || usageCount < 0) {
        throw StateError('Bộ đếm sử dụng không hợp lệ.');
      }

      if (usageCount > 0) {
        throw StateError(
          'Không thể xóa. Tiện nghi đang được sử dụng '
          'bởi $usageCount căn hộ.',
        );
      }

      transaction.delete(doc);
    });
  }

  // Kiểm tra dữ liệu đầu vào
  void _validate(String name, String description) {
    if (name.trim().isEmpty) {
      throw ArgumentError('Tên tiện nghi không được để trống.');
    }

    if (name.trim().length > 100) {
      throw ArgumentError('Tên tiện nghi không vượt quá 100 ký tự.');
    }

    if (description.trim().length > 500) {
      throw ArgumentError('Mô tả không vượt quá 500 ký tự.');
    }
  }

  Future<List<AmenityModel>> getAmenities() async {
    final snapshot = await _collection
        .orderBy('name')
        .get(const GetOptions(source: Source.server));

    return snapshot.docs.map((doc) => AmenityModel.fromFirestore(doc)).toList();
  }
}
