import 'package:cloud_firestore/cloud_firestore.dart';

class ApartmentTypeModel {
  final String id;
  final String name;
  final String description;
  final int usageCount;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  ApartmentTypeModel({
    required this.id,
    required this.name,
    this.description = '',
    this.usageCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory ApartmentTypeModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    if (data == null) {
      throw StateError('Apartment type not found');
    }

    return ApartmentTypeModel(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      usageCount: (data['usageCount'] as int?) ?? 0,
      createdAt: data['createdAt'] as Timestamp?,
      updatedAt: data['updatedAt'] as Timestamp?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'usageCount': usageCount,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'updatedAt': updatedAt ?? FieldValue.serverTimestamp(),
    };
  }
}
