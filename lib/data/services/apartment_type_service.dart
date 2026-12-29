import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/apartment_type_model.dart';

class ApartmentTypeService {
  final CollectionReference<Map<String, dynamic>> _collection =
      FirebaseFirestore.instance.collection('apartmentTypes');

  // Lấy danh sách loại căn hộ theo thời gian thực
  Stream<List<ApartmentTypeModel>> watchApartmentTypes() {
    return _collection.orderBy('name').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => ApartmentTypeModel.fromFirestore(doc))
          .toList();
    });
  }

  // Thêm loại căn hộ
  Future<void> addApartmentType({
    required String name,
    String description = '',
  }) async {
    _validate(name, description);

    final doc = _collection.doc();

    final apartmentType = ApartmentTypeModel(
      id: doc.id,
      name: name.trim(),
      description: description.trim(),
    );

    await doc.set(apartmentType.toMap());
  }

  // Cập nhật loại căn hộ
  Future<void> updateApartmentType({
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

  // Xóa loại căn hộ
  Future<void> deleteApartmentType(String id) async {
    final doc = _collection.doc(id);

    await FirebaseFirestore.instance.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(doc);

      if (!snapshot.exists) {
        throw StateError('Không tìm thấy loại căn hộ.');
      }

      final usageCount = snapshot.data()?['usageCount'] ?? 0;

      if (usageCount is! int || usageCount < 0) {
        throw StateError('Bộ đếm sử dụng không hợp lệ.');
      }

      if (usageCount > 0) {
        throw StateError(
          'Không thể xóa. Loại căn hộ đang được sử dụng '
          'bởi $usageCount căn hộ.',
        );
      }

      transaction.delete(doc);
    });
  }

  // Kiểm tra dữ liệu đầu vào
  void _validate(String name, String description) {
    if (name.trim().isEmpty) {
      throw ArgumentError('Tên loại căn hộ không được để trống.');
    }

    if (name.trim().length > 100) {
      throw ArgumentError('Tên loại căn hộ không vượt quá 100 ký tự.');
    }

    if (description.trim().length > 500) {
      throw ArgumentError('Mô tả không vượt quá 500 ký tự.');
    }
  }

  Future<List<ApartmentTypeModel>> getApartmentTypes() async {
    final snapshot = await _collection
        .orderBy('name')
        .get(const GetOptions(source: Source.server));

    return snapshot.docs
        .map((doc) => ApartmentTypeModel.fromFirestore(doc))
        .toList();
  }
}
