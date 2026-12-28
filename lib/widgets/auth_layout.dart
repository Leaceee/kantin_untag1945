
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_brand.dart';

class AuthLayout extends StatelessWidget {
  final Widget child;

  const AuthLayout({
    super.key,
    required this.child,
  });

  Widget _desktopBanner() {
    return Container(
      width: double.infinity,
      color: AppColors.primary,

      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -100,
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
            ),
          ),

          Positioned(
            bottom: -180,
            left: -100,
            child: Container(
              width: 450,
              height: 450,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                shape: BoxShape.circle,
              ),
            ),
          ),

          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(48),

              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 480,
                ),

                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const AppBrand(
                      inverse: true,
                      logoSize: 54,
                      fontSize: 28,
                    ),

                    const SizedBox(height: 64),

                    const Icon(
                      Icons.restaurant_menu_rounded,
                      color: Colors.white,
                      size: 100,
                    ),

                    const SizedBox(height: 32),

                    const Text(
                      'Makan enak,\ntanpa antre.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 46,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                      ),
                    ),

                    const SizedBox(height: 20),

                    const Text(
                      'Pesan makanan favoritmu dari kantin kampus '
                      'dengan lebih mudah, cepat, dan praktis.',

                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                        height: 1.7,
                      ),
                    ),

                    const SizedBox(height: 48),

                    const Text(
                      'Universitas 17 Agustus 1945 Surabaya',

                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formContent() {
    return Center(
      child: SingleChildScrollView(
        keyboardDismissBehavior:
            ScrollViewKeyboardDismissBehavior.onDrag,

        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 32,
        ),

        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 440,
          ),

          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,

      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop =
                constraints.maxWidth >= 1000;

            if (isDesktop) {
              return Row(
                children: [
                  Expanded(
                    child: _desktopBanner(),
                  ),

                  Expanded(
                    child: _formContent(),
                  ),
                ],
              );
            }

            return _formContent();
          },
        ),
      ),
    );
  }
}
