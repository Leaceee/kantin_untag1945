
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../providers/customer_cart_provider.dart';

import '../../theme/app_colors.dart';

import '../../widgets/app_brand.dart';
import '../../widgets/catalog_card.dart';

import 'customer_cart_page.dart';
import 'customer_product_detail_page.dart';
import 'customer_stand_catalog_page.dart';

// =====================================
// HELPER DATA API
// =====================================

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

String _text(dynamic value, [String fallback = '']) {
  final result = value?.toString().trim() ?? '';

  return result.isEmpty ? fallback : result;
}

int? _id(dynamic value) {
  return int.tryParse(value.toString());
}

// =====================================
// MODEL DATA BERANDA
// =====================================

class _HomeData {
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> stands;

  const _HomeData({
    required this.products,
    required this.stands,
  });
}

// =====================================
// CUSTOMER HOME PAGE
// =====================================

class CustomerHomePage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;

  final VoidCallback? onOpenCart;
  final VoidCallback? onOpenProfile;

  const CustomerHomePage({
    super.key,
    required this.api,
    required this.onLogout,
    this.onOpenCart,
    this.onOpenProfile,
  });

  @override
  State<CustomerHomePage> createState() =>
      _CustomerHomePageState();
}

class _CustomerHomePageState
    extends State<CustomerHomePage> {
  final _searchController = TextEditingController();

  final _menuKey = GlobalKey();

  String _category = 'all';

  late Future<_HomeData> _future;

  @override
  void initState() {
    super.initState();

    _future = _loadHome();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =====================================
  // LOAD KATALOG DARI API
  // =====================================

  Future<_HomeData> _loadHome() async {
    final results = await Future.wait([
      widget.api.request('get_popular_menu'),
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

    final standMap = <int, Map<String, dynamic>>{};

    for (final stand in stands) {
      final id = _id(stand['id']);

      if (id != null) {
        standMap[id] = stand;
      }
    }

    final normalizedProducts = products.map((product) {
      final stand = standMap[_id(product['stand_id'])];

      return <String, dynamic>{
        ...product,

        'stand_name': _text(
          product['stand_name'],
          _text(stand?['name'], 'Stand Kantin'),
        ),

        'stand_number':
            product['stand_number'] ?? stand?['stand_number'],

        'stand_is_open':
            stand?['is_open'] ??
            product['stand_is_open'] ??
            true,
      };
    }).toList();

    return _HomeData(
      products: normalizedProducts,
      stands: stands,
    );
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadHome();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  // =====================================
  // BUKA KERANJANG
  // =====================================

  Future<void> _openCart() async {
    if (widget.onOpenCart != null) {
      widget.onOpenCart!();
      return;
    }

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
  // BUKA PROFIL
  // =====================================

  Future<void> _openProfile() async {
    if (widget.onOpenProfile != null) {
      widget.onOpenProfile!();
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Keluar Akun'),

          content: const Text(
            'Apakah kamu yakin ingin keluar?',
          ),

          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),

              child: const Text('Batal'),
            ),

            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),

              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (mounted && confirmed == true) {
      widget.onLogout();
    }
  }

  // =====================================
  // BUKA DETAIL PRODUK
  // =====================================

  Future<void> _openProduct(
    Map<String, dynamic> product,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CustomerProductDetailPage(
          product: product,

          standOpen: customerBool(
            product['stand_is_open'],
          ),
        ),
      ),
    );

    if (mounted) {
      await _refresh();
    }
  }

  // =====================================
  // BUKA DETAIL STAND
  // =====================================

  Future<void> _openStand(
    Map<String, dynamic> stand,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CustomerStandCatalogPage(
          api: widget.api,
          stand: stand,
        ),
      ),
    );

    if (mounted) {
      await _refresh();
    }
  }

  // =====================================
  // PENCARIAN PRODUK
  // =====================================

  List<Map<String, dynamic>> _filteredProducts(
    List<Map<String, dynamic>> products,
  ) {
    final search =
        _searchController.text.trim().toLowerCase();

    return products.where((product) {
      final type = _text(product['type']);

      final matchesCategory =
          _category == 'all' ||
          _category == type;

      final searchable = [
        product['name'],
        product['description'],
        product['category'],
        product['stand_name'],
      ].map((value) => _text(value).toLowerCase()).join(' ');

      final matchesSearch =
          search.isEmpty ||
          searchable.contains(search);

      return matchesCategory && matchesSearch;
    }).toList();
  }

  // =====================================
  // PENCARIAN STAND
  // =====================================

  List<Map<String, dynamic>> _filteredStands(
    List<Map<String, dynamic>> stands,
  ) {
    final search =
        _searchController.text.trim().toLowerCase();

    return stands.where((stand) {
      final searchable = [
        stand['name'],
        stand['description'],
        'stand ${stand['stand_number']}',
      ].map((value) => _text(value).toLowerCase()).join(' ');

      return search.isEmpty ||
          searchable.contains(search);
    }).toList();
  }

  // =====================================
  // GANTI KATEGORI
  // =====================================

  void _selectCategory(String value) {
    setState(() {
      _category = value;
    });
  }

  void _showMenu() {
    FocusScope.of(context).unfocus();

    setState(() {
      _category = 'all';
      _searchController.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final menuContext = _menuKey.currentContext;

      if (menuContext != null) {
        Scrollable.ensureVisible(
          menuContext,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
          alignment: 0.05,
        );
      }
    });
  }

  // =====================================
  // APP BAR
  // =====================================

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: AppColors.surface,

      automaticallyImplyLeading: false,

      title: const FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,

        child: AppBrand(
          fontSize: 21,
          logoSize: 36,
        ),
      ),

      actions: [
        Consumer<CustomerCartProvider>(
          builder: (context, cart, child) {
            return IconButton(
              tooltip: 'Keranjang',

              onPressed: _openCart,

              icon: Badge(
                isLabelVisible: cart.totalQuantity > 0,

                backgroundColor: AppColors.primary,

                label: Text(
                  '${cart.totalQuantity}',
                ),

                child: const Icon(
                  Icons.shopping_bag_outlined,
                  color: AppColors.textPrimary,
                  size: 26,
                ),
              ),
            );
          },
        ),

        const SizedBox(width: 4),

        Padding(
          padding: const EdgeInsets.only(right: 16),

          child: InkWell(
            onTap: _openProfile,
            borderRadius: BorderRadius.circular(24),

            child: CircleAvatar(
              radius: 19,
              backgroundColor: AppColors.primaryLight,

              child: Text(
                _initials(),

                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _initials() {
    final name = widget.api.name.trim();

    if (name.isEmpty) return 'M';

    return name
        .split(RegExp(r'\s+'))
        .take(2)
        .map(
          (word) => String.fromCharCode(
            word.runes.first,
          ).toUpperCase(),
        )
        .join();
  }

  // =====================================
  // HEADER DAN SEARCH BAR
  // =====================================

  Widget _header() {
    final fullName = widget.api.name.trim();

    final firstName = fullName.isEmpty
        ? 'Mahasiswa'
        : fullName.split(RegExp(r'\s+')).first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          'Halo, $firstName! 👋',

          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Mau makan apa hari ini?',

          style: TextStyle(
            fontSize: 28,
            height: 1.25,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            color: AppColors.textPrimary,
          ),
        ),

        const SizedBox(height: 20),

        TextField(
          controller: _searchController,

          textInputAction: TextInputAction.search,

          onChanged: (_) {
            setState(() {});
          },

          decoration: InputDecoration(
            hintText: _category == 'stands'
                ? 'Cari stand kantin...'
                : 'Cari makanan atau minuman...',

            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 24,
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

            fillColor: AppColors.surface,
          ),
        ),
      ],
    );
  }

  // =====================================
  // BANNER
  // =====================================

  Widget _banner() {
    return Container(
      width: double.infinity,

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: [
            AppColors.primary,
            AppColors.primaryDark,
          ],
        ),
      ),

      clipBehavior: Clip.antiAlias,

      child: Stack(
        children: [
          Positioned(
            top: -65,
            right: -45,

            child: Container(
              width: 220,
              height: 220,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: Colors.white.withValues(
                  alpha: 0.08,
                ),
              ),
            ),
          ),

          Positioned(
            bottom: -90,
            right: 25,

            child: Container(
              width: 180,
              height: 180,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: Colors.white.withValues(
                  alpha: 0.06,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(22),

            child: Row(
              children: [
                Expanded(
                  flex: 3,

                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      const Text(
                        'KANTIN KAMPUS',

                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.5,
                        ),
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        'Lapar di tengah kuliah?',

                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'Pesan sekarang, ambil tanpa antre.',

                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 16),

                      ElevatedButton(
                        onPressed: _showMenu,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,

                          foregroundColor:
                              AppColors.primary,

                          minimumSize: const Size(0, 40),

                          padding:
                              const EdgeInsets.symmetric(
                            horizontal: 16,
                          ),

                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(10),
                          ),
                        ),

                        child: const Text(
                          'Lihat Menu',

                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  flex: 2,

                  child: Container(
                    padding: const EdgeInsets.all(15),

                    decoration: BoxDecoration(
                      color: Colors.white.withValues(
                        alpha: 0.12,
                      ),

                      shape: BoxShape.circle,
                    ),

                    child: const FittedBox(
                      fit: BoxFit.scaleDown,

                      child: Icon(
                        Icons.ramen_dining_rounded,
                        color: Colors.white,
                        size: 95,
                      ),
                    ),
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
  // CATEGORY BUTTON
  // =====================================

  Widget _categoryButton({
    required String value,
    required String label,
    required IconData icon,
  }) {
    final selected = _category == value;

    return Expanded(
      child: InkWell(
        onTap: () => _selectCategory(value),

        borderRadius: BorderRadius.circular(18),

        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 5,
          ),

          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),

                width: 58,
                height: 58,

                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primary
                      : AppColors.surface,

                  borderRadius:
                      BorderRadius.circular(20),

                  border: Border.all(
                    color: selected
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                ),

                child: Icon(
                  icon,

                  size: 27,

                  color: selected
                      ? Colors.white
                      : AppColors.primary,
                ),
              ),

              const SizedBox(height: 9),

              Text(
                label,
                maxLines: 1,

                style: TextStyle(
                  fontSize: 12,

                  color: selected
                      ? AppColors.primary
                      : AppColors.textSecondary,

                  fontWeight: selected
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categories() {
    return Row(
      children: [
        _categoryButton(
          value: 'all',
          label: 'Semua',
          icon: Icons.grid_view_rounded,
        ),

        _categoryButton(
          value: 'food',
          label: 'Makanan',
          icon: Icons.restaurant_rounded,
        ),

        _categoryButton(
          value: 'drink',
          label: 'Minuman',
          icon: Icons.local_drink_outlined,
        ),

        _categoryButton(
          value: 'stands',
          label: 'Stand',
          icon: Icons.storefront_rounded,
        ),
      ],
    );
  }

  // =====================================
  // TITLE SECTION
  // =====================================

  String get _sectionTitle {
    switch (_category) {
      case 'food':
        return 'Menu Makanan';

      case 'drink':
        return 'Menu Minuman';

      case 'stands':
        return 'Stand Kantin';

      default:
        return 'Menu Populer';
    }
  }

  Widget _sectionHeader(int total) {
    return Row(
      key: _menuKey,

      children: [
        Expanded(
          child: Text(
            _sectionTitle,

            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),

        Text(
          _category == 'stands'
              ? '$total stand'
              : '$total menu',

          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // =====================================
  // PRODUCT GRID
  // =====================================

  Widget _productGrid(
    List<Map<String, dynamic>> products,
  ) {
    return GridView.builder(
      padding: EdgeInsets.zero,

      shrinkWrap: true,

      physics: const NeverScrollableScrollPhysics(),

      gridDelegate:
          const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 250,
        mainAxisExtent: 265,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),

      itemCount: products.length,

      itemBuilder: (context, index) {
        final product = products[index];

        return CatalogProductCard(
          product: product,

          standOpen: customerBool(
            product['stand_is_open'],
          ),

          onTap: () => _openProduct(product),
        );
      },
    );
  }

  // =====================================
  // STAND LIST
  // =====================================

  Widget _standList(
    List<Map<String, dynamic>> stands,
  ) {
    return Column(
      children: [
        for (final stand in stands)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),

            child: CatalogStandCard(
              stand: stand,

              onTap: () => _openStand(stand),
            ),
          ),
      ],
    );
  }

  // =====================================
  // EMPTY STATE
  // =====================================

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 45,
      ),

      child: Center(
        child: Column(
          children: [
            Container(
              width: 85,
              height: 85,

              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),

              child: const Icon(
                Icons.search_off_rounded,
                color: AppColors.primary,
                size: 40,
              ),
            ),

            const SizedBox(height: 18),

            const Text(
              'Belum ada hasil',

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Coba gunakan kata kunci atau kategori lain.',

              textAlign: TextAlign.center,

              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),

            const SizedBox(height: 16),

            TextButton(
              onPressed: _showMenu,

              child: const Text('Lihat Menu Populer'),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // KONTEN KATALOG
  // =====================================

  Widget _catalogContent() {
    return FutureBuilder<_HomeData>(
      future: _future,

      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 60),

            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return _CatalogError(
            message: snapshot.error.toString(),

            onRetry: () => _refresh(),
          );
        }

        final data = snapshot.data;

        if (data == null) {
          return _emptyState();
        }

        final products = _filteredProducts(
          data.products,
        );

        final stands = _filteredStands(
          data.stands,
        );

        final showStands = _category == 'stands';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            _sectionHeader(
              showStands
                  ? stands.length
                  : products.length,
            ),

            const SizedBox(height: 16),

            if (showStands)
              stands.isEmpty
                  ? _emptyState()
                  : _standList(stands)
            else
              products.isEmpty
                  ? _emptyState()
                  : _productGrid(products),

            // AKSES CEPAT DAFTAR STAND

            if (!showStands &&
                data.stands.isNotEmpty &&
                _searchController.text.trim().isEmpty) ...[
              const SizedBox(height: 26),

              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Jelajahi Stand',

                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),

                  TextButton(
                    onPressed: () =>
                        _selectCategory('stands'),

                    child: const Text('Lihat semua'),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              _standList(
                data.stands.take(3).toList(),
              ),
            ],
          ],
        );
      },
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

      body: RefreshIndicator(
        onRefresh: _refresh,

        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),

          keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,

          padding: const EdgeInsets.fromLTRB(
            16, 24, 16, 24,
          ),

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
                    _header(),

                    const SizedBox(height: 24),

                    _banner(),

                    const SizedBox(height: 24),

                    _categories(),

                    const SizedBox(height: 26),

                    _catalogContent(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// =====================================
// ERROR STATE
// =====================================

class _CatalogError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _CatalogError({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.primary,
              size: 52,
            ),

            const SizedBox(height: 16),

            const Text(
              'Gagal memuat katalog',

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              message.replaceFirst('Exception: ', ''),

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: onRetry,

              icon: const Icon(Icons.refresh_rounded),

              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
