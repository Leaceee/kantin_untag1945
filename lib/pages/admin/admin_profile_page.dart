import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

class AdminProfilePage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;

  const AdminProfilePage({
    super.key,
    required this.api,
    required this.onLogout,
  });

  @override
  State<AdminProfilePage> createState() => _AdminProfilePageState();
}

class _AdminProfilePageState extends State<AdminProfilePage> {
  bool _loggingOut = false;
  bool _dialogOpen = false;

  // =====================================
  // HELPER
  // =====================================

  String _text(dynamic value, [String fallback = '-']) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? fallback : text;
  }

  String get _initials {
    final name = widget.api.name.trim();

    if (name.isEmpty) return 'A';

    final words = name.split(RegExp(r'\s+'));

    return words
        .take(2)
        .map((word) => String.fromCharCode(word.runes.first))
        .join()
        .toUpperCase();
  }

  // =====================================
  // PROFILE HEADER
  // =====================================

  Widget _profileHeader() {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),

          Positioned(
            bottom: -100,
            left: -70,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Column(
                children: [
                  Container(
                    width: 108,
                    height: 108,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.60),
                        width: 2,
                      ),
                    ),
                    child: CircleAvatar(
                      backgroundColor: Colors.white,
                      child: Text(
                        _initials,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    _text(widget.api.name, 'Administrator'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    '@${widget.api.username}',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),

                  const SizedBox(height: 18),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.primary,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Administrator',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Admin Center Kantin Untag',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // REUSABLE SECTION
  // =====================================

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 23),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          ...children,
        ],
      ),
    );
  }

  // =====================================
  // INFORMATION ROW
  // =====================================

  Widget _infoRow({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: AppColors.primary, size: 23),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 6),

                SelectableText(
                  value,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // ACCOUNT INFORMATION
  // =====================================

  Widget _accountInformation() {
    return _section(
      title: 'Informasi Akun',
      icon: Icons.person_outline_rounded,
      children: [
        _infoRow(
          label: 'Nama Administrator',
          value: _text(widget.api.name),
          icon: Icons.person_outline_rounded,
        ),

        const Divider(height: 1),

        _infoRow(
          label: 'Username',
          value: _text(widget.api.username),
          icon: Icons.alternate_email_rounded,
        ),

        const Divider(height: 1),

        _infoRow(
          label: 'ID Akun',
          value: '${widget.api.id}',
          icon: Icons.badge_outlined,
        ),

        const Divider(height: 1),

        _infoRow(
          label: 'Role Akun',
          value: widget.api.role == 'admin'
              ? 'Administrator'
              : _text(widget.api.role),
          icon: Icons.admin_panel_settings_outlined,
        ),

        const Divider(height: 1),

        _infoRow(
          label: 'Metode Login',
          value: 'Username dan Password',
          icon: Icons.lock_outline_rounded,
        ),
      ],
    );
  }

  // =====================================
  // PERMISSION ITEM
  // =====================================

  Widget _permissionItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 23),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          const Icon(
            Icons.check_circle_outline_rounded,
            color: AppColors.successDark,
            size: 21,
          ),
        ],
      ),
    );
  }

  // =====================================
  // ADMIN PERMISSIONS
  // =====================================

  Widget _permissions() {
    return _section(
      title: 'Hak Akses Administrator',
      icon: Icons.shield_outlined,
      children: [
        _permissionItem(
          icon: Icons.dashboard_outlined,
          title: 'Dashboard',
          description: 'Memantau aktivitas dan transaksi seluruh kantin.',
        ),

        const Divider(height: 1),

        _permissionItem(
          icon: Icons.storefront_outlined,
          title: 'Manajemen Stand',
          description: 'Menambahkan stand dan membuat akun penjual.',
        ),

        const Divider(height: 1),

        _permissionItem(
          icon: Icons.point_of_sale_rounded,
          title: 'Kasir Kantin',
          description: 'Menerima dan mengonfirmasi pembayaran tunai.',
        ),

        const Divider(height: 1),

        _permissionItem(
          icon: Icons.analytics_outlined,
          title: 'Laporan Keuangan',
          description: 'Melihat penjualan dan laporan keuangan seluruh stand.',
        ),

        const Divider(height: 1),

        _permissionItem(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Settlement',
          description: 'Mengelola pencairan dan konfirmasi penyerahan dana.',
        ),
      ],
    );
  }

  // =====================================
  // SECURITY INFORMATION
  // =====================================

  Widget _securityInformation() {
    return _section(
      title: 'Keamanan Akun',
      icon: Icons.security_rounded,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.infoLight,
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: AppColors.infoDark,
                size: 24,
              ),

              SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jaga Keamanan Akun',
                      style: TextStyle(
                        color: AppColors.infoDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),

                    SizedBox(height: 7),

                    Text(
                      'Akun administrator memiliki akses terhadap '
                      'transaksi dan keuangan kantin. Jangan '
                      'membagikan password kepada orang lain.',
                      style: TextStyle(
                        color: AppColors.infoDark,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        const Text(
          'Selalu keluar dari akun setelah selesai menggunakan '
          'perangkat bersama.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  // =====================================
  // ABOUT APPLICATION
  // =====================================

  Widget _aboutApplication() {
    return _section(
      title: 'Tentang Aplikasi',
      icon: Icons.info_outline_rounded,
      children: [
        _infoRow(
          label: 'Nama Aplikasi',
          value: 'Kantin Untag',
          icon: Icons.restaurant_rounded,
        ),

        const Divider(height: 1),

        _infoRow(
          label: 'Modul Aplikasi',
          value: 'Admin Center',
          icon: Icons.dashboard_outlined,
        ),

        const Divider(height: 1),

        _infoRow(
          label: 'Instansi',
          value: 'Universitas 17 Agustus 1945 Surabaya',
          icon: Icons.school_outlined,
        ),
      ],
    );
  }

  // =====================================
  // LOGOUT CONFIRMATION
  // =====================================

  Future<void> _logout() async {
    if (_loggingOut || _dialogOpen) return;

    _dialogOpen = true;

    bool confirmed = false;

    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),

            title: Column(
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: const BoxDecoration(
                    color: AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.primary,
                    size: 36,
                  ),
                ),

                const SizedBox(height: 18),

                const Text(
                  'Keluar Akun?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ],
            ),

            content: const Text(
              'Kamu perlu login kembali untuk mengakses '
              'Admin Center Kantin Untag.',
              textAlign: TextAlign.center,
            ),

            actionsAlignment: MainAxisAlignment.center,

            actions: [
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('Batal'),
              ),

              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Keluar'),
              ),
            ],
          );
        },
      );

      confirmed = result == true;
    } finally {
      _dialogOpen = false;
    }

    if (!mounted || !confirmed || _loggingOut) return;

    setState(() {
      _loggingOut = true;
    });

    // Menggunakan callback logout dari main.dart.
    // Jangan melakukan request logout dua kali.

    widget.onLogout();
  }

  // =====================================
  // LOGOUT BUTTON
  // =====================================

  Widget _logoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton.icon(
        onPressed: _loggingOut ? null : _logout,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          side: const BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),

        icon: _loggingOut
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.logout_rounded),

        label: Text(
          _loggingOut ? 'Keluar...' : 'Keluar Akun',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  // =====================================
  // FOOTER
  // =====================================

  Widget _footer() {
    return const Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Kantin ',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Untag',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),

        SizedBox(height: 7),

        Text(
          'Admin Center',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Universitas 17 Agustus 1945 Surabaya',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      ],
    );
  }

  // =====================================
  // RESPONSIVE LAYOUT
  // =====================================

  Widget _profileContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 850;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _profileHeader(),

            const SizedBox(height: 24),

            if (desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _accountInformation(),

                        const SizedBox(height: 18),

                        _securityInformation(),

                        const SizedBox(height: 18),

                        _logoutButton(),
                      ],
                    ),
                  ),

                  const SizedBox(width: 20),

                  Expanded(
                    child: Column(
                      children: [
                        _permissions(),

                        const SizedBox(height: 18),

                        _aboutApplication(),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              _accountInformation(),

              const SizedBox(height: 18),

              _permissions(),

              const SizedBox(height: 18),

              _securityInformation(),

              const SizedBox(height: 18),

              _aboutApplication(),

              const SizedBox(height: 24),

              _logoutButton(),
            ],

            const SizedBox(height: 36),

            _footer(),

            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        title: const Text('Profil Admin'),
      ),

      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: _profileContent(),
            ),
          ),
        ],
      ),
    );
  }
}
