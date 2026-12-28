import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

import 'admin_dashboard_page.dart';
import 'admin_stands_page.dart';
import 'admin_cashier_page.dart';
import 'admin_finance_page.dart';
import 'admin_profile_page.dart';

class AdminMainPage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;

  const AdminMainPage({super.key, required this.api, required this.onLogout});

  @override
  State<AdminMainPage> createState() => _AdminMainPageState();
}

class _AdminMainPageState extends State<AdminMainPage> {
  int _selectedIndex = 0;

  static const _labels = ['Dashboard', 'Stand', 'Kasir', 'Keuangan', 'Profil'];

  static const _icons = [
    Icons.dashboard_outlined,
    Icons.storefront_outlined,
    Icons.qr_code_scanner_rounded,
    Icons.account_balance_wallet_outlined,
    Icons.person_outline_rounded,
  ];

  static const _selectedIcons = [
    Icons.dashboard_rounded,
    Icons.storefront_rounded,
    Icons.qr_code_scanner_rounded,
    Icons.account_balance_wallet_rounded,
    Icons.person_rounded,
  ];

  // =====================================
  // CHANGE PAGE
  // =====================================

  void _changePage(int index) {
    if (index < 0 || index >= _labels.length) {
      return;
    }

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
        return AdminStandsPage(api: widget.api);

      case 2:
        return AdminCashierPage(api: widget.api);

      case 3:
        return AdminFinancePage(api: widget.api);

      case 4:
        return AdminProfilePage(api: widget.api, onLogout: widget.onLogout);

      default:
        return AdminDashboardPage(
          api: widget.api,

          onOpenStands: () => _changePage(1),

          onOpenCashier: () => _changePage(2),

          onOpenFinance: () => _changePage(3),

          onOpenProfile: () => _changePage(4),
        );
    }
  }

  // =====================================
  // MOBILE NAVIGATION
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

        destinations: [
          for (int i = 0; i < _labels.length; i++)
            NavigationDestination(
              icon: Icon(_icons[i]),

              selectedIcon: Icon(_selectedIcons[i], color: AppColors.primary),

              label: _labels[i],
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

      extended: true,

      minExtendedWidth: 230,

      backgroundColor: AppColors.surface,

      indicatorColor: AppColors.primaryLight,

      selectedIconTheme: const IconThemeData(color: AppColors.primary),

      unselectedIconTheme: const IconThemeData(color: AppColors.textSecondary),

      selectedLabelTextStyle: const TextStyle(
        color: AppColors.primary,

        fontWeight: FontWeight.w700,
      ),

      unselectedLabelTextStyle: const TextStyle(color: AppColors.textSecondary),

      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),

        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,

              decoration: BoxDecoration(
                color: AppColors.primary,

                borderRadius: BorderRadius.circular(17),
              ),

              child: const Icon(
                Icons.admin_panel_settings_outlined,

                size: 32,

                color: Colors.white,
              ),
            ),

            const SizedBox(height: 14),

            const Text(
              'Kantin Untag',

              style: TextStyle(
                color: AppColors.textPrimary,

                fontWeight: FontWeight.w800,

                fontSize: 18,
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Admin Center',

              style: TextStyle(
                color: AppColors.primary,

                fontWeight: FontWeight.w600,

                fontSize: 12,
              ),
            ),

            const SizedBox(height: 12),
          ],
        ),
      ),

      destinations: [
        for (int i = 0; i < _labels.length; i++)
          NavigationRailDestination(
            icon: Icon(_icons[i]),

            selectedIcon: Icon(_selectedIcons[i]),

            label: Text(_labels[i]),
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
            constraints.maxWidth >= 1100 && constraints.maxHeight >= 650;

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
