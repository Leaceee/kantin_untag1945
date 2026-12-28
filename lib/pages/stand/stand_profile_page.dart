import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/product_image_url.dart';
import '../../widgets/checkout_components.dart';

class StandProfilePage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;

  const StandProfilePage({
    super.key,
    required this.api,
    required this.onLogout,
  });

  @override
  State<StandProfilePage> createState() => _StandProfilePageState();
}

class _StandProfilePageState extends State<StandProfilePage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  Map<String, dynamic>? _stand;

  bool? _isOpen;

  bool _loading = false;
  bool _saving = false;
  bool _logoutDialogOpen = false;

  String? _error;

  bool get _locked => _loading || _saving;

  // =====================================
  // INITIAL STATE
  // =====================================

  @override
  void initState() {
    super.initState();

    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();

    super.dispose();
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

  bool? _bool(dynamic value) {
    final text = value.toString().toLowerCase();

    if (text == '1' || text == 'true') {
      return true;
    }

    if (text == '0' || text == 'false') {
      return false;
    }

    return null;
  }

  String _formatTime(dynamic value) {
    final raw = _text(value, '');

    if (raw.isEmpty) return 'Belum diatur';

    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw);

    if (match == null) return raw;

    return '${match.group(1)!.padLeft(2, '0')}'
        ':${match.group(2)} WIB';
  }

  // =====================================
  // UNSAVED CHANGES
  // =====================================

  bool get _hasChanges {
    final stand = _stand;

    if (stand == null) return false;

    return _nameController.text.trim() != _text(stand['name'], '') ||
        _descriptionController.text.trim() != _text(stand['description'], '') ||
        _isOpen != _bool(stand['is_open']);
  }

  // =====================================
  // SNACKBAR
  // =====================================

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  // =====================================
  // KONFIRMASI
  // =====================================

  Future<bool> _confirm({
    required String title,
    required String message,
    required String buttonLabel,
    required IconData icon,
  }) async {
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
                width: 72,
                height: 72,

                decoration: const BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),

                child: Icon(icon, color: AppColors.primary, size: 34),
              ),

              const SizedBox(height: 18),

              Text(
                title,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),

          content: Text(message, textAlign: TextAlign.center),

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

              child: Text(buttonLabel),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // =====================================
  // REQUEST PROFILE STAND
  // =====================================

  Future<Map<String, dynamic>> _fetchProfile() async {
    final result = await widget.api.request('stand_get_profile');

    var profile = _map(result);

    if (profile['data'] is Map &&
        profile['id'] == null &&
        profile['stand_id'] == null) {
      profile = _map(profile['data']);
    }

    if (profile['stand'] is Map) {
      profile = _map(profile['stand']);
    } else if (profile['profile'] is Map) {
      profile = _map(profile['profile']);
    }

    final id = int.tryParse((profile['id'] ?? profile['stand_id']).toString());

    if (id == null || id < 1 || profile['name'] == null) {
      throw const FormatException('Format profil stand tidak sesuai.');
    }

    return profile;
  }

  // =====================================
  // APPLY DATA PROFILE
  // =====================================

  void _applyProfile(Map<String, dynamic> profile) {
    _nameController.text = _text(profile['name'], '');

    _descriptionController.text = _text(profile['description'], '');

    setState(() {
      _stand = profile;
      _isOpen = _bool(profile['is_open']);
      _error = null;
    });
  }

  // =====================================
  // LOAD PROFILE
  // =====================================

  Future<void> _loadProfile() async {
    if (!mounted || _locked) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await _fetchProfile();

      if (!mounted) return;

      _applyProfile(profile);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =====================================
  // REFRESH PROFILE
  // =====================================

  Future<void> _refresh() async {
    if (_locked) return;

    if (_hasChanges) {
      final confirmed = await _confirm(
        title: 'Muat Ulang Profil?',

        message:
            'Perubahan yang belum disimpan '
            'akan dibatalkan.',

        buttonLabel: 'Muat Ulang',

        icon: Icons.refresh_rounded,
      );

      if (!mounted || !confirmed) return;
    }

    await _loadProfile();
  }

  // =====================================
  // SAVE PROFILE
  // =====================================

  Future<void> _saveProfile() async {
    if (_locked || _stand == null || !_hasChanges) {
      return;
    }

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    final isOpen = _isOpen;

    if (isOpen == null) {
      _message(
        'Status operasional belum diketahui. '
        'Silakan refresh profil.',
      );

      return;
    }

    FocusScope.of(context).unfocus();

    final previousOpen = _bool(_stand?['is_open']);

    final statusChanged = previousOpen != isOpen;

    final String message;

    if (statusChanged && isOpen) {
      message =
          'Stand akan dibuka kembali dan dapat '
          'menerima pesanan baru jika diizinkan '
          'oleh sistem.';
    } else if (statusChanged && !isOpen) {
      message =
          'Stand akan ditutup untuk pesanan baru. '
          'Pesanan yang sudah masuk tetap perlu '
          'diselesaikan.';
    } else {
      message = 'Simpan perubahan informasi stand kamu?';
    }

    final confirmed = await _confirm(
      title: 'Simpan Perubahan?',
      message: message,
      buttonLabel: 'Simpan',
      icon: Icons.save_outlined,
    );

    if (!mounted || !confirmed || _locked) {
      return;
    }

    final requestedName = _nameController.text.trim();

    final requestedDescription = _descriptionController.text.trim();

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.api.request(
        'stand_update_profile',

        data: {
          'name': requestedName,
          'description': requestedDescription,
          'is_open': isOpen,
        },
      );

      // Ambil ulang data dari server.
      // Jangan hanya mengubah status di Flutter.

      final updated = await _fetchProfile();

      if (!mounted) return;

      _applyProfile(updated);

      final matches =
          _text(updated['name'], '') == requestedName &&
          _text(updated['description'], '') == requestedDescription &&
          _bool(updated['is_open']) == isOpen;

      _message(
        matches
            ? 'Profil stand berhasil diperbarui.'
            : 'Profil dimuat ulang. Periksa kembali '
                  'perubahan yang diterapkan server.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });

      _message(
        'Perubahan belum berhasil dipastikan. '
        'Silakan periksa kembali profil.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // =====================================
  // FALLBACK FOTO STAND
  // =====================================

  Widget _fallbackImage() {
    return const ColoredBox(
      color: Colors.white,

      child: Center(
        child: Icon(
          Icons.storefront_rounded,
          color: AppColors.primary,
          size: 52,
        ),
      ),
    );
  }

  // =====================================
  // FOTO STAND
  // =====================================

  Widget _standImage(Map<String, dynamic> stand) {
    final imageUrl = _text(stand['image_url'], '');

    return Container(
      width: 110,
      height: 110,

      padding: const EdgeInsets.all(4),

      decoration: BoxDecoration(
        shape: BoxShape.circle,

        border: Border.all(
          color: Colors.white.withValues(alpha: 0.60),

          width: 2,
        ),
      ),

      child: ClipOval(
        child: imageUrl.isEmpty
            ? _fallbackImage()
            : Image.network(
                resolveProductImage(imageUrl),

                fit: BoxFit.cover,

                loadingBuilder: (context, child, progress) {
                  return progress == null ? child : _fallbackImage();
                },

                errorBuilder: (context, error, stackTrace) {
                  return _fallbackImage();
                },
              ),
      ),
    );
  }

  // =====================================
  // STATUS ADMIN BADGE
  // =====================================

  Widget _activeBadge(Map<String, dynamic> stand) {
    final active = _bool(stand['is_active']);

    final color = active == null
        ? AppColors.textSecondary
        : active
        ? AppColors.successDark
        : AppColors.error;

    final label = active == null
        ? 'Status aktivasi belum diketahui'
        : active
        ? 'Stand Aktif'
        : 'Stand Nonaktif';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            active == true
                ? Icons.verified_outlined
                : Icons.info_outline_rounded,

            color: color,
            size: 17,
          ),

          const SizedBox(width: 7),

          Flexible(
            child: Text(
              label,

              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // PROFILE HEADER
  // =====================================

  Widget _profileHeader(Map<String, dynamic> stand) {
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
            top: -85,
            right: -65,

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
                  _standImage(stand),

                  const SizedBox(height: 18),

                  Text(
                    'STAND ${_text(stand['stand_number'])}',

                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    _text(stand['name']),

                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Merchant Center Kantin Untag',

                    textAlign: TextAlign.center,

                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),

                  const SizedBox(height: 18),

                  _activeBadge(stand),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // NOTICE COMPONENT
  // =====================================

  Widget _notice({
    required String message,
    required Color color,
    required Color background,
    IconData icon = Icons.info_outline_rounded,
  }) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: color, size: 21),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,

              style: TextStyle(color: color, fontSize: 12, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATUS OPERASIONAL
  // =====================================

  Widget _operationalSection() {
    final active = _bool(_stand?['is_active']);

    final canChange = !_locked && active != false && _isOpen != null;

    final color = _isOpen == null
        ? AppColors.textSecondary
        : _isOpen == true
        ? AppColors.successDark
        : AppColors.error;

    final label = _isOpen == null
        ? 'Status belum diketahui'
        : _isOpen == true
        ? 'Stand Buka'
        : 'Stand Tutup';

    return CheckoutSection(
      title: 'Pengaturan Operasional',

      icon: Icons.settings_outlined,

      children: [
        Container(
          padding: const EdgeInsets.all(14),

          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),

            borderRadius: BorderRadius.circular(16),
          ),

          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,

                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),

                  borderRadius: BorderRadius.circular(12),
                ),

                child: Icon(Icons.storefront_outlined, color: color, size: 24),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      label,

                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      _isOpen == null
                          ? 'Perbarui profil'
                          : _isOpen == true
                          ? 'Penjualan diizinkan'
                          : 'Penjualan dijeda',

                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              Switch(
                value: _isOpen == true,

                activeThumbColor: AppColors.success,

                onChanged: canChange
                    ? (value) {
                        setState(() {
                          _isOpen = value;
                        });
                      }
                    : null,
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        if (active == false)
          _notice(
            message:
                'Stand sedang dinonaktifkan oleh Admin. '
                'Hubungi Admin untuk mengaktifkannya.',

            color: AppColors.error,
            background: AppColors.errorLight,
            icon: Icons.warning_amber_rounded,
          )
        else
          _notice(
            message:
                'Status buka atau tutup akan diterapkan '
                'setelah kamu menekan Simpan Perubahan.',

            color: AppColors.infoDark,
            background: AppColors.infoLight,
          ),

        if (_isOpen == false) ...[
          const SizedBox(height: 12),

          _notice(
            message:
                'Menutup stand tidak membatalkan '
                'pesanan yang sudah masuk.',

            color: AppColors.warningDark,
            background: AppColors.warningLight,
            icon: Icons.schedule_rounded,
          ),
        ],
      ],
    );
  }

  // =====================================
  // FORM LABEL
  // =====================================

  Widget _fieldLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),

      child: Text(
        title,

        style: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }

  // =====================================
  // EDIT INFORMASI STAND
  // =====================================

  Widget _standInformation(Map<String, dynamic> stand) {
    return CheckoutSection(
      title: 'Informasi Stand',

      icon: Icons.storefront_outlined,

      children: [
        _fieldLabel('Nomor Stand'),

        TextFormField(
          initialValue: _text(stand['stand_number']),

          readOnly: true,

          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.numbers_rounded),

            suffixIcon: Icon(Icons.lock_outline_rounded, size: 19),
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Nomor stand dikelola oleh Admin.',

          style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),

        const SizedBox(height: 20),

        _fieldLabel('Nama Stand'),

        TextFormField(
          controller: _nameController,

          enabled: !_locked,

          textInputAction: TextInputAction.next,

          decoration: const InputDecoration(
            hintText: 'Masukkan nama stand',

            prefixIcon: Icon(Icons.storefront_outlined),
          ),

          onChanged: (_) => setState(() {}),

          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Nama stand wajib diisi.';
            }

            return null;
          },
        ),

        const SizedBox(height: 20),

        _fieldLabel('Deskripsi Stand'),

        TextFormField(
          controller: _descriptionController,

          enabled: !_locked,

          maxLines: 4,

          keyboardType: TextInputType.multiline,

          decoration: const InputDecoration(
            hintText:
                'Jelaskan makanan dan minuman '
                'yang tersedia di stand kamu.',

            prefixIcon: Icon(Icons.description_outlined),

            alignLabelWithHint: true,
          ),

          onChanged: (_) => setState(() {}),
        ),

        const SizedBox(height: 12),

        const Text(
          'Nama dan deskripsi dapat ditampilkan '
          'pada katalog mahasiswa.',

          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // =====================================
  // INFORMATION ROW
  // =====================================

  Widget _infoRow({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),

      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color: AppColors.primarySoft,

              borderRadius: BorderRadius.circular(13),
            ),

            child: Icon(icon, color: AppColors.primary, size: 22),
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
  // JAM OPERASIONAL
  // =====================================

  Widget _openingHours(Map<String, dynamic> stand) {
    return CheckoutSection(
      title: 'Jam Operasional',

      icon: Icons.schedule_rounded,

      children: [
        _infoRow(
          title: 'Jam Buka',

          value: _formatTime(stand['opening_time']),

          icon: Icons.wb_sunny_outlined,
        ),

        const Divider(height: 1),

        _infoRow(
          title: 'Jam Tutup',

          value: _formatTime(stand['closing_time']),

          icon: Icons.dark_mode_outlined,
        ),

        const SizedBox(height: 12),

        _notice(
          message:
              'Jam operasional ditampilkan berdasarkan '
              'informasi dari server.',

          color: AppColors.infoDark,
          background: AppColors.infoLight,
        ),
      ],
    );
  }

  // =====================================
  // INFORMASI AKUN
  // =====================================

  Widget _accountInformation() {
    return CheckoutSection(
      title: 'Informasi Akun',

      icon: Icons.person_outline_rounded,

      children: [
        _infoRow(
          title: 'Nama Pengelola',

          value: widget.api.name,

          icon: Icons.person_outline_rounded,
        ),

        const Divider(height: 1),

        _infoRow(
          title: 'Username',

          value: widget.api.username,

          icon: Icons.alternate_email_rounded,
        ),

        const Divider(height: 1),

        _infoRow(
          title: 'Role Akun',

          value: 'Penjual / Stand',

          icon: Icons.verified_user_outlined,
        ),

        const Divider(height: 1),

        _infoRow(
          title: 'ID Akun',

          value: '${widget.api.id}',

          icon: Icons.badge_outlined,
        ),
      ],
    );
  }

  // =====================================
  // SAVE BUTTON
  // =====================================

  Widget _saveButton() {
    final enabled = !_locked && _hasChanges && _isOpen != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        if (_hasChanges) ...[
          _notice(
            message: 'Ada perubahan profil yang belum disimpan.',

            color: AppColors.warningDark,
            background: AppColors.warningLight,
            icon: Icons.edit_note_rounded,
          ),

          const SizedBox(height: 12),
        ],

        SizedBox(
          height: 54,

          child: ElevatedButton.icon(
            onPressed: enabled ? _saveProfile : null,

            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,

                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),

            label: Text(
              _saving ? 'Menyimpan Perubahan...' : 'Simpan Perubahan',

              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),

        if (_hasChanges && !_locked)
          TextButton(
            onPressed: () {
              final stand = _stand;

              if (stand != null) {
                _applyProfile(stand);
              }
            },

            child: const Text('Batalkan Perubahan'),
          ),
      ],
    );
  }

  // =====================================
  // LOGOUT
  // =====================================

  Future<void> _logout() async {
    if (_locked || _logoutDialogOpen) {
      return;
    }

    _logoutDialogOpen = true;

    bool confirmed = false;

    try {
      confirmed = await _confirm(
        title: 'Keluar Akun?',

        message: _hasChanges
            ? 'Perubahan profil yang belum disimpan '
                  'akan hilang jika kamu keluar.'
            : 'Kamu perlu masuk kembali untuk '
                  'mengelola stand Kantin Untag.',

        buttonLabel: 'Keluar',

        icon: Icons.logout_rounded,
      );
    } finally {
      _logoutDialogOpen = false;
    }

    if (!mounted || !confirmed || _locked) {
      return;
    }

    // Gunakan sistem logout dari main.dart.

    widget.onLogout();
  }

  // =====================================
  // LOGOUT BUTTON
  // =====================================

  Widget _logoutButton() {
    return SizedBox(
      width: double.infinity,

      child: OutlinedButton.icon(
        onPressed: _locked ? null : _logout,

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
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),

        SizedBox(height: 6),

        Text(
          'Merchant Center',

          style: TextStyle(
            color: AppColors.primary,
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
  // ERROR STATE
  // =====================================

  Widget _errorState() {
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
                size: 46,
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Gagal Memuat Profil',

              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
            ),

            const SizedBox(height: 12),

            Text(
              _error ?? 'Profil stand belum tersedia.',

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _loadProfile,

              icon: const Icon(Icons.refresh_rounded),

              label: const Text('Coba Lagi'),
            ),

            const SizedBox(height: 12),

            TextButton(onPressed: _logout, child: const Text('Keluar Akun')),
          ],
        ),
      ),
    );
  }

  // =====================================
  // PROFILE SETTINGS
  // =====================================

  Widget _settingsContent(Map<String, dynamic> stand) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        _operationalSection(),

        const SizedBox(height: 18),

        _standInformation(stand),

        const SizedBox(height: 16),

        _saveButton(),
      ],
    );
  }

  // =====================================
  // ACCOUNT CONTENT
  // =====================================

  Widget _accountContent(Map<String, dynamic> stand) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        _openingHours(stand),

        const SizedBox(height: 18),

        _accountInformation(),

        const SizedBox(height: 24),

        _logoutButton(),
      ],
    );
  }

  // =====================================
  // RESPONSIVE PROFILE LAYOUT
  // =====================================

  Widget _profileContent(Map<String, dynamic> stand) {
    return Form(
      key: _formKey,

      child: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 850;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              if (_loading || _saving) ...[
                const LinearProgressIndicator(),

                const SizedBox(height: 16),
              ],

              if (_error != null) ...[
                _notice(
                  message: _error!,

                  color: AppColors.error,
                  background: AppColors.errorLight,
                  icon: Icons.error_outline_rounded,
                ),

                const SizedBox(height: 16),
              ],

              _profileHeader(stand),

              const SizedBox(height: 24),

              if (desktop)
                // DESKTOP / WEB
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Expanded(child: _settingsContent(stand)),

                    const SizedBox(width: 20),

                    Expanded(child: _accountContent(stand)),
                  ],
                )
              else ...[
                // MOBILE

                _settingsContent(stand),

                const SizedBox(height: 24),

                _accountContent(stand),
              ],

              const SizedBox(height: 36),

              _footer(),

              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    final stand = _stand;

    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        automaticallyImplyLeading: false,

        backgroundColor: AppColors.surface,

        foregroundColor: AppColors.textPrimary,

        title: const Text('Profil Stand'),

        actions: [
          IconButton(
            tooltip: 'Perbarui Profil',

            onPressed: _locked ? null : _refresh,

            icon: const Icon(Icons.refresh_rounded),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: stand == null
          ? _loading
                ? const Center(child: CircularProgressIndicator())
                : _errorState()
          : RefreshIndicator(
              onRefresh: _refresh,

              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),

                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,

                padding: const EdgeInsets.all(16),

                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1100),

                      child: _profileContent(stand),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
