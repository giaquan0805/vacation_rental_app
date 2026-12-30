import 'dart:math';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/supabase_config.dart';

class ImageStorageService {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const int maxFileSize = 5000000; // 5 MB

  StorageFileApi get _bucket =>
      _supabase.storage.from(SupabaseConfig.apartmentImagesBucket);

  // Upload hình ảnh căn hộ
  Future<String> uploadImage({
    required XFile image,
    required String apartmentId,
  }) async {
    // Kiểm tra ID căn hộ
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(apartmentId)) {
      throw ArgumentError('ID căn hộ không hợp lệ.');
    }

    // Kiểm tra kích thước file trước khi đọc
    final fileSize = await image.length();

    if (fileSize <= 0) {
      throw ArgumentError('Hình ảnh không hợp lệ.');
    }

    if (fileSize > maxFileSize) {
      throw ArgumentError('Dung lượng ảnh không được vượt quá 5 MB.');
    }

    // Đọc nội dung hình ảnh
    final bytes = await image.readAsBytes();

    if (bytes.isEmpty || bytes.length > maxFileSize) {
      throw ArgumentError('Dung lượng hình ảnh không hợp lệ.');
    }

    // Kiểm tra định dạng ảnh
    final mimeType = _detectMimeType(bytes);

    final extension = switch (mimeType) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw ArgumentError('Định dạng hình ảnh không được hỗ trợ.'),
    };

    // Tạo tên và đường dẫn file
    final fileName = _generateFileName(extension);
    final filePath = '$apartmentId/$fileName';

    // Upload ảnh lên Supabase Storage
    await _bucket.uploadBinary(
      filePath,
      bytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: false),
    );

    // Trả về URL công khai
    return _bucket.getPublicUrl(filePath);
  }

  // Kiểm tra URL có thuộc Storage của căn hộ không
  bool isManagedImageUrl({
    required String imageUrl,
    required String apartmentId,
  }) {
    return _getFilePath(imageUrl: imageUrl, apartmentId: apartmentId) != null;
  }

  // Xóa hình ảnh
  Future<bool> deleteImage({
    required String imageUrl,
    required String apartmentId,
  }) async {
    final filePath = _getFilePath(imageUrl: imageUrl, apartmentId: apartmentId);

    // Không xóa ảnh bên ngoài Storage của căn hộ
    if (filePath == null) {
      return false;
    }

    final deletedFiles = await _bucket.remove([filePath]);

    return deletedFiles.isNotEmpty;
  }

  // Lấy đường dẫn file từ URL
  String? _getFilePath({
    required String imageUrl,
    required String apartmentId,
  }) {
    final uri = Uri.tryParse(imageUrl);
    final projectUri = Uri.parse(SupabaseConfig.url);

    // Kiểm tra URL thuộc đúng Supabase Project
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != projectUri.host ||
        uri.port != projectUri.port) {
      return null;
    }

    final segments = uri.pathSegments;

    // Kiểm tra đúng cấu trúc URL của Storage
    if (segments.length != 7 ||
        segments[0] != 'storage' ||
        segments[1] != 'v1' ||
        segments[2] != 'object' ||
        segments[3] != 'public' ||
        segments[4] != SupabaseConfig.apartmentImagesBucket ||
        segments[5] != apartmentId) {
      return null;
    }

    final fileName = segments[6];

    // Chỉ xử lý tên file được service tạo ra
    if (!RegExp(r'^[a-f0-9]{32}\.(jpg|png|webp)$').hasMatch(fileName)) {
      return null;
    }

    return '$apartmentId/$fileName';
  }

  // Tạo tên file duy nhất
  String _generateFileName(String extension) {
    final random = Random.secure();

    final uniqueId = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();

    return '$uniqueId.$extension';
  }

  // Nhận diện định dạng ảnh dựa trên phần đầu nội dung file
  String _detectMimeType(Uint8List bytes) {
    // JPEG
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }

    // PNG
    const pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

    if (bytes.length >= 8 &&
        List.generate(
          8,
          (index) => index,
        ).every((index) => bytes[index] == pngSignature[index])) {
      return 'image/png';
    }

    // WebP
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }

    throw ArgumentError('Chỉ hỗ trợ hình ảnh JPEG, PNG và WebP.');
  }
}
