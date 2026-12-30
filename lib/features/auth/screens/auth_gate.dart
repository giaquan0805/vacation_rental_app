import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../data/models/user_model.dart';
import '../../../data/services/auth_service.dart';

import '../../admin/screens/admin_dashboard_screen.dart';
import '../../home/screens/customer_home_screen.dart';
import 'login_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final AuthService _authService = AuthService();

  late Future<UserModel?> _sessionFuture;

  @override
  void initState() {
    super.initState();

    _sessionFuture = _restoreSession();
  }

  // Khôi phục phiên đăng nhập
  Future<UserModel?> _restoreSession() async {
    final firebaseUser = await FirebaseAuth.instance.authStateChanges().first;

    // Người dùng chưa đăng nhập
    if (firebaseUser == null) {
      return null;
    }

    try {
      // Kiểm tra lại trạng thái tài khoản trên Firebase Auth
      await firebaseUser.reload();

      // Lấy hồ sơ người dùng từ Firestore
      final user = await _authService.getCurrentUserProfile();

      if (user == null) {
        return null;
      }

      // Kiểm tra trạng thái và vai trò
      if (!user.isActive || (user.role != 'admin' && user.role != 'customer')) {
        await _authService.logout();
        return null;
      }

      return user;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-disabled' ||
          e.code == 'user-not-found' ||
          e.code == 'profile-not-found') {
        await _authService.logout();
        return null;
      }

      rethrow;
    }
  }

  // Thử tải lại phiên đăng nhập
  void _retry() {
    setState(() {
      _sessionFuture = _restoreSession();
    });
  }

  // Đăng xuất khi không thể tải thông tin tài khoản
  Future<void> _logout() async {
    try {
      await _authService.logout();

      if (!mounted) return;

      _retry();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đăng xuất thất bại.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel?>(
      future: _sessionFuture,

      builder: (context, snapshot) {
        // Đang kiểm tra phiên đăng nhập
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Xảy ra lỗi khi tải dữ liệu
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),

                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48),

                    const SizedBox(height: 16),

                    const Text(
                      'Không thể tải thông tin tài khoản. '
                      'Vui lòng kiểm tra kết nối mạng.',
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 24),

                    FilledButton(
                      onPressed: _retry,
                      child: const Text('Thử lại'),
                    ),

                    TextButton(
                      onPressed: _logout,
                      child: const Text('Đăng xuất'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final user = snapshot.data;

        // Chưa đăng nhập
        if (user == null) {
          return const LoginScreen();
        }

        // Điều hướng theo Role
        if (user.role == 'admin') {
          return AdminDashboardScreen(user: user);
        }

        return CustomerHomeScreen(user: user);
      },
    );
  }
}
