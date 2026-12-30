import 'package:material_ui/material_ui.dart';

import '../../../data/models/user_model.dart';
import '../../../data/services/auth_service.dart';

import 'apartment_type_management_screen.dart';
import 'amenity_management_screen.dart';
import 'apartment_management_screen.dart';
import 'booking_management_screen.dart';

class AdminDashboardScreen extends StatelessWidget {
  final UserModel user;

  const AdminDashboardScreen({super.key, required this.user});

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
        title: const Text('Admin Dashboard'),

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

              const Text('Trang quản trị hệ thống'),

              const SizedBox(height: 24),

              // Quản lý loại căn hộ
              Card(
                child: ListTile(
                  leading: const Icon(Icons.category_outlined),

                  title: const Text('Quản lý loại căn hộ'),

                  subtitle: const Text('Thêm, chỉnh sửa và quản lý danh mục'),

                  trailing: const Icon(Icons.chevron_right),

                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            const ApartmentTypeManagementScreen(),
                      ),
                    );
                  },
                ),
              ),

              // Quản lý tiện nghi
              Card(
                child: ListTile(
                  leading: const Icon(Icons.room_service_outlined),

                  title: const Text('Quản lý tiện nghi'),

                  subtitle: const Text('Thêm, chỉnh sửa và quản lý tiện nghi'),

                  trailing: const Icon(Icons.chevron_right),

                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AmenityManagementScreen(),
                      ),
                    );
                  },
                ),
              ),

              // Quản lý căn hộ
              Card(
                child: ListTile(
                  leading: const Icon(Icons.apartment_outlined),

                  title: const Text('Quản lý căn hộ'),

                  subtitle: const Text('Thêm, chỉnh sửa và quản lý căn hộ'),

                  trailing: const Icon(Icons.chevron_right),

                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ApartmentManagementScreen(),
                      ),
                    );
                  },
                ),
              ),

              // Quản lý đơn đặt
              Card(
                child: ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),

                  title: const Text('Quản lý đơn đặt'),

                  subtitle: const Text('Xem và quản lý đơn đặt căn hộ'),

                  trailing: const Icon(Icons.chevron_right),

                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BookingManagementScreen(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
