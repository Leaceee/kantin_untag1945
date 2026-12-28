
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/product_image_url.dart';
import '../providers/customer_cart_provider.dart';

// =====================================
// FORMAT RUPIAH
// =====================================

String catalogRupiah(dynamic value) {
  final number = num.tryParse(value.toString()) ?? 0;

  return 'Rp${number.round().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  )}';
}

// =====================================
// GAMBAR KATALOG
// =====================================

class CatalogImage extends StatelessWidget {
  final dynamic imageUrl;
  final IconData placeholder;
  final double? width;
  final double? height;

  const CatalogImage({
    super.key,
    required this.imageUrl,
    this.placeholder = Icons.restaurant_rounded,
    this.width,
    this.height,
  });

  Widget _fallback() {
    return Container(
      width: width,
      height: height,
      color: AppColors.primarySoft,
      alignment: Alignment.center,
      child: Icon(
        placeholder,
        size: 42,
        color: AppColors.primary.withValues(alpha: 0.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = resolveProductImage(imageUrl).toString();

    if (url.isEmpty || url == 'null') {
      return _fallback();
    }

    return Image.network(
      url,
      width: width,
      height: height,
      fit: BoxFit.cover,

      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;

        return Container(
          color: AppColors.background,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
            ),
          ),
        );
      },

      errorBuilder: (context, error, stackTrace) {
        return _fallback();
      },
    );
  }
}

// =====================================
// PRODUCT CARD
// =====================================

class CatalogProductCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final bool standOpen;
  final VoidCallback onTap;

  const CatalogProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.standOpen = true,
  });

  @override
  Widget build(BuildContext context) {
    final name = product['name']?.toString() ?? 'Produk';

    final standName = product['stand_name']?.toString() ??
        'Stand ${product['stand_number'] ?? '-'}';

    final isDrink =
        product['type']?.toString() == 'drink';

    final available = customerProductAvailable(
      product,
      standOpen: standOpen,
    );

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: onTap,

        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.border,
            ),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // =====================================
              // FOTO PRODUK
              // =====================================

              Expanded(
                child: Stack(
                  fit: StackFit.expand,

                  children: [
                    CatalogImage(
                      imageUrl: product['image_url'],

                      placeholder: isDrink
                          ? Icons.local_drink_outlined
                          : Icons.restaurant_rounded,
                    ),

                    if (!available)
                      Container(
                        color: Colors.black.withValues(
                          alpha: 0.35,
                        ),

                        alignment: Alignment.center,

                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),

                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius:
                                BorderRadius.circular(8),
                          ),

                          child: Text(
                            standOpen
                                ? 'Tidak tersedia'
                                : 'Stand tutup',

                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // =====================================
              // INFORMASI PRODUK
              // =====================================

              Padding(
                padding: const EdgeInsets.all(12),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.storefront_outlined,
                          size: 13,
                          color: AppColors.textSecondary,
                        ),

                        const SizedBox(width: 5),

                        Expanded(
                          child: Text(
                            standName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,

                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      name,

                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,

                            child: Text(
                              catalogRupiah(product['price']),

                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 6),

                        SizedBox(
                          width: 34,
                          height: 34,

                          child: IconButton(
                            tooltip: 'Lihat detail produk',

                            onPressed: available
                                ? onTap
                                : null,

                            padding: EdgeInsets.zero,

                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,

                              disabledBackgroundColor:
                                  AppColors.border,

                              disabledForegroundColor:
                                  AppColors.textDisabled,

                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(10),
                              ),
                            ),

                            icon: const Icon(
                              Icons.add_rounded,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================
// STAND CARD
// =====================================

class CatalogStandCard extends StatelessWidget {
  final Map<String, dynamic> stand;
  final VoidCallback onTap;

  const CatalogStandCard({
    super.key,
    required this.stand,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isOpen = customerBool(stand['is_open']);

    final totalProducts =
        stand['total_products'] ??
        stand['product_count'];

    final description =
        stand['description']?.toString() ?? '';

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: onTap,

        child: Container(
          padding: const EdgeInsets.all(14),

          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.border,
            ),
          ),

          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),

                child: CatalogImage(
                  imageUrl: stand['image_url'],
                  placeholder: Icons.storefront_rounded,
                  width: 85,
                  height: 95,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Stand ${stand['stand_number'] ?? '-'}',

                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      stand['name']?.toString() ??
                          'Stand Kantin',

                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(
                        fontSize: 17,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 4),

                      Text(
                        description,

                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),

                    Wrap(
                      spacing: 8,
                      runSpacing: 6,

                      crossAxisAlignment:
                          WrapCrossAlignment.center,

                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),

                          decoration: BoxDecoration(
                            color: isOpen
                                ? AppColors.successLight
                                : AppColors.errorLight,

                            borderRadius:
                                BorderRadius.circular(20),
                          ),

                          child: Text(
                            isOpen ? 'Buka' : 'Tutup',

                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,

                              color: isOpen
                                  ? AppColors.successDark
                                  : AppColors.error,
                            ),
                          ),
                        ),

                        if (totalProducts != null)
                          Text(
                            '$totalProducts menu',

                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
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
}
