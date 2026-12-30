import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_model.dart';
import '../../../data/services/auth_service.dart';

class CustomerHomeScreen extends StatelessWidget {
  final UserModel user;

  const CustomerHomeScreen({super.key, required this.user});

  Future<void> _logout(BuildContext context) async {
    try {
      await AuthService().logout();

      if (!context.mounted) return;

      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đăng xuất thất bại.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vacation Rental'),
        actions: [
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Xin chào, ${user.fullName}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),

              const SizedBox(height: 8),

              const Text('Khám phá căn hộ nghỉ dưỡng phù hợp với bạn.'),

              const SizedBox(height: 24),

              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),

                  child: Column(
                    children: [
                      Icon(Icons.apartment_outlined, size: 48),

                      SizedBox(height: 12),

                      Text('Trang chủ khách hàng'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
