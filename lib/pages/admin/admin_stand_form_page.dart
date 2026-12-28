import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/checkout_components.dart';

class AdminStandFormPage extends StatefulWidget {
  final ApiService api;
  final int? standId;
  final String? standName;

  const AdminStandFormPage({
    super.key,
    required this.api,
    this.standId,
    this.standName,
  });

  @override
  State<AdminStandFormPage> createState() => _AdminStandFormPageState();
}

class _AdminStandFormPageState extends State<AdminStandFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _numberController = TextEditingController();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _loading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;

  String? _error;

  bool get _isAccount => widget.standId != null;

  @override
  void dispose() {
    _numberController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // =====================================
  // HELPER MESSAGE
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
  // CONFIRM SAVE
  // =====================================

  Future<bool> _confirmSave() async {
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
                child: Icon(
                  _isAccount
                      ? Icons.person_add_alt_1_rounded
                      : Icons.storefront_rounded,
                  color: AppColors.primary,
                  size: 34,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _isAccount ? 'Buat Akun Penjual?' : 'Tambahkan Stand?',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: Text(
            _isAccount
                ? 'Akun ${_usernameController.text.trim()} '
                      'akan dihubungkan dengan '
                      '${widget.standName ?? 'stand terpilih'}.'
                : 'Stand ${_nameController.text.trim()} '
                      'akan ditambahkan ke sistem Kantin Untag.',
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
              child: const Text('Konfirmasi'),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // =====================================
  // SAVE STAND / ACCOUNT
  // =====================================

  Future<void> _save() async {
    if (_loading) return;

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    if (_isAccount && widget.standId! <= 0) {
      _message('ID stand tidak valid.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final confirmed = await _confirmSave();

      if (!mounted || !confirmed) return;

      if (_isAccount) {
        // Membuat akun login untuk stand.

        await widget.api.request(
          'admin_create_stand_account',
          data: {
            'stand_id': widget.standId,
            'name': _nameController.text.trim(),
            'username': _usernameController.text.trim(),
            'password': _passwordController.text,
          },
        );
      } else {
        // Membuat stand baru.

        await widget.api.request(
          'admin_create_stand',
          data: {
            'stand_number': int.parse(_numberController.text.trim()),
            'name': _nameController.text.trim(),
            'description': _descriptionController.text.trim(),
          },
        );
      }

      if (!mounted) return;

      _passwordController.clear();
      _confirmPasswordController.clear();

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });

      _message(_error ?? 'Penyimpanan gagal.');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =====================================
  // FORM HEADER
  // =====================================

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              _isAccount
                  ? Icons.person_add_alt_1_rounded
                  : Icons.storefront_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _isAccount ? 'Buat Akun Penjual' : 'Buat Stand Baru',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _isAccount
                ? 'Buat akun login agar penjual dapat '
                      'mengelola produk dan pesanan stand.'
                : 'Daftarkan stand baru ke dalam '
                      'sistem Kantin Untag.',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // FIELD LABEL
  // =====================================

  Widget _fieldLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // =====================================
  // INPUT FIELD COMPONENT
  // =====================================

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool numeric = false,
    int maxLines = 1,
    bool requiredField = true,
    bool isUsername = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        TextFormField(
          controller: controller,
          enabled: !_loading,
          maxLines: maxLines,
          autocorrect: !isUsername,
          enableSuggestions: !isUsername,
          keyboardType: numeric
              ? TextInputType.number
              : maxLines > 1
              ? TextInputType.multiline
              : TextInputType.text,
          textInputAction: maxLines > 1
              ? TextInputAction.newline
              : TextInputAction.next,
          inputFormatters: numeric
              ? [FilteringTextInputFormatter.digitsOnly]
              : null,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 21),
            alignLabelWithHint: maxLines > 1,
          ),
          validator: (value) {
            final text = value?.trim() ?? '';

            if (requiredField && text.isEmpty) {
              return '$label wajib diisi.';
            }

            if (numeric) {
              final number = int.tryParse(text);

              if (number == null || number <= 0) {
                return 'Masukkan nomor stand yang valid.';
              }
            }

            if (isUsername && text.contains(RegExp(r'\s'))) {
              return 'Username tidak boleh mengandung spasi.';
            }

            return null;
          },
        ),
      ],
    );
  }

  // =====================================
  // PASSWORD FIELD
  // =====================================

  Widget _passwordField({required bool confirmation}) {
    final controller = confirmation
        ? _confirmPasswordController
        : _passwordController;

    final visible = confirmation ? _showConfirmPassword : _showPassword;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(confirmation ? 'Konfirmasi Password' : 'Password'),
        TextFormField(
          controller: controller,
          enabled: !_loading,
          obscureText: !visible,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: confirmation
              ? TextInputAction.done
              : TextInputAction.next,
          decoration: InputDecoration(
            hintText: confirmation
                ? 'Masukkan ulang password'
                : 'Masukkan password penjual',
            prefixIcon: const Icon(
              Icons.lock_outline_rounded,
              color: AppColors.textSecondary,
              size: 21,
            ),
            suffixIcon: IconButton(
              tooltip: visible ? 'Sembunyikan password' : 'Tampilkan password',
              onPressed: _loading
                  ? null
                  : () {
                      setState(() {
                        if (confirmation) {
                          _showConfirmPassword = !_showConfirmPassword;
                        } else {
                          _showPassword = !_showPassword;
                        }
                      });
                    },
              icon: Icon(
                visible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
          ),
          validator: (value) {
            final password = value ?? '';

            if (password.isEmpty) {
              return 'Password wajib diisi.';
            }

            if (confirmation) {
              if (password != _passwordController.text) {
                return 'Konfirmasi password tidak sesuai.';
              }
            } else if (password.length < 8) {
              return 'Password minimal 8 karakter.';
            }

            return null;
          },
        ),
      ],
    );
  }

  // =====================================
  // NOTICE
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
  // SELECTED STAND
  // =====================================

  Widget _selectedStand() {
    return CheckoutSection(
      title: 'Stand Terhubung',
      icon: Icons.link_rounded,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                  size: 27,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Akun akan terhubung ke',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      widget.standName ?? 'Stand #${widget.standId}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.lock_outline_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =====================================
  // FORM STAND
  // =====================================

  Widget _standForm() {
    return CheckoutSection(
      title: 'Informasi Stand',
      icon: Icons.storefront_outlined,
      children: [
        _field(
          controller: _numberController,
          label: 'Nomor Stand',
          hint: 'Contoh: 16',
          icon: Icons.numbers_rounded,
          numeric: true,
        ),
        const SizedBox(height: 20),
        _field(
          controller: _nameController,
          label: 'Nama Stand',
          hint: 'Contoh: Kedai Nasi Goreng',
          icon: Icons.storefront_outlined,
        ),
        const SizedBox(height: 20),
        _field(
          controller: _descriptionController,
          label: 'Deskripsi Stand',
          hint:
              'Jelaskan makanan dan minuman '
              'yang tersedia...',
          icon: Icons.description_outlined,
          maxLines: 4,
          requiredField: false,
        ),
        const SizedBox(height: 20),
        _notice(
          message:
              'Nomor stand harus unik. Setelah stand '
              'berhasil dibuat, kamu dapat membuat '
              'akun penjual melalui daftar stand.',
          color: AppColors.infoDark,
          background: AppColors.infoLight,
        ),
      ],
    );
  }

  // =====================================
  // FORM ACCOUNT
  // =====================================

  Widget _accountForm() {
    return CheckoutSection(
      title: 'Informasi Akun Penjual',
      icon: Icons.manage_accounts_outlined,
      children: [
        _field(
          controller: _nameController,
          label: 'Nama Pengelola',
          hint: 'Masukkan nama pengelola',
          icon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 20),
        _field(
          controller: _usernameController,
          label: 'Username',
          hint: 'Contoh: stand16',
          icon: Icons.alternate_email_rounded,
          isUsername: true,
        ),
        const SizedBox(height: 20),
        _passwordField(confirmation: false),
        const SizedBox(height: 8),
        const Text(
          'Gunakan password minimal 8 karakter '
          'dan hindari password yang mudah ditebak.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 20),
        _passwordField(confirmation: true),
        const SizedBox(height: 20),
        _notice(
          message:
              'Akun ini digunakan oleh penjual untuk '
              'login dan mengelola stand yang terhubung. '
              'Jangan membagikan password secara publik.',
          color: AppColors.infoDark,
          background: AppColors.infoLight,
          icon: Icons.shield_outlined,
        ),
      ],
    );
  }

  // =====================================
  // ACCOUNT ROLE
  // =====================================

  Widget _roleInformation() {
    return CheckoutSection(
      title: 'Hak Akses Akun',
      icon: Icons.verified_user_outlined,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.successLight,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.shield_outlined,
                color: AppColors.successDark,
                size: 28,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Penjual / Stand',
                      style: TextStyle(
                        color: AppColors.successDark,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Role ditentukan oleh backend.',
                      style: TextStyle(
                        color: AppColors.successDark,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.lock_outline_rounded,
                color: AppColors.successDark,
                size: 18,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _permissionRow(
          Icons.inventory_2_outlined,
          'Mengelola produk stand sendiri',
        ),
        _permissionRow(
          Icons.receipt_long_outlined,
          'Memproses pesanan stand sendiri',
        ),
        _permissionRow(
          Icons.account_balance_wallet_outlined,
          'Melihat laporan keuangan stand',
        ),
        _permissionRow(Icons.settings_outlined, 'Mengatur operasional stand'),
      ],
    );
  }

  Widget _permissionRow(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textSecondary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          const Icon(
            Icons.check_circle_outline_rounded,
            color: AppColors.successDark,
            size: 19,
          ),
        ],
      ),
    );
  }

  // =====================================
  // ERROR MESSAGE
  // =====================================

  Widget _errorMessage() {
    return _notice(
      message: _error ?? '',
      color: AppColors.error,
      background: AppColors.errorLight,
      icon: Icons.error_outline_rounded,
    );
  }

  // =====================================
  // BOTTOM SAVE BUTTON
  // =====================================

  Widget _bottomSaveButton() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _save,
                  icon: _loading
                      ? const SizedBox(
                          width: 21,
                          height: 21,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _isAccount
                              ? Icons.person_add_alt_1_rounded
                              : Icons.save_outlined,
                        ),
                  label: Text(
                    _loading
                        ? 'Memproses...'
                        : _isAccount
                        ? 'Buat Akun Penjual'
                        : 'Simpan Stand',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // RESPONSIVE FORM
  // =====================================

  Widget _formContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 800;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            const SizedBox(height: 24),

            if (!_isAccount)
              _standForm()
            else if (desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _accountForm()),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      children: [
                        _selectedStand(),
                        const SizedBox(height: 18),
                        _roleInformation(),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              _selectedStand(),
              const SizedBox(height: 18),
              _accountForm(),
              const SizedBox(height: 18),
              _roleInformation(),
            ],

            if (_error != null) ...[
              const SizedBox(height: 20),
              _errorMessage(),
            ],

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
    return PopScope(
      canPop: !_loading,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          automaticallyImplyLeading: !_loading,
          title: Text(_isAccount ? 'Tambah Akun Penjual' : 'Tambah Stand'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: _formContent(),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _bottomSaveButton(),
      ),
    );
  }
}
