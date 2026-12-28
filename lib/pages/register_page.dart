
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';

import '../widgets/app_brand.dart';
import '../widgets/auth_layout.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() =>
      _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _loading = false;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();

    super.dispose();
  }

  // =====================================
  // REGISTER
  // =====================================

  Future<void> _register() async {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final username =
          _usernameController.text.trim();

      await ApiService.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        username: username,
        password: _passwordController.text,
      );

      if (!mounted) return;

      Navigator.of(context).pop(username);

    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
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
  // FORM FIELD
  // =====================================

  Widget _field({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,

    TextInputType? keyboardType,

    String? Function(String?)? validator,

    bool obscureText = false,
    Widget? suffixIcon,

    Iterable<String>? autofillHints,

    TextInputAction textInputAction =
        TextInputAction.next,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          label,

          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 8),

        TextFormField(
          controller: controller,

          enabled: !_loading,

          keyboardType: keyboardType,

          obscureText: obscureText,

          autocorrect: false,

          enableSuggestions: !obscureText,

          autofillHints: autofillHints,

          textInputAction: textInputAction,

          validator: validator,

          onFieldSubmitted:
              textInputAction == TextInputAction.done
                  ? (_) => _register()
                  : null,

          decoration: InputDecoration(
            hintText: hint,

            prefixIcon: Icon(icon),

            suffixIcon: suffixIcon,
          ),
        ),

        const SizedBox(height: 18),
      ],
    );
  }

  // =====================================
  // VALIDATOR
  // =====================================

  String? _required(
    String? value,
    String label,
  ) {
    if (value == null || value.trim().isEmpty) {
      return '$label wajib diisi.';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email wajib diisi.';
    }

    final valid = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    ).hasMatch(value.trim());

    if (!valid) {
      return 'Format email tidak valid.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password wajib diisi.';
    }

    return null;
  }

  // =====================================
  // ERROR MESSAGE
  // =====================================

  Widget _errorMessage() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(12),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Icon(
            Icons.error_outline,
            color: AppColors.error,
            size: 20,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              _error!,

              style: const TextStyle(
                color: AppColors.error,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_loading,

      child: AuthLayout(
        child: AutofillGroup(
          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                // HEADER

                Row(
                  children: [
                    IconButton(
                      tooltip: 'Kembali',

                      onPressed: _loading
                          ? null
                          : () {
                              Navigator.pop(context);
                            },

                      icon: const Icon(
                        Icons.arrow_back_rounded,
                      ),
                    ),

                    const Spacer(),

                    const AppBrand(
                      logoSize: 38,
                      fontSize: 20,
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                const Text(
                  'Buat akun baru',

                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Mulai pengalaman makan yang lebih '
                  'praktis di kampus.',

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),

                const SizedBox(height: 28),

                // NAMA

                _field(
                  label: 'Nama lengkap',
                  hint: 'Masukkan nama lengkap',

                  icon: Icons.person_outline_rounded,

                  controller: _nameController,

                  autofillHints: const [
                    AutofillHints.name,
                  ],

                  validator: (value) => _required(
                    value,
                    'Nama',
                  ),
                ),

                // EMAIL

                _field(
                  label: 'Email',
                  hint: 'Masukkan alamat email',

                  icon: Icons.mail_outline_rounded,

                  controller: _emailController,

                  keyboardType:
                      TextInputType.emailAddress,

                  autofillHints: const [
                    AutofillHints.email,
                  ],

                  validator: _validateEmail,
                ),

                // USERNAME

                _field(
                  label: 'Username',
                  hint: 'Buat username',

                  icon: Icons.alternate_email_rounded,

                  controller: _usernameController,

                  autofillHints: const [
                    AutofillHints.newUsername,
                  ],

                  validator: (value) => _required(
                    value,
                    'Username',
                  ),
                ),

                // PASSWORD

                _field(
                  label: 'Password',
                  hint: 'Buat password',

                  icon: Icons.lock_outline_rounded,

                  controller: _passwordController,

                  obscureText: _obscurePassword,

                  autofillHints: const [
                    AutofillHints.newPassword,
                  ],

                  validator: _validatePassword,

                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',

                    onPressed: () {
                      setState(() {
                        _obscurePassword =
                            !_obscurePassword;
                      });
                    },

                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),

                // KONFIRMASI PASSWORD

                _field(
                  label: 'Konfirmasi password',
                  hint: 'Ulangi password',

                  icon: Icons.lock_outline_rounded,

                  controller: _confirmController,

                  obscureText:
                      _obscureConfirmPassword,

                  textInputAction: TextInputAction.done,

                  validator: (value) {
                    if (value == null ||
                        value.isEmpty) {
                      return 'Konfirmasi password wajib diisi.';
                    }

                    if (value !=
                        _passwordController.text) {
                      return 'Password tidak sama.';
                    }

                    return null;
                  },

                  suffixIcon: IconButton(
                    tooltip: _obscureConfirmPassword
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',

                    onPressed: () {
                      setState(() {
                        _obscureConfirmPassword =
                            !_obscureConfirmPassword;
                      });
                    },

                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),

                if (_error != null) ...[
                  _errorMessage(),

                  const SizedBox(height: 16),
                ],

                const SizedBox(height: 8),

                // REGISTER BUTTON

                SizedBox(
                  width: double.infinity,
                  height: 56,

                  child: ElevatedButton(
                    onPressed:
                        _loading ? null : _register,

                    child: _loading

                        ? const SizedBox(
                            width: 22,
                            height: 22,

                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )

                        : const Row(
                            mainAxisAlignment:
                                MainAxisAlignment.center,

                            children: [
                              Text('Buat Akun'),

                              SizedBox(width: 10),

                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 20,
                              ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 20),

                // KEMBALI LOGIN

                Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment:
                        WrapCrossAlignment.center,

                    children: [
                      const Text(
                        'Sudah punya akun?',

                        style: TextStyle(
                          color: AppColors.textSecondary,
                        ),
                      ),

                      TextButton(
                        onPressed: _loading
                            ? null
                            : () {
                                Navigator.pop(context);
                              },

                        child: const Text(
                          'Masuk',

                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
