import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

import 'pages/login_page.dart';
import 'pages/customer/customer_main_page.dart';

import 'providers/customer_cart_provider.dart';

import 'services/api_service.dart';

import 'utils/app_theme.dart';
import 'core/role_router.dart';
import 'pages/splash_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const KantinApp());
}

class KantinApp extends StatefulWidget {
  const KantinApp({super.key});

  @override
  State<KantinApp> createState() => _KantinAppState();
}

class _KantinAppState extends State<KantinApp> {
  ApiService? _session;

  bool _showSplash = true;

  void _finishSplash() {
    if (!mounted) return;

    setState(() {
      _showSplash = false;
    });
  }

  // =====================================
  // LOGIN
  // =====================================

  void _onLogin(ApiService session) {
    setState(() {
      _session = session;
    });
  }

  // =====================================
  // LOGOUT
  // =====================================

  Future<void> _logout() async {
    final session = _session;

    if (session == null) return;

    try {
      await session.logout();
    } catch (_) {
      // Tetap logout jika server tidak tersedia.
    }

    if (!mounted || _session != session) return;

    setState(() {
      _session = null;
    });
  }

  // =====================================
  // APLIKASI
  // =====================================

  @override
  Widget build(BuildContext context) {
    final session = _session;

    // Jika belum login.
    if (session == null) {
      return MaterialApp(
        key: const ValueKey('login'),
        title: 'Kantin Untag',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: _showSplash
            ? SplashPage(onFinished: _finishSplash)
            : LoginPage(onLogin: _onLogin),
      );
    }

    // Routing berdasarkan role pengguna.
    final app = MaterialApp(
      key: ValueKey(session.token),
      title: 'Kantin Untag',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: RoleRouter(
        api: session,
        onLogout: _logout,
        customerBuilder: (context) {
          return CustomerMainPage(api: session, onLogout: _logout);
        },
      ),
    );

    // Admin dan stand tidak membutuhkan
    // Provider keranjang mahasiswa.
    if (session.role != 'mahasiswa') {
      return app;
    }

    // Provider khusus mahasiswa.
    return MultiProvider(
      key: ValueKey(session.token),

      providers: [
        Provider<ApiService>.value(value: session),

        ChangeNotifierProvider(create: (_) => CustomerCartProvider()),
      ],

      child: app,
    );
  }
}
