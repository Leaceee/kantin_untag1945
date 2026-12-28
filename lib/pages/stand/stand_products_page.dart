import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/catalog_card.dart';

import 'stand_product_form_page.dart';

class StandProductsPage extends StatefulWidget {
  final ApiService api;

  const StandProductsPage({super.key, required this.api});

  @override
  State<StandProductsPage> createState() => _StandProductsPageState();
}

class _StandProductsPageState extends State<StandProductsPage> {
  final _searchController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _future;

  String _category = 'all';
  String _statusFilter = 'all';

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _loadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =====================================
  // HELPER DATA
  // =====================================

  String _text(dynamic value, [String fallback = '-']) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? fallback : text;
  }

  bool _bool(dynamic value) {
    return value == true ||
        value == 1 ||
        value.toString() == '1' ||
        value.toString().toLowerCase() == 'true';
  }

  num? _number(dynamic value) {
    final number = num.tryParse(value?.toString() ?? '');

    if (number == null || !number.isFinite) {
      return null;
    }

    return number;
  }

  int? _productId(Map<String, dynamic> product) {
    return int.tryParse(product['id'].toString());
  }

  int? _stock(Map<String, dynamic> product) {
    if (product['stock'] == null) return null;

    return int.tryParse(product['stock'].toString()) ?? 0;
  }

  bool _isActive(Map<String, dynamic> product) {
    return product['is_active'] == null ? true : _bool(product['is_active']);
  }

  bool _isAvailable(Map<String, dynamic> product) {
    return _bool(product['is_available']);
  }

  bool _isOutOfStock(Map<String, dynamic> product) {
    final stock = _stock(product);

    return stock != null && stock <= 0;
  }

  String _productStatus(Map<String, dynamic> product) {
    if (!_isActive(product)) {
      return 'inactive';
    }

    if (_isOutOfStock(product)) {
      return 'out_of_stock';
    }

    if (!_isAvailable(product)) {
      return 'unavailable';
    }

    return 'available';
  }

  List<Map<String, dynamic>> _rows(dynamic result) {
    if (result is List) {
      return result
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (result is Map) {
      for (final key in ['products', 'menu', 'items', 'menu_items', 'data']) {
        if (result[key] is List) {
          return _rows(result[key]);
        }
      }

      if (result['data'] is Map) {
        return _rows(result['data']);
      }
    }

    throw const FormatException('Format data produk tidak sesuai.');
  }

  // =====================================
  // LOAD PRODUK
  // =====================================

  Future<List<Map<String, dynamic>>> _loadProducts() async {
    final result = await widget.api.request('stand_get_products');

    final products = _rows(result);

    products.sort((a, b) => (_productId(b) ?? 0).compareTo(_productId(a) ?? 0));

    return products;
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadProducts();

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
  // MESSAGE
  // =====================================

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
      );
  }

  // =====================================
  // TAMBAH / EDIT PRODUK
  // =====================================

  Future<void> _openForm({Map<String, dynamic>? product}) async {
    if (_busy) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StandProductFormPage(api: widget.api, product: product),
      ),
    );

    if (mounted) {
      await _refresh();
    }
  }

  // =====================================
  // UPDATE KETERSEDIAAN PRODUK
  // =====================================

  Future<void> _updateAvailability(
    Map<String, dynamic> product,
    bool available,
  ) async {
    if (_busy || !_isActive(product)) return;

    final id = _productId(product);

    if (id == null || id < 1) {
      _message('ID produk tidak valid.');
      return;
    }

    if (available && _isOutOfStock(product)) {
      _message('Stok produk habis. Tambahkan stok terlebih dahulu.');
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await widget.api.request(
        'stand_update_availability',
        data: {'product_id': id, 'is_available': available ? 1 : 0},
      );

      if (!mounted) return;

      _message(
        available
            ? 'Produk berhasil diaktifkan.'
            : 'Produk sementara tidak tersedia.',
      );

      await _refresh();
    } catch (e) {
      _message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // =====================================
  // HAPUS PRODUK
  // =====================================

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    if (_busy || !_isActive(product)) return;

    final id = _productId(product);

    if (id == null || id < 1) {
      _message('ID produk tidak valid.');
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      final confirmed = await showDialog<bool>(
        context: context,

        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Hapus Produk?'),

            content: Text(
              'Produk ${_text(product['name'])} '
              'akan dinonaktifkan dari katalog. '
              'Apakah kamu yakin?',
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },

                child: const Text('Batal'),
              ),

              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },

                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),

                child: const Text('Hapus'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) {
        return;
      }

      await widget.api.request(
        'stand_delete_product',
        data: {'product_id': id},
      );

      if (!mounted) return;

      _message('Produk berhasil dihapus dari katalog.');

      await _refresh();
    } catch (e) {
      _message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // =====================================
  // FILTER PRODUK
  // =====================================

  List<Map<String, dynamic>> _filteredProducts(
    List<Map<String, dynamic>> products,
  ) {
    final search = _searchController.text.trim().toLowerCase();

    return products.where((product) {
      final type = _text(product['type'], '').toLowerCase();

      final searchable = [
        product['name'],
        product['category'],
        product['description'],
      ].map((value) => _text(value, '').toLowerCase()).join(' ');

      final matchesSearch = search.isEmpty || searchable.contains(search);

      final matchesCategory = _category == 'all' || type == _category;

      final matchesStatus =
          _statusFilter == 'all' || _productStatus(product) == _statusFilter;

      return matchesSearch && matchesCategory && matchesStatus;
    }).toList();
  }

  // =====================================
  // APP BAR
  // =====================================

  PreferredSizeWidget _appBar() {
    return AppBar(
      automaticallyImplyLeading: false,

      backgroundColor: AppColors.surface,

      foregroundColor: AppColors.textPrimary,

      title: const Text('Produk Saya'),

      actions: [
        IconButton(
          tooltip: 'Refresh Produk',

          onPressed: _busy ? null : _refresh,

          icon: const Icon(Icons.refresh_rounded),
        ),

        const SizedBox(width: 8),
      ],
    );
  }

  // =====================================
  // HEADER MANAJEMEN PRODUK
  // =====================================

  Widget _header() {
    return Container(
      width: double.infinity,

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),

      clipBehavior: Clip.antiAlias,

      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -35,

            child: Container(
              width: 190,
              height: 190,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(22),

            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      const Text(
                        'Kelola Menu Stand',

                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'Atur produk, harga, stok, '
                        'dan ketersediaan menu.',

                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 20),

                      ElevatedButton.icon(
                        onPressed: _busy ? null : () => _openForm(),

                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,

                          foregroundColor: AppColors.primary,

                          minimumSize: const Size(0, 44),
                        ),

                        icon: const Icon(Icons.add_rounded),

                        label: const Text('Tambah Produk'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                const Icon(
                  Icons.inventory_2_outlined,
                  color: Colors.white70,
                  size: 60,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATISTIC CARD
  // =====================================

  Widget _statCard({
    required String title,
    required int value,
    required IconData icon,
    required Color color,
    required Color background,
    required String filter,
  }) {
    final selected = _statusFilter == filter;

    return Material(
      color: AppColors.surface,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),

        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
        ),
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(18),

        onTap: () {
          setState(() {
            _statusFilter = filter;
          });
        },

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                width: 40,
                height: 40,

                decoration: BoxDecoration(
                  color: background,

                  borderRadius: BorderRadius.circular(12),
                ),

                child: Icon(icon, size: 22, color: color),
              ),

              const SizedBox(height: 12),

              Text(
                '$value',

                style: TextStyle(
                  color: color,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                title,

                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // STATISTIK PRODUK
  // =====================================

  Widget _statistics(List<Map<String, dynamic>> products) {
    final available = products
        .where((p) => _productStatus(p) == 'available')
        .length;

    final outOfStock = products
        .where((p) => _productStatus(p) == 'out_of_stock')
        .length;

    final unavailable = products
        .where((p) => _productStatus(p) == 'unavailable')
        .length;

    final cards = [
      _statCard(
        title: 'Total Produk',
        value: products.length,
        icon: Icons.inventory_2_outlined,
        color: AppColors.primary,
        background: AppColors.primarySoft,
        filter: 'all',
      ),

      _statCard(
        title: 'Tersedia',
        value: available,
        icon: Icons.check_circle_outline,
        color: AppColors.successDark,
        background: AppColors.successLight,
        filter: 'available',
      ),

      _statCard(
        title: 'Stok Habis',
        value: outOfStock,
        icon: Icons.warning_amber_rounded,
        color: AppColors.error,
        background: AppColors.errorLight,
        filter: 'out_of_stock',
      ),

      _statCard(
        title: 'Tidak Tersedia',
        value: unavailable,
        icon: Icons.visibility_off_outlined,
        color: AppColors.warningDark,
        background: AppColors.warningLight,
        filter: 'unavailable',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720
            ? 4
            : constraints.maxWidth < 280
            ? 1
            : 2;

        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,

          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  // =====================================
  // SEARCH BAR
  // =====================================

  Widget _searchBar() {
    return TextField(
      controller: _searchController,

      textInputAction: TextInputAction.search,

      onChanged: (_) {
        setState(() {});
      },

      decoration: InputDecoration(
        hintText: 'Cari nama atau kategori produk...',

        prefixIcon: const Icon(Icons.search_rounded),

        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  setState(() {
                    _searchController.clear();
                  });
                },

                icon: const Icon(Icons.close_rounded),
              ),
      ),
    );
  }

  // =====================================
  // FILTER CHIP
  // =====================================

  Widget _filterChip({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(title),

      selected: selected,

      showCheckmark: false,

      selectedColor: AppColors.primary,

      backgroundColor: AppColors.surface,

      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),

      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,

        color: selected ? Colors.white : AppColors.textSecondary,
      ),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),

      onSelected: (_) => onTap(),
    );
  }

  Widget _categoryFilters() {
    const categories = {'all': 'Semua', 'food': 'Makanan', 'drink': 'Minuman'};

    return Wrap(
      spacing: 8,
      runSpacing: 6,

      children: [
        for (final entry in categories.entries)
          _filterChip(
            title: entry.value,

            selected: _category == entry.key,

            onTap: () {
              setState(() {
                _category = entry.key;
              });
            },
          ),
      ],
    );
  }

  Widget _statusFilters() {
    const statuses = {
      'all': 'Semua Status',
      'available': 'Tersedia',
      'out_of_stock': 'Stok Habis',
      'unavailable': 'Tidak Tersedia',
      'inactive': 'Nonaktif',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: Row(
        children: [
          for (final entry in statuses.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),

              child: _filterChip(
                title: entry.value,

                selected: _statusFilter == entry.key,

                onTap: () {
                  setState(() {
                    _statusFilter = entry.key;
                  });
                },
              ),
            ),
        ],
      ),
    );
  }

  // =====================================
  // STATUS BADGE
  // =====================================

  Widget _statusBadge(Map<String, dynamic> product) {
    final status = _productStatus(product);

    final String label;
    final Color color;
    final Color background;

    switch (status) {
      case 'available':
        label = 'Tersedia';
        color = AppColors.successDark;
        background = AppColors.successLight;
        break;

      case 'out_of_stock':
        label = 'Stok Habis';
        color = AppColors.error;
        background = AppColors.errorLight;
        break;

      case 'inactive':
        label = 'Nonaktif';
        color = AppColors.textSecondary;
        background = AppColors.background;
        break;

      default:
        label = 'Tidak Tersedia';
        color = AppColors.warningDark;
        background = AppColors.warningLight;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),

      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),

      child: Text(
        label,

        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // =====================================
  // BARIS INFORMASI HARGA
  // =====================================

  Widget _infoRow(
    String title,
    String value, {
    Color color = AppColors.textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Expanded(
            child: Text(
              title,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              value,

              textAlign: TextAlign.end,

              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // PRODUCT CARD
  // =====================================

  Widget _productCard(Map<String, dynamic> product) {
    final active = _isActive(product);
    final available = _isAvailable(product);
    final stock = _stock(product);

    final price = _number(product['price']);
    final cost = _number(product['cost_price']);

    final profit = price != null && cost != null ? price - cost : null;

    final isDrink = _text(product['type']) == 'drink';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(22),

        border: Border.all(color: AppColors.border),
      ),

      clipBehavior: Clip.antiAlias,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          // FOTO PRODUK

          SizedBox(
            height: 160,
            width: double.infinity,

            child: Stack(
              fit: StackFit.expand,

              children: [
                CatalogImage(
                  imageUrl: product['image_url'],

                  placeholder: isDrink
                      ? Icons.local_drink_outlined
                      : Icons.restaurant_rounded,
                ),

                Positioned(top: 12, right: 12, child: _statusBadge(product)),
              ],
            ),
          ),

          // INFORMASI PRODUK
          Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Row(
                  children: [
                    Icon(
                      isDrink
                          ? Icons.local_drink_outlined
                          : Icons.restaurant_rounded,

                      size: 15,
                      color: AppColors.primary,
                    ),

                    const SizedBox(width: 6),

                    Expanded(
                      child: Text(
                        _text(
                          product['category'],
                          isDrink ? 'Minuman' : 'Makanan',
                        ),

                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Text(
                  _text(product['name']),

                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  price == null ? '-' : catalogRupiah(price),

                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  _text(product['description'], 'Belum ada deskripsi.'),

                  maxLines: 2,

                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),

                const Divider(height: 30),

                _infoRow(
                  'Harga Modal',

                  cost == null ? '-' : catalogRupiah(cost),
                ),

                _infoRow(
                  'Laba Kotor / Produk',

                  profit == null ? '-' : catalogRupiah(profit),

                  color: profit == null
                      ? AppColors.textSecondary
                      : profit < 0
                      ? AppColors.error
                      : AppColors.successDark,
                ),

                _infoRow(
                  'Stok Tersedia',

                  stock == null ? 'Tidak dibatasi' : '$stock pcs',

                  color: _isOutOfStock(product)
                      ? AppColors.error
                      : AppColors.textPrimary,
                ),

                const Divider(height: 28),

                // KETERSEDIAAN PRODUK
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          const Text(
                            'Ketersediaan',

                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            !active
                                ? 'Produk nonaktif'
                                : available
                                ? 'Diizinkan dijual'
                                : 'Penjualan dijeda',

                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Switch(
                      value: active && available,

                      activeThumbColor: AppColors.primary,

                      onChanged: _busy || !active
                          ? null
                          : (value) {
                              _updateAvailability(product, value);
                            },
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // ACTION BUTTON
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy || !active
                            ? null
                            : () => _openForm(product: product),

                        icon: const Icon(Icons.edit_outlined, size: 18),

                        label: const Text('Edit Produk'),
                      ),
                    ),

                    const SizedBox(width: 10),

                    SizedBox(
                      width: 48,
                      height: 48,

                      child: IconButton(
                        tooltip: 'Hapus Produk',

                        onPressed: _busy || !active
                            ? null
                            : () => _deleteProduct(product),

                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.errorLight,

                          foregroundColor: AppColors.error,

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),

                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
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

  // =====================================
  // RESPONSIVE PRODUCT LIST
  // =====================================

  Widget _productList(List<Map<String, dynamic>> products) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1050
            ? 3
            : constraints.maxWidth >= 640
            ? 2
            : 1;

        final width = (constraints.maxWidth - (columns - 1) * 16) / columns;

        return Wrap(
          spacing: 16,
          runSpacing: 16,

          children: [
            for (final product in products)
              SizedBox(width: width, child: _productCard(product)),
          ],
        );
      },
    );
  }

  // =====================================
  // RESET FILTER
  // =====================================

  void _resetFilter() {
    setState(() {
      _category = 'all';
      _statusFilter = 'all';
      _searchController.clear();
    });
  }

  // =====================================
  // EMPTY STATE
  // =====================================

  Widget _emptyState(bool noProducts) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        children: [
          Container(
            width: 90,
            height: 90,

            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),

            child: Icon(
              noProducts
                  ? Icons.inventory_2_outlined
                  : Icons.search_off_rounded,

              color: AppColors.primary,
              size: 42,
            ),
          ),

          const SizedBox(height: 20),

          Text(
            noProducts ? 'Belum Ada Produk' : 'Produk Tidak Ditemukan',

            textAlign: TextAlign.center,

            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),

          const SizedBox(height: 10),

          Text(
            noProducts
                ? 'Tambahkan menu pertama stand kamu.'
                : 'Coba gunakan kata kunci atau filter lain.',

            textAlign: TextAlign.center,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: _busy
                ? null
                : noProducts
                ? () => _openForm()
                : _resetFilter,

            icon: Icon(
              noProducts ? Icons.add_rounded : Icons.filter_alt_off_outlined,
            ),

            label: Text(noProducts ? 'Tambah Produk' : 'Reset Filter'),
          ),
        ],
      ),
    );
  }

  // =====================================
  // ERROR STATE
  // =====================================

  Widget _errorState(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.primary,
              size: 56,
            ),

            const SizedBox(height: 20),

            const Text(
              'Gagal Memuat Produk',

              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 12),

            Text(
              message.replaceFirst('Exception: ', ''),

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _busy ? null : _refresh,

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

      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _errorState(snapshot.error.toString());
          }

          final products = snapshot.data ?? <Map<String, dynamic>>[];

          final filtered = _filteredProducts(products);

          return RefreshIndicator(
            onRefresh: _refresh,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

              padding: const EdgeInsets.all(16),

              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,

                      children: [
                        if (_busy) ...[
                          const LinearProgressIndicator(),

                          const SizedBox(height: 16),
                        ],

                        _header(),

                        const SizedBox(height: 24),

                        const Text(
                          'Ringkasan Produk',

                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 16),

                        _statistics(products),

                        const SizedBox(height: 24),

                        _searchBar(),

                        const SizedBox(height: 12),

                        _categoryFilters(),

                        const SizedBox(height: 4),

                        _statusFilters(),

                        const SizedBox(height: 24),

                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Daftar Produk',

                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),

                            Text(
                              '${filtered.length} produk',

                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        if (filtered.isEmpty)
                          _emptyState(products.isEmpty)
                        else
                          _productList(filtered),

                        const SizedBox(height: 24),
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
