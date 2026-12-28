
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_colors.dart';
import '../../providers/customer_cart_provider.dart';
import '../../widgets/catalog_card.dart';

import 'customer_cart_page.dart';

class CustomerProductDetailPage extends StatefulWidget {
  final Map<String, dynamic> product;
  final bool standOpen;

  const CustomerProductDetailPage({
    super.key,
    required this.product,
    required this.standOpen,
  });

  @override
  State<CustomerProductDetailPage> createState() =>
      _CustomerProductDetailPageState();
}

class _CustomerProductDetailPageState
    extends State<CustomerProductDetailPage> {
  final _noteController = TextEditingController();

  int _quantity = 1;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  // =====================================
  // HELPER DATA PRODUK
  // =====================================

  Map<String, dynamic> get _product =>
      widget.product;

  String _text(
    dynamic value, [
    String fallback = '',
  ]) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? fallback : text;
  }

  int? get _productId =>
      int.tryParse(
        _product['id'].toString(),
      );

  String get _productName =>
      _text(
        _product['name'],
        'Produk',
      );

  String get _standName =>
      _text(
        _product['stand_name'],
        'Stand ${_product['stand_number'] ?? '-'}',
      );

  String get _description =>
      _text(
        _product['description'],
        'Belum ada deskripsi produk.',
      );

  bool get _isDrink =>
      _text(_product['type']).toLowerCase() == 'drink';

  int get _price {
    final value = num.tryParse(
      _product['price'].toString(),
    );

    if (value == null || !value.isFinite) {
      return 0;
    }

    return value.round();
  }

  int? get _stock {
    if (_product['stock'] == null) {
      return null;
    }

    return int.tryParse(
          _product['stock'].toString(),
        ) ??
        0;
  }

  bool get _available {
    return _productId != null &&
        _productId! > 0 &&
        _price > 0 &&
        customerProductAvailable(
          _product,

          standOpen: widget.standOpen,
        );
  }

  // =====================================
  // CEK JUMLAH PRODUK DALAM KERANJANG
  // =====================================

  int _quantityInCart(
    CustomerCartProvider cart,
  ) {
    return cart.items.fold<int>(
      0,

      (total, item) {
        if (item.productId == _productId) {
          return total + item.quantity;
        }

        return total;
      },
    );
  }

  // =====================================
  // MAKSIMAL JUMLAH PEMESANAN
  // =====================================

  int _remainingQuantity(
    CustomerCartProvider cart,
  ) {
    if (!_available) return 0;

    // Produk dengan stok null mengikuti
    // batas kuantitas lokal 99.

    final limit = _stock ?? 99;

    final remaining =
        limit - _quantityInCart(cart);

    return remaining > 0 ? remaining : 0;
  }

  int _selectedQuantity(
    CustomerCartProvider cart,
  ) {
    final remaining = _remainingQuantity(cart);

    if (remaining <= 0) return 0;

    return _quantity.clamp(
      1,
      remaining,
    ).toInt();
  }

  // =====================================
  // PESAN STATUS PRODUK
  // =====================================

  String _availabilityLabel() {
    if (!widget.standOpen) {
      return 'Stand sedang tutup';
    }

    if (_stock != null && _stock! <= 0) {
      return 'Stok habis';
    }

    if (!_available) {
      return 'Tidak tersedia';
    }

    return 'Tersedia';
  }

  // =====================================
  // BUKA KERANJANG
  // =====================================

  Future<void> _openCart() async {
    if (!mounted) return;

    FocusScope.of(context).unfocus();

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CustomerCartPage(),
      ),
    );
  }

  // =====================================
  // TAMBAH PRODUK KE KERANJANG
  // =====================================

  void _addToCart() {
    FocusScope.of(context).unfocus();

    final cart =
        context.read<CustomerCartProvider>();

    final quantity = _selectedQuantity(cart);

    if (!_available || quantity <= 0) {
      _showMessage(
        'Produk tidak tersedia atau batas '
        'jumlah pemesanan sudah tercapai.',
      );

      return;
    }

    final note = _noteController.text.trim();

    if (note.length > 100) {
      _showMessage(
        'Catatan maksimal 100 karakter.',
      );

      return;
    }

    final before = _quantityInCart(cart);

    try {
      cart.addProduct(
        product: _product,

        quantity: quantity,

        note: note,

        standOpen: widget.standOpen,
      );

      final added =
          _quantityInCart(cart) - before;

      if (added <= 0) {
        _showMessage(
          'Produk belum berhasil ditambahkan.',
        );

        return;
      }

      setState(() {
        _quantity = 1;
        _noteController.clear();
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '$added × $_productName '
              'ditambahkan ke keranjang.',
            ),

            behavior: SnackBarBehavior.floating,

            action: SnackBarAction(
              label: 'Lihat',

              textColor: Colors.white,

              onPressed: () {
                if (mounted) {
                  _openCart();
                }
              },
            ),
          ),
        );
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst(
          'Exception: ',
          '',
        ),
      );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
  }

  // =====================================
  // APP BAR
  // =====================================

  PreferredSizeWidget _appBar() {
    return AppBar(
      title: const Text('Detail Produk'),

      actions: [
        Consumer<CustomerCartProvider>(
          builder: (context, cart, child) {
            return IconButton(
              tooltip: 'Keranjang',

              onPressed: _openCart,

              icon: Badge(
                isLabelVisible:
                    cart.totalQuantity > 0,

                backgroundColor:
                    AppColors.primary,

                label: Text(
                  '${cart.totalQuantity}',
                ),

                child: const Icon(
                  Icons.shopping_bag_outlined,
                ),
              ),
            );
          },
        ),

        const SizedBox(width: 8),
      ],
    );
  }

  // =====================================
  // STATUS PRODUK
  // =====================================

  Widget _statusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 7,
      ),

      decoration: BoxDecoration(
        color: _available
            ? AppColors.successLight
            : AppColors.errorLight,

        borderRadius:
            BorderRadius.circular(30),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            _available
                ? Icons.check_circle_rounded
                : Icons.info_outline,

            size: 15,

            color: _available
                ? AppColors.successDark
                : AppColors.error,
          ),

          const SizedBox(width: 6),

          Text(
            _availabilityLabel(),

            style: TextStyle(
              fontSize: 11,

              fontWeight:
                  FontWeight.w600,

              color: _available
                  ? AppColors.successDark
                  : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // FOTO PRODUK
  // =====================================

  Widget _productImage() {
    return ClipRRect(
      borderRadius:
          BorderRadius.circular(24),

      child: AspectRatio(
        aspectRatio: 1.2,

        child: Stack(
          fit: StackFit.expand,

          children: [
            CatalogImage(
              imageUrl:
                  _product['image_url'],

              placeholder: _isDrink
                  ? Icons.local_drink_outlined
                  : Icons.restaurant_rounded,
            ),

            if (!_available)
              Container(
                color: Colors.black.withValues(
                  alpha: 0.2,
                ),
              ),

            Positioned(
              top: 16,
              right: 16,

              child: _statusBadge(),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // INFORMASI PRODUK
  // =====================================

  Widget _productInformation() {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,

          children: [
            _tag(
              Icons.storefront_outlined,
              _standName,
            ),

            _tag(
              _isDrink
                  ? Icons.local_drink_outlined
                  : Icons.restaurant_rounded,

              _text(
                _product['category'],
                _isDrink
                    ? 'Minuman'
                    : 'Makanan',
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        Text(
          _productName,

          style: const TextStyle(
            fontSize: 30,

            color: AppColors.textPrimary,

            fontWeight: FontWeight.w800,

            letterSpacing: -0.8,
          ),
        ),

        const SizedBox(height: 10),

        Text(
          catalogRupiah(_price),

          style: const TextStyle(
            color: AppColors.primary,

            fontSize: 28,

            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 22),

        const Text(
          'Deskripsi',

          style: TextStyle(
            fontSize: 17,

            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 10),

        Text(
          _description,

          style: const TextStyle(
            color: AppColors.textSecondary,

            fontSize: 14,

            height: 1.7,
          ),
        ),

        const Divider(height: 36),
      ],
    );
  }

  Widget _tag(
    IconData icon,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),

      decoration: BoxDecoration(
        color: AppColors.primarySoft,

        borderRadius:
            BorderRadius.circular(10),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            icon,

            color: AppColors.primary,

            size: 16,
          ),

          const SizedBox(width: 6),

          Flexible(
            child: Text(
              label,

              style: const TextStyle(
                fontSize: 12,

                color: AppColors.primary,

                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // INPUT CATATAN
  // =====================================

  Widget _noteSection(
    CustomerCartProvider cart,
  ) {
    final enabled =
        _remainingQuantity(cart) > 0;

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        const Row(
          children: [
            Expanded(
              child: Text(
                'Catatan Pesanan',

                style: TextStyle(
                  fontSize: 17,

                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ),

            Text(
              'Opsional',

              style: TextStyle(
                fontSize: 12,

                color:
                    AppColors.textSecondary,
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        const Text(
          'Punya permintaan khusus untuk menu ini?',

          style: TextStyle(
            fontSize: 13,

            color:
                AppColors.textSecondary,
          ),
        ),

        const SizedBox(height: 12),

        TextField(
          controller: _noteController,

          enabled: enabled,

          maxLines: 3,

          maxLength: 100,

          decoration: const InputDecoration(
            hintText:
                'Contoh: sambal dipisah, '
                'tidak pakai bawang...',
          ),
        ),
      ],
    );
  }

  // =====================================
  // QUANTITY BUTTON
  // =====================================

  Widget _quantityButton({
    required IconData icon,
    required VoidCallback? onPressed,
    bool primary = false,
  }) {
    return SizedBox(
      width: 44,
      height: 44,

      child: IconButton(
        onPressed: onPressed,

        padding: EdgeInsets.zero,

        style: IconButton.styleFrom(
          backgroundColor: primary
              ? AppColors.primary
              : AppColors.primarySoft,

          foregroundColor: primary
              ? Colors.white
              : AppColors.primary,

          disabledBackgroundColor:
              AppColors.border,

          disabledForegroundColor:
              AppColors.textDisabled,

          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(12),
          ),
        ),

        icon: Icon(
          icon,
          size: 22,
        ),
      ),
    );
  }

  // =====================================
  // QUANTITY SELECTOR
  // =====================================

  Widget _quantitySection(
    CustomerCartProvider cart,
  ) {
    final remaining =
        _remainingQuantity(cart);

    final selected =
        _selectedQuantity(cart);

    final inCart =
        _quantityInCart(cart);

    final stock = _stock;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.background,

        borderRadius:
            BorderRadius.circular(18),

        border: Border.all(
          color: AppColors.border,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Jumlah',

                  style: TextStyle(
                    fontSize: 16,

                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
              ),

              _quantityButton(
                icon: Icons.remove_rounded,

                onPressed: selected > 1
                    ? () {
                        setState(() {
                          _quantity =
                              selected - 1;
                        });
                      }
                    : null,
              ),

              SizedBox(
                width: 42,

                child: Text(
                  '$selected',

                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    fontSize: 19,

                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),

              _quantityButton(
                icon: Icons.add_rounded,

                primary: true,

                onPressed:
                    selected < remaining
                        ? () {
                            setState(() {
                              _quantity =
                                  selected + 1;
                            });
                          }
                        : null,
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,

                size: 17,

                color:
                    AppColors.textSecondary,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  stock == null
                      ? 'Stok tidak dibatasi'
                      : 'Stok tersedia: $stock',

                  style: const TextStyle(
                    fontSize: 12,

                    color:
                        AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),

          if (inCart > 0) ...[
            const SizedBox(height: 8),

            Text(
              '$inCart produk sudah ada '
              'di keranjang.',

              style: const TextStyle(
                color: AppColors.primary,

                fontSize: 12,

                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ],

          if (_available && remaining == 0) ...[
            const SizedBox(height: 8),

            const Text(
              'Jumlah maksimum sudah '
              'dimasukkan ke keranjang.',

              style: TextStyle(
                color: AppColors.warningDark,

                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =====================================
  // FORM INFORMASI PRODUK
  // =====================================

  Widget _detailContent(
    CustomerCartProvider cart,
  ) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        _productInformation(),

        _noteSection(cart),

        const SizedBox(height: 16),

        _quantitySection(cart),
      ],
    );
  }

  // =====================================
  // BOTTOM ADD TO CART
  // =====================================

  Widget _bottomSummary(
    CustomerCartProvider cart,
  ) {
    final quantity =
        _selectedQuantity(cart);

    final total = _price * quantity;

    final canAdd =
        _available && quantity > 0;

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
              alpha: 0.04,
            ),

            blurRadius: 16,

            offset: const Offset(0, -4),
          ),
        ],
      ),

      child: SafeArea(
        top: false,

        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            16, 16, 16, 16,
          ),

          child: Center(
            heightFactor: 1,

            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(
                maxWidth: 1100,
              ),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Total Harga',

                          style: TextStyle(
                            fontSize: 14,

                            color:
                                AppColors.textSecondary,
                          ),
                        ),
                      ),

                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,

                          child: Text(
                            catalogRupiah(total),

                            style: const TextStyle(
                              fontSize: 25,

                              color:
                                  AppColors.primary,

                              fontWeight:
                                  FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  SizedBox(
                    width: double.infinity,
                    height: 56,

                    child: ElevatedButton.icon(
                      onPressed:
                          canAdd
                              ? _addToCart
                              : null,

                      icon: const Icon(
                        Icons.shopping_bag_outlined,
                      ),

                      label: Text(
                        canAdd
                            ? 'Tambah ke Keranjang'
                            : !_available
                                ? _availabilityLabel()
                                : 'Batas Stok Tercapai',

                        style: const TextStyle(
                          fontWeight:
                              FontWeight.w700,
                        ),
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

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    final cart =
        context.watch<CustomerCartProvider>();

    return Scaffold(
      backgroundColor: AppColors.surface,

      appBar: _appBar(),

      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop =
              constraints.maxWidth >= 850;

          return SingleChildScrollView(
            keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior.onDrag,

            padding: EdgeInsets.all(
              isDesktop ? 32 : 16,
            ),

            child: Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(
                  maxWidth: 1100,
                ),

                child: isDesktop

                    // DESKTOP LAYOUT

                    ? Row(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,

                        children: [
                          Expanded(
                            flex: 5,

                            child: _productImage(),
                          ),

                          const SizedBox(width: 32),

                          Expanded(
                            flex: 5,

                            child:
                                _detailContent(cart),
                          ),
                        ],
                      )

                    // MOBILE LAYOUT

                    : Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,

                        children: [
                          _productImage(),

                          const SizedBox(height: 24),

                          _detailContent(cart),

                          const SizedBox(height: 24),
                        ],
                      ),
              ),
            ),
          );
        },
      ),

      bottomNavigationBar:
          _bottomSummary(cart),
    );
  }
}
