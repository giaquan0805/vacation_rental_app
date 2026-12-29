import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Đăng ký tài khoản
  Future<UserModel> register({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
  }) async {
    // Tạo tài khoản trong Firebase Authentication
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final firebaseUser = credential.user!;

    // Khởi tạo UserModel
    final user = UserModel(
      uid: firebaseUser.uid,
      fullName: fullName.trim(),
      email: firebaseUser.email ?? email.trim(),
      phone: phone.trim(),
      role: 'customer',
      isActive: true,
    );

    // Lưu thông tin người dùng vào Firestore
    try {
      await _firestore.collection('users').doc(user.uid).set(user.toMap());

      return user;
    } catch (_) {
      // Cố gắng xóa tài khoản vừa tạo nếu lưu hồ sơ thất bại
      try {
        await firebaseUser.delete();
      } catch (_) {
        await _auth.signOut();
      }

      rethrow;
    }
  }

  // Đăng nhập
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    try {
      final user = await getUserProfile(credential.user!.uid);

      // Kiểm tra tài khoản bị khóa
      if (!user.isActive) {
        throw FirebaseAuthException(
          code: 'account-inactive',
          message: 'Tài khoản của bạn đã bị khóa.',
        );
      }

      // Kiểm tra vai trò hợp lệ
      if (user.role != 'admin' && user.role != 'customer') {
        throw FirebaseAuthException(
          code: 'invalid-role',
          message: 'Vai trò tài khoản không hợp lệ.',
        );
      }

      return user;
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  // Lấy thông tin người dùng theo UID
  Future<UserModel> getUserProfile(String uid) async {
    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.server));

    if (!doc.exists) {
      throw FirebaseAuthException(
        code: 'profile-not-found',
        message: 'Không tìm thấy thông tin người dùng.',
      );
    }

    return UserModel.fromFirestore(doc);
  }

  // Lấy thông tin người dùng hiện tại
  Future<UserModel?> getCurrentUserProfile() async {
    final firebaseUser = _auth.currentUser;

    if (firebaseUser == null) {
      return null;
    }

    return getUserProfile(firebaseUser.uid);
  }

  // Đăng xuất
  Future<void> logout() async {
    await _auth.signOut();
  }

  // Quên mật khẩu
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }
}
