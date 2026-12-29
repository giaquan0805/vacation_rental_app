import 'package:cloud_firestore/cloud_firestore.dart';

class AmenityModel {
  final String id;
  final String name;
  final String description;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;
  final int usageCount;

  AmenityModel({
    required this.id,
    required this.name,
    this.description = '',
    this.createdAt,
    this.updatedAt,
    this.usageCount = 0,
  });

  // Chuyển dữ liệu Firestore thành AmenityModel
  factory AmenityModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    if (data == null) {
      throw StateError('Amenity not found');
    }

    return AmenityModel(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      createdAt: data['createdAt'] as Timestamp?,
      updatedAt: data['updatedAt'] as Timestamp?,
      usageCount: (data['usageCount'] as int?) ?? 0,
    );
  }

  // Chuyển AmenityModel thành Map
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'updatedAt': updatedAt ?? FieldValue.serverTimestamp(),
      'usageCount': usageCount,
    };
  }
}
