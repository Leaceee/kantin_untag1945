import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

import 'stand_dashboard_page.dart';
import 'stand_products_page.dart';
import 'stand_orders_page.dart';
import 'stand_finance_page.dart';
import 'stand_profile_page.dart';

class StandMainPage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;

  const StandMainPage({super.key, required this.api, required this.onLogout});

  @override
  State<StandMainPage> createState() => _StandMainPageState();
}

class _StandMainPageState extends State<StandMainPage> {
  int _selectedIndex = 0;

  // =====================================
  // CHANGE PAGE
  // =====================================

  void _changePage(int index) {
    if (index < 0 || index > 4) return;

    if (index == _selectedIndex) return;

    setState(() {
      _selectedIndex = index;
    });
  }

  // =====================================
  // PAGE ROUTER
  // =====================================

  Widget _currentPage() {
    switch (_selectedIndex) {
      case 1:
        return StandProductsPage(api: widget.api);

      case 2:
        return StandOrdersPage(api: widget.api);

      case 3:
        return StandFinancePage(api: widget.api);

      case 4:
        return StandProfilePage(api: widget.api, onLogout: widget.onLogout);

      default:
        return StandDashboardPage(
          api: widget.api,

          onOpenProducts: () => _changePage(1),

          onOpenOrders: () => _changePage(2),

          onOpenFinance: () => _changePage(3),

          onOpenProfile: () => _changePage(4),
        );
    }
  }

  // =====================================
  // BOTTOM NAVIGATION
  // =====================================

  Widget _bottomNavigation() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,

        border: Border(top: BorderSide(color: AppColors.border)),
      ),

      child: NavigationBar(
        selectedIndex: _selectedIndex,

        onDestinationSelected: _changePage,

        backgroundColor: AppColors.surface,

        indicatorColor: AppColors.primaryLight,

        elevation: 0,

        height: 72,

        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,

        destinations: const [
          // DASHBOARD

          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),

            selectedIcon: Icon(Icons.dashboard_rounded),

            label: 'Dashboard',
          ),

          // PRODUK
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),

            selectedIcon: Icon(Icons.inventory_2_rounded),

            label: 'Produk',
          ),

          // PESANAN
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),

            selectedIcon: Icon(Icons.receipt_long_rounded),

            label: 'Pesanan',
          ),

          // KEUANGAN
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),

            selectedIcon: Icon(Icons.account_balance_wallet_rounded),

            label: 'Keuangan',
          ),

          // PROFIL
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),

            selectedIcon: Icon(Icons.person_rounded),

            label: 'Profil',
          ),
        ],
      ),
    );
  }

  // =====================================
  // DESKTOP NAVIGATION
  // =====================================

  Widget _desktopNavigation() {
    return NavigationRail(
      selectedIndex: _selectedIndex,

      onDestinationSelected: _changePage,

      backgroundColor: AppColors.surface,

      indicatorColor: AppColors.primaryLight,

      selectedIconTheme: const IconThemeData(color: AppColors.primary),

      unselectedIconTheme: const IconThemeData(color: AppColors.textSecondary),

      selectedLabelTextStyle: const TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.w700,
      ),

      unselectedLabelTextStyle: const TextStyle(color: AppColors.textSecondary),

      extended: true,

      minExtendedWidth: 220,

      leading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),

        child: Column(
          children: [
            Icon(Icons.storefront_rounded, color: AppColors.primary, size: 36),

            SizedBox(height: 12),

            Text(
              'Merchant Center',

              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ],
        ),
      ),

      destinations: const [
        NavigationRailDestination(
          icon: Icon(Icons.dashboard_outlined),

          selectedIcon: Icon(Icons.dashboard_rounded),

          label: Text('Dashboard'),
        ),

        NavigationRailDestination(
          icon: Icon(Icons.inventory_2_outlined),

          selectedIcon: Icon(Icons.inventory_2_rounded),

          label: Text('Produk'),
        ),

        NavigationRailDestination(
          icon: Icon(Icons.receipt_long_outlined),

          selectedIcon: Icon(Icons.receipt_long_rounded),

          label: Text('Pesanan'),
        ),

        NavigationRailDestination(
          icon: Icon(Icons.account_balance_wallet_outlined),

          selectedIcon: Icon(Icons.account_balance_wallet_rounded),

          label: Text('Keuangan'),
        ),

        NavigationRailDestination(
          icon: Icon(Icons.person_outline_rounded),

          selectedIcon: Icon(Icons.person_rounded),

          label: Text('Profil'),
        ),
      ],
    );
  }

  // =====================================
  // BUILD MAIN PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop =
            constraints.maxWidth >= 1100 && constraints.maxHeight >= 600;

        if (isDesktop) {
          return Scaffold(
            backgroundColor: AppColors.background,

            body: Row(
              children: [
                _desktopNavigation(),

                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.border,
                ),

                Expanded(child: _currentPage()),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,

          body: _currentPage(),

          bottomNavigationBar: _bottomNavigation(),
        );
      },
    );
  }
}
