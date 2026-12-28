
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// =====================================
// INDIKATOR TAHAPAN TRANSAKSI
// =====================================

class CheckoutSteps extends StatelessWidget {
  final int activeStep;

  const CheckoutSteps({
    super.key,
    required this.activeStep,
  });

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Keranjang',
      'Checkout',
      'Pembayaran',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 18,
      ),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),

        border: Border.all(
          color: AppColors.border,
        ),
      ),

      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 34,
                    height: 34,

                    decoration: BoxDecoration(
                      color: i < activeStep
                          ? AppColors.successLight
                          : i == activeStep
                              ? AppColors.primary
                              : AppColors.background,

                      shape: BoxShape.circle,
                    ),

                    child: Center(
                      child: i < activeStep
                          ? const Icon(
                              Icons.check_rounded,
                              color: AppColors.successDark,
                              size: 19,
                            )
                          : Text(
                              '${i + 1}',

                              style: TextStyle(
                                color: i == activeStep
                                    ? Colors.white
                                    : AppColors.textDisabled,

                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    labels[i],

                    textAlign: TextAlign.center,

                    style: TextStyle(
                      fontSize: 11,

                      fontWeight: i == activeStep
                          ? FontWeight.w700
                          : FontWeight.w400,

                      color: i == activeStep
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            if (i < labels.length - 1)
              Container(
                width: 22,
                height: 2,

                margin: const EdgeInsets.only(
                  bottom: 22,
                ),

                color: i < activeStep
                    ? AppColors.primary
                    : AppColors.border,
              ),
          ],
        ],
      ),
    );
  }
}

// =====================================
// CARD SECTION
// =====================================

class CheckoutSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const CheckoutSection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(
          color: AppColors.border,
        ),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 39,
                height: 39,

                decoration: BoxDecoration(
                  color: AppColors.primarySoft,

                  borderRadius:
                      BorderRadius.circular(12),
                ),

                child: Icon(
                  icon,
                  color: AppColors.primary,
                  size: 21,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  title,

                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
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
}

// =====================================
// BOTTOM TOTAL BAR
// =====================================

class CheckoutTotalBar extends StatelessWidget {
  final String total;
  final String title;
  final String buttonText;
  final String? description;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;

  const CheckoutTotalBar({
    super.key,
    required this.total,
    required this.buttonText,
    required this.onPressed,
    this.title = 'Total Pesanan',
    this.description,
    this.icon = Icons.arrow_forward_rounded,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,

        border: const Border(
          top: BorderSide(
            color: AppColors.border,
          ),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: 0.05,
            ),

            blurRadius: 20,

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
              constraints: const BoxConstraints(
                maxWidth: 900,
              ),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            Text(
                              title,

                              style: const TextStyle(
                                color:
                                    AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),

                            if (description != null)
                              Text(
                                description!,

                                style: const TextStyle(
                                  color:
                                      AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 12),

                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,

                          child: Text(
                            total,

                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  SizedBox(
                    width: double.infinity,

                    child: ElevatedButton.icon(
                      onPressed:
                          loading ? null : onPressed,

                      icon: loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,

                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color:
                                    AppColors.textSecondary,
                              ),
                            )
                          : Icon(icon),

                      label: Text(
                        loading
                            ? 'Memproses...'
                            : buttonText,

                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
