import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/api_service.dart';

class GoogleLoginButton extends StatefulWidget {
  final ValueChanged<ApiService> onLogin;
  final ValueChanged<bool>? onBusyChanged;
  final bool enabled;

  const GoogleLoginButton({
    super.key,
    required this.onLogin,
    this.onBusyChanged,
    this.enabled = true,
  });

  @override
  State<GoogleLoginButton> createState() => _GoogleLoginButtonState();
}

class _GoogleLoginButtonState extends State<GoogleLoginButton> {
  // Use the Web OAuth client from the Firebase-linked Google Cloud project.
  static const _webClientId = '150785659761-prue73tk7t3tlk17h29bhcfbuij5kkfu.apps.googleusercontent.com';
  static Future<void>? _nativeInitialization;
  bool _busy = false;

  Future<void> _signIn() async {
    if (_busy || !widget.enabled) return;
    setState(() => _busy = true);
    widget.onBusyChanged?.call(true);
    ApiService? session;
    bool nativeInitialized = false;
    try {
      final auth = FirebaseAuth.instance;
      UserCredential result;
      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        provider.setCustomParameters({'prompt': 'select_account'});
        result = await auth.signInWithPopup(provider);
      } else {
        if (!_webClientId.endsWith('.apps.googleusercontent.com')) {
          throw Exception('Web Client ID Firebase belum diatur.');
        }
        final google = GoogleSignIn.instance;
        try {
          await (_nativeInitialization ??= google.initialize(
            serverClientId: _webClientId,
          ));
        } catch (_) {
          _nativeInitialization = null;
          rethrow;
        }
        nativeInitialized = true;
        final account = await google.authenticate();
        final googleToken = account.authentication.idToken;
        if (googleToken == null || googleToken.isEmpty) {
          throw Exception('Google ID Token tidak tersedia.');
        }
        result = await auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: googleToken),
        );
      }
      final firebaseToken = await result.user?.getIdToken();
      if (firebaseToken == null || firebaseToken.isEmpty) {
        throw Exception('Firebase ID Token tidak tersedia.');
      }
      session = await ApiService.loginWithFirebase(firebaseToken);
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) _message(e.toString());
    } on FirebaseAuthException catch (e) {
      if (e.code != 'popup-closed-by-user' && e.code != 'cancelled-popup-request') {
        _message(e.message ?? e.code);
      }
    } catch (e) {
      _message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      // PHP/MySQL is the sole application session; do not keep a second session.
      try { await FirebaseAuth.instance.signOut(); } catch (_) {}
      if (nativeInitialized) {
        try { await GoogleSignIn.instance.signOut(); } catch (_) {}
      }
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusyChanged?.call(false);
      }
    }
    if (mounted && session != null) widget.onLogin(session);
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton(
        onPressed: widget.enabled && !_busy ? _signIn : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF112B50),
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFDADCE0)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _busy
            ? const SizedBox(width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('Lanjutkan dengan Google',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
