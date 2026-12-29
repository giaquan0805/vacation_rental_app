import 'package:cloud_firestore/cloud_firestore.dart';

class ApartmentModel {
  final String id;
  final String name;
  final String description;
  final String address;
  final String city;

  final String apartmentTypeId;
  final List<String> amenityIds;
  final List<String> imageUrls;

  final int pricePerNight;
  final int maxGuests;
  final int bedrooms;
  final int bathrooms;
  final double area;

  final String status;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  ApartmentModel({
    required this.id,
    required this.name,
    required this.description,
    required this.address,
    required this.city,
    required this.apartmentTypeId,
    this.amenityIds = const [],
    this.imageUrls = const [],
    required this.pricePerNight,
    required this.maxGuests,
    required this.bedrooms,
    required this.bathrooms,
    required this.area,
    this.status = 'active',
    this.createdAt,
    this.updatedAt,
  });

  // Chuyển dữ liệu Firestore thành ApartmentModel
  factory ApartmentModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    if (data == null) {
      throw StateError('Apartment not found');
    }

    return ApartmentModel(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      address: data['address'] ?? '',
      city: data['city'] ?? '',
      apartmentTypeId: data['apartmentTypeId'] ?? '',

      amenityIds: List<String>.from(data['amenityIds'] ?? []),

      imageUrls: List<String>.from(data['imageUrls'] ?? []),

      pricePerNight: (data['pricePerNight'] as int?) ?? 0,
      maxGuests: (data['maxGuests'] as int?) ?? 0,
      bedrooms: (data['bedrooms'] as int?) ?? 0,
      bathrooms: (data['bathrooms'] as int?) ?? 0,
      area: (data['area'] as num?)?.toDouble() ?? 0.0,

      status: data['status'] ?? '',
      createdAt: data['createdAt'] as Timestamp?,
      updatedAt: data['updatedAt'] as Timestamp?,
    );
  }

  // Chuyển ApartmentModel thành Map
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'address': address,
      'city': city,
      'apartmentTypeId': apartmentTypeId,
      'amenityIds': amenityIds,
      'imageUrls': imageUrls,
      'pricePerNight': pricePerNight,
      'maxGuests': maxGuests,
      'bedrooms': bedrooms,
      'bathrooms': bathrooms,
      'area': area,
      'status': status,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'updatedAt': updatedAt ?? FieldValue.serverTimestamp(),
    };
  }
}
