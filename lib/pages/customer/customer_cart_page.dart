import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/customer_cart_provider.dart';
import '../../services/api_service.dart';

import '../../theme/app_colors.dart';

import '../../widgets/catalog_card.dart';
import '../../widgets/checkout_components.dart';

import 'customer_checkout_page.dart';

class CustomerCartPage extends StatelessWidget {
  final VoidCallback? onBrowse;

  const CustomerCartPage({super.key, this.onBrowse});

  // =====================================
  // KEMBALI KE KATALOG
  // =====================================

  void _browse(BuildContext context) {
    if (onBrowse != null) {
      onBrowse!();
      return;
    }

    Navigator.of(context).maybePop();
  }

  // =====================================
  // PESAN ERROR
  // =====================================

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // =====================================
  // UPDATE QUANTITY
  // =====================================

  void _updateQuantity(
  BuildContext context,
  CustomerCartProvider cart,
  CustomerCartItem item,
  int quantity,
) {
  try {
    cart.updateQuantity(
      productId: item.productId,
      note: item.note,
      quantity: quantity,
    );
  } catch (e) {
    _message(
      context,
      e.toString().replaceFirst('Exception: ', ''),
    );
  }
}

  // =====================================
  // HAPUS PRODUK
  // =====================================

  Future<void> _removeItem(
  BuildContext context,
  CustomerCartProvider cart,
  CustomerCartItem item,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Hapus Produk?'),
        content: Text(
          'Hapus ${item.productName} dari keranjang?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Hapus'),
          ),
        ],
      );
    },
  );

  if (!context.mounted || confirmed != true) {
    return;
  }

  try {
    cart.removeItem(
      productId: item.productId,
      note: item.note,
    );
  } catch (e) {
    _message(
      context,
      e.toString().replaceFirst('Exception: ', ''),
    );
  }
}

  // =====================================
  // LANJUT CHECKOUT
  // =====================================

  Future<void> _openCheckout(BuildContext context) async {
    final cart = context.read<CustomerCartProvider>();

    if (cart.isEmpty) return;

    final api = context.read<ApiService>();

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => CustomerCheckoutPage(api: api)),
    );
  }

  // =====================================
  // TOMBOL QUANTITY
  // =====================================

  Widget _quantityButton({
    required IconData icon,
    required VoidCallback? onPressed,
    bool primary = false,
  }) {
    return SizedBox(
      width: 36,
      height: 36,

      child: IconButton(
        onPressed: onPressed,

        padding: EdgeInsets.zero,

        style: IconButton.styleFrom(
          backgroundColor: primary ? AppColors.primary : AppColors.primarySoft,

          foregroundColor: primary ? Colors.white : AppColors.primary,

          disabledBackgroundColor: AppColors.background,

          disabledForegroundColor: AppColors.textDisabled,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),

        icon: Icon(icon, size: 19),
      ),
    );
  }

  // =====================================
  // QUANTITY SELECTOR
  // =====================================

  Widget _quantitySelector(
    BuildContext context,
    CustomerCartProvider cart,
    CustomerCartItem item,
  ) {
    final maxQuantity = cart.maxQuantityForItem(item);

    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        _quantityButton(
          icon: Icons.remove_rounded,

          onPressed: item.quantity > 1
              ? () => _updateQuantity(context, cart, item, item.quantity - 1)
              : null,
        ),

        SizedBox(
          width: 36,

          child: Text(
            '${item.quantity}',

            textAlign: TextAlign.center,

            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),

        _quantityButton(
          icon: Icons.add_rounded,

          primary: true,

          onPressed: item.quantity < maxQuantity
              ? () => _updateQuantity(context, cart, item, item.quantity + 1)
              : null,
        ),
      ],
    );
  }

  // =====================================
  // CARD ITEM KERANJANG
  // =====================================

  Widget _cartItem(
    BuildContext context,
    CustomerCartProvider cart,
    CustomerCartItem item,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          // FOTO PRODUK

          ClipRRect(
            borderRadius: BorderRadius.circular(14),

            child: CatalogImage(imageUrl: item.imageUrl, width: 76, height: 76),
          ),

          const SizedBox(width: 12),

          // INFORMASI PRODUK
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Expanded(
                      child: Text(
                        item.productName,

                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),

                    IconButton(
                      tooltip: 'Hapus produk',

                      visualDensity: VisualDensity.compact,

                      onPressed: () => _removeItem(context, cart, item),

                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),

                Text(
                  '${catalogRupiah(item.price)} / pcs',

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),

                // CATATAN PRODUK
                if (item.note.isNotEmpty) ...[
                  const SizedBox(height: 8),

                  Container(
                    padding: const EdgeInsets.all(8),

                    decoration: BoxDecoration(
                      color: AppColors.background,

                      borderRadius: BorderRadius.circular(8),
                    ),

                    child: Text(
                      'Catatan: ${item.note}',

                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                Wrap(
                  alignment: WrapAlignment.spaceBetween,

                  crossAxisAlignment: WrapCrossAlignment.center,

                  spacing: 12,
                  runSpacing: 10,

                  children: [
                    Text(
                      catalogRupiah(item.subtotal),

                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    _quantitySelector(context, cart, item),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // GROUP PRODUK BERDASARKAN STAND
  // =====================================

  Widget _standGroup(
    BuildContext context,
    CustomerCartProvider cart,
    int standId,
    List<CustomerCartItem> items,
  ) {
    return CheckoutSection(
      title: items.first.standName,

      icon: Icons.storefront_outlined,

      children: [
        for (int i = 0; i < items.length; i++) ...[
          _cartItem(context, cart, items[i]),

          if (i < items.length - 1) const Divider(height: 12),
        ],

        const Divider(height: 24),

        Row(
          children: [
            const Expanded(
              child: Text(
                'Subtotal Stand',

                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ),

            Text(
              catalogRupiah(cart.subtotalForStand(standId)),

              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // =====================================
  // INFORMASI MULTI-STAND
  // =====================================

  Widget _orderInformation(CustomerCartProvider cart) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.primarySoft,

        borderRadius: BorderRadius.circular(16),
      ),

      child: Row(
        children: [
          const Icon(
            Icons.shopping_bag_outlined,
            color: AppColors.primary,
            size: 28,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  '${cart.totalQuantity} produk '
                  'dari ${cart.totalStands} stand',

                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Semua pesanan dapat dibayar '
                  'dalam satu transaksi.',

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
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
  // EMPTY CART
  // =====================================

  Widget _emptyCart(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Container(
              width: 128,
              height: 128,

              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),

              child: const Icon(
                Icons.shopping_bag_outlined,
                color: AppColors.primary,
                size: 60,
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'Keranjang masih kosong',

              textAlign: TextAlign.center,

              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Yuk, cari makanan dan minuman '
              'favoritmu dari berbagai stand kantin.',

              textAlign: TextAlign.center,

              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.6,
              ),
            ),

            const SizedBox(height: 26),

            ElevatedButton.icon(
              onPressed: () => _browse(context),

              icon: const Icon(Icons.restaurant_menu_rounded),

              label: const Text('Jelajahi Menu'),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CustomerCartProvider>();

    final groups = cart.groupedItems;

    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        title: const Text('Keranjang Saya'),

        actions: [
          IconButton(
            tooltip: 'Tambah produk',

            onPressed: () => _browse(context),

            icon: const Icon(Icons.add_shopping_cart_rounded),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: cart.isEmpty
          ? _emptyCart(context)
          : ListView(
              padding: const EdgeInsets.all(16),

              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        const CheckoutSteps(activeStep: 0),

                        const SizedBox(height: 16),

                        _orderInformation(cart),

                        const SizedBox(height: 24),

                        const Text(
                          'Daftar Pesanan',

                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 16),

                        for (final entry in groups.entries) ...[
                          if (entry.value.isNotEmpty)
                            _standGroup(context, cart, entry.key, entry.value),

                          const SizedBox(height: 16),
                        ],

                        SizedBox(
                          width: double.infinity,

                          child: OutlinedButton.icon(
                            onPressed: () => _browse(context),

                            icon: const Icon(Icons.add_rounded),

                            label: const Text('Tambah Menu Lain'),
                          ),
                        ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),

      bottomNavigationBar: cart.isEmpty
          ? null
          : CheckoutTotalBar(
              total: catalogRupiah(cart.totalPrice),

              description:
                  '${cart.totalQuantity} produk '
                  '• ${cart.totalStands} stand',

              buttonText: 'Lanjut Checkout',

              onPressed: () => _openCheckout(context),
            ),
    );
  }
}
