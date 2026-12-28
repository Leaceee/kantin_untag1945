import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

class CustomerProfilePage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;
  final VoidCallback onOpenOrders;
  final bool active;

  const CustomerProfilePage({
    super.key,
    required this.api,
    required this.onLogout,
    required this.onOpenOrders,
    this.active = true,
  });

  @override
  State<CustomerProfilePage> createState() => _CustomerProfilePageState();
}

// =====================================
// MODEL DATA PROFIL
// =====================================

class _ProfileData {
  final Map<String, dynamic> profile;
  final Map<String, dynamic> summary;

  const _ProfileData({required this.profile, required this.summary});
}

// =====================================
// STATE PROFILE PAGE
// =====================================

class _CustomerProfilePageState extends State<CustomerProfilePage> {
  late Future<_ProfileData> _future;

  bool _logoutDialogOpen = false;

  @override
  void initState() {
    super.initState();

    _future = widget.active
        ? _loadProfile()
        : Future.value(const _ProfileData(profile: {}, summary: {}));
  }

  @override
  void didUpdateWidget(covariant CustomerProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.active && !oldWidget.active) {
      _future = _loadProfile();
    }
  }

  // =====================================
  // HELPER DATA
  // =====================================

  Map<String, dynamic> _map(dynamic value) {
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  String _text(dynamic value, [String fallback = '-']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  bool _bool(dynamic value) {
    return value == true ||
        value == 1 ||
        value.toString().toLowerCase() == 'true' ||
        value.toString() == '1';
  }

  num? _number(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];

      if (value == null) continue;

      final number = num.tryParse(value.toString());

      if (number != null && number.isFinite && number >= 0) {
        return number;
      }
    }

    return null;
  }

  String _count(Map<String, dynamic> data, List<String> keys) {
    return _number(data, keys)?.toInt().toString() ?? '-';
  }

  String _rupiah(num? value) {
    if (value == null) return '-';

    return 'Rp${value.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  }

  // =====================================
  // LOAD PROFIL DARI SERVER
  // =====================================

  Future<_ProfileData> _loadProfile() async {
    final response = await widget.api.request('customer_get_profile');

    var result = _map(response);

    if (result['profile'] is! Map && result['data'] is Map) {
      result = _map(result['data']);
    }

    if (result['profile'] is! Map || result['summary'] is! Map) {
      throw const FormatException(
        'Format data profil dari server tidak sesuai.',
      );
    }

    return _ProfileData(
      profile: _map(result['profile']),
      summary: _map(result['summary']),
    );
  }

  // =====================================
  // REFRESH PROFILE
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadProfile();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  // =====================================
  // FORMAT INITIALS
  // =====================================

  String _initials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2);

    if (words.isEmpty) {
      return 'M';
    }

    return words.map((word) {
      return String.fromCharCode(word.runes.first).toUpperCase();
    }).join();
  }

  // =====================================
  // STATUS GOOGLE
  // =====================================

  bool _googleLinked(Map<String, dynamic> profile) {
    if (profile.containsKey('google_linked')) {
      return _bool(profile['google_linked']);
    }

    return _text(profile['google_id'], '').isNotEmpty;
  }

  // =====================================
  // FOTO PROFIL GOOGLE
  // =====================================

  String? _googlePhoto(Map<String, dynamic> profile) {
    if (!_googleLinked(profile)) {
      return null;
    }

    final googleId = _text(profile['google_id'], '');

    if (googleId.isEmpty) {
      return null;
    }

    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      return null;
    }

    for (final provider in firebaseUser.providerData) {
      if (provider.providerId != 'google.com') {
        continue;
      }

      final sameAccount =
          provider.uid == googleId || firebaseUser.uid == googleId;

      if (!sameAccount) continue;

      final photoUrl = provider.photoURL ?? firebaseUser.photoURL;

      final uri = Uri.tryParse(photoUrl ?? '');

      if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
        return uri.toString();
      }
    }

    return null;
  }

  // =====================================
  // AVATAR PROFIL
  // =====================================

  Widget _avatar({required String name, required String? photoUrl}) {
    Widget fallback() {
      return Container(
        alignment: Alignment.center,

        color: Colors.white,

        child: Text(
          _initials(name),

          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 36,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return Container(
      width: 104,
      height: 104,

      padding: const EdgeInsets.all(4),

      decoration: BoxDecoration(
        shape: BoxShape.circle,

        border: Border.all(
          color: Colors.white.withValues(alpha: 0.65),
          width: 2,
        ),
      ),

      child: ClipOval(
        child: photoUrl == null
            ? fallback()
            : Image.network(
                photoUrl,

                width: 96,
                height: 96,

                fit: BoxFit.cover,

                loadingBuilder: (context, child, progress) {
                  if (progress == null) {
                    return child;
                  }

                  return fallback();
                },

                errorBuilder: (context, error, stackTrace) {
                  return fallback();
                },
              ),
      ),
    );
  }

  // =====================================
  // HEADER PROFILE
  // =====================================

  Widget _profileHeader(Map<String, dynamic> profile) {
    final name = _text(profile['name'], widget.api.name);

    final email = _text(profile['email'], '');

    final linked = _googleLinked(profile);

    final photoUrl = _googlePhoto(profile);

    return Container(
      width: double.infinity,

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),

      clipBehavior: Clip.antiAlias,

      child: Stack(
        children: [
          Positioned(
            top: -85,
            right: -60,

            child: Container(
              width: 230,
              height: 230,

              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),

                shape: BoxShape.circle,
              ),
            ),
          ),

          Positioned(
            bottom: -110,
            left: -70,

            child: Container(
              width: 250,
              height: 250,

              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),

                shape: BoxShape.circle,
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),

            child: Center(
              child: Column(
                children: [
                  _avatar(name: name, photoUrl: photoUrl),

                  const SizedBox(height: 20),

                  Text(
                    name,

                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),

                  if (email.isNotEmpty) ...[
                    const SizedBox(height: 8),

                    Text(
                      email,

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),

                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),

                      borderRadius: BorderRadius.circular(30),
                    ),

                    child: const Row(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        Icon(
                          Icons.school_outlined,
                          color: Colors.white,
                          size: 17,
                        ),

                        SizedBox(width: 8),

                        Text(
                          'Mahasiswa UNTAG',

                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  if (linked)
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,

                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          color: Colors.white70,
                          size: 16,
                        ),

                        SizedBox(width: 6),

                        Flexible(
                          child: Text(
                            'Akun Google terhubung',

                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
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
  // SECTION TITLE
  // =====================================

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),

      child: Text(
        title,

        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
  }

  // =====================================
  // STATISTIC CARD
  // =====================================

  Widget _statisticCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color: background,

              borderRadius: BorderRadius.circular(14),
            ),

            child: Icon(icon, color: color, size: 23),
          ),

          const SizedBox(height: 16),

          Text(
            value,

            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            title,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATISTICS GRID
  // =====================================

  Widget _statistics(Map<String, dynamic> summary) {
    final cards = [
      _statisticCard(
        title: 'Total Pesanan',

        value: _count(summary, [
          'total_orders',
          'order_count',
          'total_order',
          'total',
        ]),

        icon: Icons.receipt_long_outlined,

        color: AppColors.primary,
        background: AppColors.primarySoft,
      ),

      _statisticCard(
        title: 'Pesanan Aktif',

        value: _count(summary, ['active_orders', 'active_count', 'active']),

        icon: Icons.schedule_rounded,

        color: AppColors.warningDark,
        background: AppColors.warningLight,
      ),

      _statisticCard(
        title: 'Selesai',

        value: _count(summary, [
          'completed_orders',
          'completed_count',
          'completed',
          'done_orders',
        ]),

        icon: Icons.check_circle_outline_rounded,

        color: AppColors.successDark,
        background: AppColors.successLight,
      ),

      _statisticCard(
        title: 'Dibatalkan / Expired',

        value: _count(summary, [
          'cancelled_orders',
          'canceled_orders',
          'cancelled_count',
          'cancelled',
          'failed_orders',
        ]),

        icon: Icons.cancel_outlined,

        color: AppColors.textSecondary,
        background: AppColors.background,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680
            ? 4
            : constraints.maxWidth < 280
            ? 1
            : 2;

        final itemWidth = (constraints.maxWidth - (columns - 1) * 12) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,

          children: [
            for (final card in cards) SizedBox(width: itemWidth, child: card),
          ],
        );
      },
    );
  }

  // =====================================
  // TOTAL PENGELUARAN
  // =====================================

  Widget _spendingCard(Map<String, dynamic> summary) {
    final totalSpent = _number(summary, [
      'total_spent',
      'total_spending',
      'total_paid_amount',
      'paid_amount',
      'paid_total',
      'total_paid',
      'total_expense',
    ]);

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: AppColors.border),
      ),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const Text(
                  'Total Pengeluaran',

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 10),

                FittedBox(
                  fit: BoxFit.scaleDown,

                  alignment: Alignment.centerLeft,

                  child: Text(
                    _rupiah(totalSpent),

                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Berdasarkan transaksi lunas',

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          Container(
            width: 62,
            height: 62,

            decoration: BoxDecoration(
              color: AppColors.primarySoft,

              borderRadius: BorderRadius.circular(18),
            ),

            child: const Icon(
              Icons.account_balance_wallet_outlined,
              color: AppColors.primary,
              size: 31,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // FORMAT TANGGAL BERGABUNG
  // =====================================

  String _joinedDate(dynamic value) {
    final raw = _text(value, '');

    final date = DateTime.tryParse(raw);

    if (date == null) {
      return raw.isEmpty ? '-' : raw;
    }

    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    return '${date.day} '
        '${months[date.month - 1]} '
        '${date.year}';
  }

  // =====================================
  // ACCOUNT INFORMATION ROW
  // =====================================

  Widget _accountRow({
    required String title,
    required String value,
    required IconData icon,
    Color valueColor = AppColors.textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),

      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,

            decoration: BoxDecoration(
              color: AppColors.primarySoft,

              borderRadius: BorderRadius.circular(13),
            ),

            child: Icon(icon, color: AppColors.primary, size: 21),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  title,

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 5),

                SelectableText(
                  value,

                  style: TextStyle(
                    color: valueColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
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
  // ACCOUNT INFORMATION CARD
  // =====================================

  Widget _accountInformation(Map<String, dynamic> profile) {
    final linked = _googleLinked(profile);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),

      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        children: [
          _accountRow(
            title: 'Nama Lengkap',

            value: _text(profile['name'], widget.api.name),

            icon: Icons.person_outline_rounded,
          ),

          const Divider(height: 1),

          _accountRow(
            title: 'Alamat Email',

            value: _text(profile['email'], 'Belum tersedia'),

            icon: Icons.mail_outline_rounded,
          ),

          const Divider(height: 1),

          _accountRow(
            title: 'Username',

            value: _text(profile['username'], 'Belum tersedia'),

            icon: Icons.alternate_email_rounded,
          ),

          const Divider(height: 1),

          _accountRow(
            title: 'Role Akun',

            value: 'Mahasiswa',

            icon: Icons.school_outlined,
          ),

          const Divider(height: 1),

          _accountRow(
            title: 'Akun Google',

            value: linked ? 'Terhubung' : 'Tidak terhubung',

            valueColor: linked
                ? AppColors.successDark
                : AppColors.textSecondary,

            icon: Icons.verified_user_outlined,
          ),

          const Divider(height: 1),

          _accountRow(
            title: 'Bergabung Sejak',

            value: _joinedDate(profile['created_at']),

            icon: Icons.calendar_today_outlined,
          ),
        ],
      ),
    );
  }

  // =====================================
  // MENU ACTION
  // =====================================

  Widget _menuAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),

        side: const BorderSide(color: AppColors.border),
      ),

      child: InkWell(
        onTap: onTap,

        borderRadius: BorderRadius.circular(18),

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,

                decoration: BoxDecoration(
                  color: AppColors.primarySoft,

                  borderRadius: BorderRadius.circular(14),
                ),

                child: Icon(icon, color: AppColors.primary, size: 24),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      title,

                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      subtitle,

                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // DIALOG LOGOUT
  // =====================================

  Future<void> _confirmLogout() async {
    if (_logoutDialogOpen) return;

    _logoutDialogOpen = true;

    bool? confirmed;

    try {
      confirmed = await showDialog<bool>(
        context: context,

        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),

            title: Column(
              children: [
                Container(
                  width: 70,
                  height: 70,

                  decoration: const BoxDecoration(
                    color: AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),

                  child: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.primary,
                    size: 32,
                  ),
                ),

                const SizedBox(height: 18),

                const Text(
                  'Keluar Akun?',

                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),

            content: const Text(
              'Kamu perlu masuk kembali untuk '
              'menggunakan Kantin Untag.',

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

              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },

                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,

                  foregroundColor: Colors.white,
                ),

                child: const Text('Keluar'),
              ),
            ],
          );
        },
      );
    } finally {
      _logoutDialogOpen = false;
    }

    if (!mounted || confirmed != true) {
      return;
    }

    // Gunakan sistem logout dari main.dart.
    // Jangan membuat logout Firebase terpisah.

    widget.onLogout();
  }

  // =====================================
  // LOGOUT BUTTON
  // =====================================

  Widget _logoutButton() {
    return SizedBox(
      width: double.infinity,

      child: OutlinedButton.icon(
        onPressed: _confirmLogout,

        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,

          backgroundColor: AppColors.surface,

          minimumSize: const Size(0, 54),

          side: const BorderSide(color: AppColors.primary),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),

        icon: const Icon(Icons.logout_rounded),

        label: const Text(
          'Keluar Akun',

          style: TextStyle(fontWeight: FontWeight.w700),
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
        Text(
          'Kantin Untag',

          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),

        SizedBox(height: 6),

        Text(
          'Universitas 17 Agustus 1945 Surabaya',

          textAlign: TextAlign.center,

          style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),

        SizedBox(height: 6),

        Text(
          'Pesan. Ambil. Nikmati.',

          style: TextStyle(color: AppColors.textDisabled, fontSize: 11),
        ),
      ],
    );
  }

  // =====================================
  // ERROR STATE
  // =====================================

  Widget _errorState(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: Column(
          children: [
            Container(
              width: 100,
              height: 100,

              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),

              child: const Icon(
                Icons.cloud_off_outlined,
                color: AppColors.primary,
                size: 48,
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Gagal Memuat Profil',

              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 10),

            Text(
              message.replaceFirst('Exception: ', ''),

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed: _refresh,

              icon: const Icon(Icons.refresh_rounded),

              label: const Text('Coba Lagi'),
            ),

            const SizedBox(height: 12),

            TextButton(
              onPressed: _confirmLogout,
              child: const Text('Keluar Akun'),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // AKTIVITAS PROFIL
  // =====================================

  Widget _activityContent(Map<String, dynamic> summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        _sectionTitle('Aktivitas Saya'),

        _statistics(summary),

        const SizedBox(height: 16),

        _spendingCard(summary),

        const SizedBox(height: 20),

        _menuAction(
          title: 'Riwayat Pesanan',

          subtitle: 'Lihat transaksi dan status pesananmu',

          icon: Icons.history_rounded,

          onTap: widget.onOpenOrders,
        ),
      ],
    );
  }

  // =====================================
  // INFORMASI DAN PENGATURAN AKUN
  // =====================================

  Widget _accountContent(Map<String, dynamic> profile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        _sectionTitle('Informasi Akun'),

        _accountInformation(profile),

        const SizedBox(height: 28),

        _sectionTitle('Pengaturan'),

        _logoutButton(),
      ],
    );
  }

  // =====================================
  // RESPONSIVE PROFILE LAYOUT
  // =====================================

  Widget _profileContent(_ProfileData data) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _profileHeader(data.profile),

            const SizedBox(height: 28),

            if (isDesktop)
              // DESKTOP LAYOUT
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Expanded(child: _activityContent(data.summary)),

                  const SizedBox(width: 24),

                  Expanded(child: _accountContent(data.profile)),
                ],
              )
            else ...[
              // MOBILE LAYOUT

              _activityContent(data.summary),

              const SizedBox(height: 28),

              _accountContent(data.profile),
            ],

            const SizedBox(height: 36),

            _footer(),

            const SizedBox(height: 16),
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

        title: const Text('Profil Saya'),

        actions: [
          IconButton(
            tooltip: 'Perbarui Profil',

            onPressed: _refresh,

            icon: const Icon(Icons.refresh_rounded),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: FutureBuilder<_ProfileData>(
        future: _future,

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _errorState(snapshot.error.toString());
          }

          final data = snapshot.data;

          if (data == null) {
            return _errorState('Data profil belum tersedia.');
          }

          if (!widget.active && data.profile.isEmpty) {
            return const SizedBox.shrink();
          }

          return RefreshIndicator(
            onRefresh: _refresh,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),

                    child: _profileContent(data),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
