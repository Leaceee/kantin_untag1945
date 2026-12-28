
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../providers/customer_cart_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/catalog_card.dart';

import 'customer_cart_page.dart';
import 'customer_product_detail_page.dart';

class CustomerStandCatalogPage extends StatefulWidget {
  final ApiService api;
  final Map<String, dynamic> stand;

  const CustomerStandCatalogPage({
    super.key,
    required this.api,
    required this.stand,
  });

  @override
  State<CustomerStandCatalogPage> createState() =>
      _CustomerStandCatalogPageState();
}

// =====================================
// MODEL DATA KATALOG
// =====================================

class _StandData {
  final Map<String, dynamic> stand;
  final List<Map<String, dynamic>> products;

  const _StandData({
    required this.stand,
    required this.products,
  });
}

class _CustomerStandCatalogPageState
    extends State<CustomerStandCatalogPage> {
  final _searchController = TextEditingController();

  late Future<_StandData> _future;

  String _category = 'all';

  @override
  void initState() {
    super.initState();

    _future = _loadMenu();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =====================================
  // HELPER DATA
  // =====================================

  String _text(dynamic value, [String fallback = '']) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? fallback : text;
  }

  int? _id(dynamic value) {
    return int.tryParse(value.toString());
  }

  List<Map<String, dynamic>> _rows(
    dynamic result,
    List<String> keys,
  ) {
    if (result is List) {
      return result
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (result is Map) {
      for (final key in keys) {
        if (result[key] is List) {
          return _rows(result[key], []);
        }
      }

      if (result['data'] is Map) {
        return _rows(result['data'], keys);
      }
    }

    throw const FormatException(
      'Format data katalog tidak sesuai.',
    );
  }

  // =====================================
  // LOAD MENU DARI API
  // =====================================

  Future<_StandData> _loadMenu() async {
    final standId = _id(widget.stand['id']);

    if (standId == null || standId < 1) {
      throw Exception('ID stand tidak valid.');
    }

    final results = await Future.wait([
      widget.api.request(
        'get_stand_menu',
        data: {
          'stand_id': standId,
        },
      ),

      widget.api.request('get_stands'),
    ]);

    final products = _rows(
      results[0],
      ['products', 'menu', 'items', 'menu_items', 'data'],
    );

    final stands = _rows(
      results[1],
      ['stands', 'items', 'data'],
    );

    final matches = stands.where(
      (stand) => _id(stand['id']) == standId,
    );

    // Jika stand tidak ditemukan dalam daftar aktif,
    // anggap pemesanan tidak tersedia.

    final currentStand = matches.isNotEmpty
        ? matches.first
        : <String, dynamic>{
            ...widget.stand,
            'is_open': false,
          };

    final normalizedProducts = products.map((product) {
      return <String, dynamic>{
        ...product,

        'stand_id': standId,

        'stand_name': currentStand['name'],

        'stand_number': currentStand['stand_number'],

        'stand_is_open': currentStand['is_open'],
      };
    }).toList();

    return _StandData(
      stand: currentStand,
      products: normalizedProducts,
    );
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadMenu();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan FutureBuilder.
    }
  }

  // =====================================
  // BUKA KERANJANG
  // =====================================

  Future<void> _openCart() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CustomerCartPage(),
      ),
    );

    if (mounted) {
      await _refresh();
    }
  }

  // =====================================
  // BUKA DETAIL PRODUK
  // =====================================

  Future<void> _openProduct(
    Map<String, dynamic> product,
    bool standOpen,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CustomerProductDetailPage(
          product: product,
          standOpen: standOpen,
        ),
      ),
    );

    if (mounted) {
      await _refresh();
    }
  }

  // =====================================
  // FILTER PRODUK
  // =====================================

  List<Map<String, dynamic>> _filteredProducts(
    List<Map<String, dynamic>> products,
  ) {
    final search =
        _searchController.text.trim().toLowerCase();

    return products.where((product) {
      final type =
          _text(product['type']).toLowerCase();

      final matchesCategory =
          _category == 'all' ||
          type == _category;

      final searchable = [
        product['name'],
        product['description'],
        product['category'],
      ].map((value) {
        return _text(value).toLowerCase();
      }).join(' ');

      return matchesCategory &&
          (search.isEmpty ||
              searchable.contains(search));
    }).toList();
  }

  // =====================================
  // FORMAT JAM OPERASIONAL
  // =====================================

  String _formatTime(dynamic value) {
    final time = _text(value);

    final match = RegExp(
      r'^(\d{1,2}):(\d{2})',
    ).firstMatch(time);

    if (match == null) return '';

    return '${match.group(1)!.padLeft(2, '0')}.'
        '${match.group(2)}';
  }

  // =====================================
  // APP BAR
  // =====================================

  PreferredSizeWidget _appBar() {
    return AppBar(
      title: const Text('Detail Stand'),

      actions: [
        Consumer<CustomerCartProvider>(
          builder: (context, cart, child) {
            return IconButton(
              tooltip: 'Keranjang',

              onPressed: _openCart,

              icon: Badge(
                isLabelVisible:
                    cart.totalQuantity > 0,

                backgroundColor: AppColors.primary,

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
  // STATUS STAND
  // =====================================

  Widget _statusBadge(bool standOpen) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 7,
      ),

      decoration: BoxDecoration(
        color: standOpen
            ? AppColors.successLight
            : AppColors.errorLight,

        borderRadius: BorderRadius.circular(30),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            standOpen
                ? Icons.check_circle_rounded
                : Icons.cancel_outlined,

            size: 15,

            color: standOpen
                ? AppColors.successDark
                : AppColors.error,
          ),

          const SizedBox(width: 6),

          Text(
            standOpen
                ? 'Sedang buka'
                : 'Sedang tutup',

            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,

              color: standOpen
                  ? AppColors.successDark
                  : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // HERO IMAGE & INFORMASI STAND
  // =====================================

  Widget _standHeader(
    Map<String, dynamic> stand,
    bool standOpen,
    int totalProducts,
  ) {
    final openingTime = _formatTime(
      stand['opening_time'],
    );

    final closingTime = _formatTime(
      stand['closing_time'],
    );

    final description = _text(
      stand['description'],
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),

        border: Border.all(
          color: AppColors.border,
        ),
      ),

      clipBehavior: Clip.antiAlias,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          // FOTO STAND

          SizedBox(
            width: double.infinity,
            height: 220,

            child: Stack(
              fit: StackFit.expand,

              children: [
                CatalogImage(
                  imageUrl: stand['image_url'],

                  placeholder:
                      Icons.storefront_rounded,
                ),

                Positioned(
                  top: 16,
                  left: 16,

                  child: _statusBadge(standOpen),
                ),
              ],
            ),
          ),

          // INFORMASI STAND

          Padding(
            padding: const EdgeInsets.all(20),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text(
                  'STAND ${stand['stand_number'] ?? '-'}',

                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  _text(
                    stand['name'],
                    'Stand Kantin',
                  ),

                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),

                if (description.isNotEmpty) ...[
                  const SizedBox(height: 10),

                  Text(
                    description,

                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ],

                const Divider(height: 32),

                Wrap(
                  spacing: 20,
                  runSpacing: 12,

                  children: [
                    if (openingTime.isNotEmpty &&
                        closingTime.isNotEmpty)
                      _information(
                        Icons.schedule_rounded,
                        '$openingTime – $closingTime WIB',
                      ),

                    _information(
                      Icons.restaurant_menu_rounded,
                      '$totalProducts menu',
                    ),

                    _information(
                      Icons.location_on_outlined,
                      'Kantin Kampus',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _information(
    IconData icon,
    String label,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Icon(
          icon,
          color: AppColors.primary,
          size: 18,
        ),

        const SizedBox(width: 6),

        Text(
          label,

          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // =====================================
  // SEARCH BAR
  // =====================================

  Widget _searchBar() {
    return TextField(
      controller: _searchController,

      onChanged: (_) {
        setState(() {});
      },

      decoration: InputDecoration(
        hintText: 'Cari menu stand ini...',

        prefixIcon: const Icon(
          Icons.search_rounded,
        ),

        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',

                onPressed: () {
                  setState(() {
                    _searchController.clear();
                  });
                },

                icon: const Icon(
                  Icons.close_rounded,
                ),
              ),
      ),
    );
  }

  // =====================================
  // FILTER KATEGORI
  // =====================================

  Widget _categoryChip(
    String value,
    String label,
    IconData icon,
  ) {
    final selected = _category == value;

    return ChoiceChip(
      selected: selected,

      showCheckmark: false,

      selectedColor: AppColors.primary,

      backgroundColor: AppColors.surface,

      side: BorderSide(
        color: selected
            ? AppColors.primary
            : AppColors.border,
      ),

      avatar: Icon(
        icon,

        size: 18,

        color: selected
            ? Colors.white
            : AppColors.primary,
      ),

      label: Text(label),

      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,

        color: selected
            ? Colors.white
            : AppColors.textSecondary,
      ),

      onSelected: (_) {
        setState(() {
          _category = value;
        });
      },

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
      ),
    );
  }

  Widget _categories() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,

      children: [
        _categoryChip(
          'all',
          'Semua',
          Icons.grid_view_rounded,
        ),

        _categoryChip(
          'food',
          'Makanan',
          Icons.restaurant_rounded,
        ),

        _categoryChip(
          'drink',
          'Minuman',
          Icons.local_drink_outlined,
        ),
      ],
    );
  }

  // =====================================
  // PERINGATAN STAND TUTUP
  // =====================================

  Widget _closedNotice() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.warningLight,

        borderRadius: BorderRadius.circular(14),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppColors.warningDark,
          ),

          SizedBox(width: 12),

          Expanded(
            child: Text(
              'Stand sedang tutup. Kamu masih bisa '
              'melihat menu, tetapi belum bisa '
              'melakukan pemesanan.',

              style: TextStyle(
                color: AppColors.warningDark,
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
  // PRODUCT GRID
  // =====================================

  Widget _productGrid(
    List<Map<String, dynamic>> products,
    bool standOpen,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final int columns;

        if (width < 300) {
          columns = 1;
        } else if (width < 600) {
          columns = 2;
        } else if (width < 850) {
          columns = 3;
        } else if (width < 1100) {
          columns = 4;
        } else {
          columns = 5;
        }

        return GridView.builder(
          shrinkWrap: true,

          padding: EdgeInsets.zero,

          physics:
              const NeverScrollableScrollPhysics(),

          gridDelegate:
              SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 265,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),

          itemCount: products.length,

          itemBuilder: (context, index) {
            final product = products[index];

            return CatalogProductCard(
              product: product,

              standOpen: standOpen,

              onTap: () => _openProduct(
                product,
                standOpen,
              ),
            );
          },
        );
      },
    );
  }

  // =====================================
  // EMPTY STATE
  // =====================================

  Widget _emptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(
        vertical: 40,
      ),

      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.restaurant_menu_rounded,
              color: AppColors.textDisabled,
              size: 58,
            ),

            SizedBox(height: 14),

            Text(
              'Menu tidak ditemukan',

              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),

            SizedBox(height: 8),

            Text(
              'Coba kata kunci atau kategori lain.',

              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // ERROR STATE
  // =====================================

  Widget _errorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.primary,
              size: 50,
            ),

            const SizedBox(height: 16),

            const Text(
              'Gagal memuat menu',

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              message,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _refresh,

              icon: const Icon(Icons.refresh),

              label: const Text('Coba Lagi'),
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
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: _appBar(),

      body: FutureBuilder<_StandData>(
        future: _future,

        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return _errorState(
              snapshot.error.toString(),
            );
          }

          final data = snapshot.data;

          if (data == null) {
            return _emptyState();
          }

          final stand = data.stand;

          final standOpen = customerBool(
            stand['is_open'],
          );

          final products = _filteredProducts(
            data.products,
          );

          return RefreshIndicator(
            onRefresh: _refresh,

            child: ListView(
              physics:
                  const AlwaysScrollableScrollPhysics(),

              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,

              padding: const EdgeInsets.all(16),

              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 1200,
                    ),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        _standHeader(
                          stand,
                          standOpen,
                          data.products.length,
                        ),

                        if (!standOpen) ...[
                          const SizedBox(height: 16),

                          _closedNotice(),
                        ],

                        const SizedBox(height: 24),

                        _searchBar(),

                        const SizedBox(height: 16),

                        _categories(),

                        const SizedBox(height: 24),

                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Daftar Menu',

                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight:
                                      FontWeight.w800,
                                ),
                              ),
                            ),

                            Text(
                              '${products.length} menu',

                              style: const TextStyle(
                                fontSize: 12,
                                color:
                                    AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        if (products.isEmpty)
                          _emptyState()
                        else
                          _productGrid(
                            products,
                            standOpen,
                          ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
