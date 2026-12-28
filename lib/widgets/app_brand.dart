
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class AppBrand extends StatelessWidget {
  final double fontSize;
  final double logoSize;

  final bool showLogo;
  final bool showTagline;
  final bool vertical;
  final bool inverse;

  const AppBrand({
    super.key,
    this.fontSize = 24,
    this.logoSize = 48,
    this.showLogo = true,
    this.showTagline = false,
    this.vertical = false,
    this.inverse = false,
  });

  // =====================================
  // LOGO
  // =====================================

  Widget _logo() {
    return Container(
      width: logoSize,
      height: logoSize,

      decoration: BoxDecoration(
        color: inverse
            ? AppColors.white
            : AppColors.primary,

        borderRadius: BorderRadius.circular(
          logoSize * 0.28,
        ),
      ),

      child: Icon(
        Icons.restaurant_rounded,

        color: inverse
            ? AppColors.primary
            : AppColors.white,

        size: logoSize * 0.58,
      ),
    );
  }

  // =====================================
  // BRAND NAME
  // =====================================

  Widget _brandName() {
    return Column(
      mainAxisSize: MainAxisSize.min,

      crossAxisAlignment: vertical
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,

      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Kantin ',
                style: TextStyle(
                  color: inverse
                      ? AppColors.white
                      : AppColors.textPrimary,
                ),
              ),

              TextSpan(
                text: 'Untag',
                style: TextStyle(
                  color: inverse
                      ? AppColors.white
                      : AppColors.primary,
                ),
              ),
            ],
          ),

          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),

        if (showTagline) ...[
          const SizedBox(height: 6),

          Text(
            'Pesan. Ambil. Nikmati.',

            style: TextStyle(
              fontSize: fontSize * 0.5,

              color: inverse
                  ? Colors.white70
                  : AppColors.textSecondary,

              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          if (showLogo) ...[
            _logo(),

            const SizedBox(height: 16),
          ],

          _brandName(),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        if (showLogo) ...[
          _logo(),

          const SizedBox(width: 12),
        ],

        _brandName(),
      ],
    );
  }
}
