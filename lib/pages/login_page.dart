
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';

import '../widgets/app_brand.dart';
import '../widgets/auth_layout.dart';
import '../widgets/google_login_button.dart';

import 'register_page.dart';

class LoginPage extends StatefulWidget {
  final ValueChanged<ApiService> onLogin;

  const LoginPage({
    super.key,
    required this.onLogin,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  bool _googleLoading = false;
  bool _registerOpen = false;
  bool _obscurePassword = true;

  String? _error;

  bool get _busy =>
      _loading || _googleLoading || _registerOpen;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  // =====================================
  // LOGIN MANUAL
  // =====================================

  Future<void> _login() async {
    if (_busy) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = await ApiService.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;

      widget.onLogin(session);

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
  // BUKA REGISTER
  // =====================================

  Future<void> _openRegister() async {
    if (_busy) return;

    setState(() {
      _registerOpen = true;
    });

    try {
      final username =
          await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          builder: (_) => const RegisterPage(),
        ),
      );

      if (!mounted) return;

      if (username != null && username.isNotEmpty) {
        _usernameController.text = username;
        _passwordController.clear();

        setState(() {
          _error = null;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Registrasi berhasil. Silakan masuk.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _registerOpen = false;
        });
      }
    }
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
  // LABEL FORM
  // =====================================

  Widget _label(String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),

      child: Text(
        value,

        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // =====================================
  // LOGIN BUTTON
  // =====================================

  Widget _loginButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,

      child: ElevatedButton(
        onPressed: _busy ? null : _login,

        child: _loading
            ? const SizedBox(
                width: 23,
                height: 23,

                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )

            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,

                children: [
                  Text('Masuk'),

                  SizedBox(width: 10),

                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                  ),
                ],
              ),
      ),
    );
  }

  // =====================================
  // GOOGLE DIVIDER
  // =====================================

  Widget _divider() {
    return const Row(
      children: [
        Expanded(child: Divider()),

        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),

          child: Text(
            'atau masuk dengan',

            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),

        Expanded(child: Divider()),
      ],
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: AutofillGroup(
        child: Form(
          key: _formKey,

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const AppBrand(
                fontSize: 26,
                logoSize: 52,
              ),

              const SizedBox(height: 40),

              const Text(
                'Selamat datang!',

                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Masuk ke akunmu dan pesan makanan favorit '
                'tanpa perlu antre.',

                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 32),

              // USERNAME

              _label('Username'),

              TextFormField(
                controller: _usernameController,

                enabled: !_busy,

                autofillHints: const [
                  AutofillHints.username,
                ],

                textInputAction: TextInputAction.next,

                decoration: const InputDecoration(
                  hintText: 'Masukkan username',

                  prefixIcon: Icon(
                    Icons.person_outline_rounded,
                  ),
                ),

                validator: (value) {
                  if (value == null ||
                      value.trim().isEmpty) {
                    return 'Username wajib diisi.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 20),

              // PASSWORD

              _label('Password'),

              TextFormField(
                controller: _passwordController,

                enabled: !_busy,

                obscureText: _obscurePassword,

                autocorrect: false,
                enableSuggestions: false,

                autofillHints: const [
                  AutofillHints.password,
                ],

                textInputAction: TextInputAction.done,

                onFieldSubmitted: (_) => _login(),

                decoration: InputDecoration(
                  hintText: 'Masukkan password',

                  prefixIcon: const Icon(
                    Icons.lock_outline_rounded,
                  ),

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

                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Password wajib diisi.';
                  }

                  return null;
                },
              ),

              if (_error != null) ...[
                const SizedBox(height: 16),
                _errorMessage(),
              ],

              const SizedBox(height: 26),

              _loginButton(),

              const SizedBox(height: 24),

              _divider(),

              const SizedBox(height: 18),

              // =====================================
              // GOOGLE LOGIN
              // =====================================

              Center(
                child: GoogleLoginButton(
                  enabled: !_loading && !_registerOpen,

                  onBusyChanged: (value) {
                    if (!mounted) return;

                    setState(() {
                      _googleLoading = value;
                    });
                  },

                  onLogin: (session) {
                    if (!mounted) return;

                    widget.onLogin(session);
                  },
                ),
              ),

              const SizedBox(height: 28),

              // REGISTER

              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment:
                      WrapCrossAlignment.center,

                  children: [
                    const Text(
                      'Belum punya akun?',

                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),

                    TextButton(
                      onPressed: _busy
                          ? null
                          : _openRegister,

                      child: const Text(
                        'Daftar sekarang',

                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              const Center(
                child: Text(
                  'Kantin Untag • UNTAG Surabaya',

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
