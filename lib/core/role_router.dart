
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../pages/admin/admin_main_page.dart';
import '../pages/stand/stand_main_page.dart';

class RoleRouter extends StatelessWidget {
  final ApiService api;
  final VoidCallback onLogout;
  final WidgetBuilder customerBuilder;

  const RoleRouter({
    super.key,
    required this.api,
    required this.onLogout,
    required this.customerBuilder,
  });

  @override
  Widget build(BuildContext context) {
    switch (api.role) {
      case 'admin':
        return AdminMainPage(
          api: api,
          onLogout: onLogout,
        );

      case 'stand':
        return StandMainPage(
          api: api,
          onLogout: onLogout,
        );

      case 'mahasiswa':
        return customerBuilder(context);

      default:
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 60,
                  color: Colors.red,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Role pengguna tidak dikenali.',
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: onLogout,
                  child: const Text('Kembali ke Login'),
                ),
              ],
            ),
          ),
        );
    }
  }
}
