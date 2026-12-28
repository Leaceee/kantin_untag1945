import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../providers/customer_cart_provider.dart';
import '../../theme/app_colors.dart';

import 'customer_home_page.dart';
import 'customer_cart_page.dart';
import 'customer_orders_page.dart';
import 'customer_profile_page.dart';

class CustomerMainPage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;

  const CustomerMainPage({
    super.key,
    required this.api,
    required this.onLogout,
  });

  @override
  State<CustomerMainPage> createState() => _CustomerMainPageState();
}

class _CustomerMainPageState extends State<CustomerMainPage> {
  int _selectedIndex = 0;

  void _changePage(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CustomerCartProvider>();

    final pages = [
      // =====================================
      // 0. BERANDA
      // =====================================

      CustomerHomePage(
        api: widget.api,
        onLogout: widget.onLogout,
        onOpenCart: () => _changePage(1),
        onOpenProfile: () => _changePage(3),
      ),

      // =====================================
      // 1. KERANJANG
      // =====================================
      CustomerCartPage(onBrowse: () => _changePage(0)),

      // =====================================
      // 2. PESANAN
      // =====================================
      CustomerOrdersPage(api: widget.api, active: _selectedIndex == 2),

      // =====================================
      // 3. PROFIL
      // =====================================
      CustomerProfilePage(
        api: widget.api,
        onLogout: widget.onLogout,
        onOpenOrders: () => _changePage(2),
        active: _selectedIndex == 3,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),

      // =====================================
      // BOTTOM NAVIGATION
      // =====================================
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,

          border: Border(top: BorderSide(color: AppColors.border)),
        ),

        child: NavigationBar(
          selectedIndex: _selectedIndex,

          onDestinationSelected: _changePage,

          destinations: [
            // =====================================
            // BERANDA
            // =====================================

            const NavigationDestination(
              icon: Icon(Icons.home_outlined),

              selectedIcon: Icon(Icons.home_rounded),

              label: 'Beranda',
            ),

            // =====================================
            // KERANJANG
            // =====================================
            NavigationDestination(
              icon: Badge(
                isLabelVisible: cart.totalQuantity > 0,

                backgroundColor: AppColors.primary,

                textColor: AppColors.white,

                label: Text('${cart.totalQuantity}'),

                child: const Icon(Icons.shopping_bag_outlined),
              ),

              selectedIcon: Badge(
                isLabelVisible: cart.totalQuantity > 0,

                backgroundColor: AppColors.primary,

                textColor: AppColors.white,

                label: Text('${cart.totalQuantity}'),

                child: const Icon(Icons.shopping_bag_rounded),
              ),

              label: 'Keranjang',
            ),

            // =====================================
            // PESANAN
            // =====================================
            const NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),

              selectedIcon: Icon(Icons.receipt_long_rounded),

              label: 'Pesanan',
            ),

            // =====================================
            // PROFIL
            // =====================================
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),

              selectedIcon: Icon(Icons.person_rounded),

              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}
