
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/payment_components.dart';

import 'stand_order_detail_page.dart';

class StandOrdersPage extends StatefulWidget {
  final ApiService api;

  const StandOrdersPage({
    super.key,
    required this.api,
  });

  @override
  State<StandOrdersPage> createState() =>
      _StandOrdersPageState();
}

class _StandOrdersPageState extends State<StandOrdersPage> {
  final _searchController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _future;

  String _filter = 'all';
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _future = _loadOrders();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =====================================
  // LOAD PESANAN
  // =====================================

  Future<List<Map<String, dynamic>>> _loadOrders() async {
    final result = await widget.api.request(
      'stand_get_orders',
    );

    final orders = StandOrderData.listFrom(result);

    orders.sort(
      (a, b) => (StandOrderData.id(b) ?? 0)
          .compareTo(StandOrderData.id(a) ?? 0),
    );

    return orders;
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadOrders();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  // =====================================
  // BUKA DETAIL PESANAN
  // =====================================

  Future<void> _openDetail(
    Map<String, dynamic> order,
  ) async {
    if (_opening) return;

    final id = StandOrderData.id(order);

    if (id == null || id < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ID pesanan stand tidak valid.'),
        ),
      );

      return;
    }

    _opening = true;

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StandOrderDetailPage(
            api: widget.api,
            standOrderId: id,
          ),
        ),
      );

      if (mounted) {
        await _refresh();
      }
    } finally {
      _opening = false;
    }
  }

  // =====================================
  // FILTER PESANAN
  // =====================================

  List<Map<String, dynamic>> _filteredOrders(
    List<Map<String, dynamic>> orders,
  ) {
    final keyword =
        _searchController.text.trim().toLowerCase();

    return orders.where((order) {
      final status = StandOrderData.status(order);

      final searchable = [
        order['code'],
        order['customer_name'],
        order['nim'],
        order['pickup_time'],
      ].map(
        (value) => StandOrderData.text(value, '')
            .toLowerCase(),
      ).join(' ');

      final matchesFilter =
          _filter == 'all' || status == _filter;

      final matchesSearch =
          keyword.isEmpty ||
          searchable.contains(keyword);

      return matchesFilter && matchesSearch;
    }).toList();
  }

  int _count(
    List<Map<String, dynamic>> orders,
    String status,
  ) {
    return orders.where(
      (order) => StandOrderData.status(order) == status,
    ).length;
  }

  void _changeFilter(String value) {
    setState(() {
      _filter = value;
    });
  }

  // =====================================
  // HEADER
  // =====================================

  Widget _header(
    List<Map<String, dynamic>> orders,
  ) {
    final pending = orders.where(
      (order) =>
          StandOrderData.status(order) == 'pending' &&
          StandOrderData.paid(order),
    ).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),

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
              width: 190,
              height: 190,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: Colors.white.withValues(
                  alpha: 0.08,
                ),
              ),
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Row(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    color: Colors.white,
                    size: 25,
                  ),

                  SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      'Kelola Pesanan Stand',

                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              const Text(
                'Pesanan Perlu Diproses',

                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                '$pending Pesanan',

                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                pending == 0
                    ? 'Tidak ada pesanan baru yang menunggu.'
                    : 'Segera siapkan pesanan mahasiswa.',

                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 18),

              OutlinedButton.icon(
                onPressed: () => _changeFilter('pending'),

                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,

                  side: const BorderSide(
                    color: Colors.white54,
                  ),
                ),

                icon: const Icon(Icons.arrow_forward_rounded),

                label: const Text('Lihat Pesanan Baru'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATISTIK PESANAN
  // =====================================

  Widget _statCard({
    required String title,
    required int value,
    required String status,
    required IconData icon,
  }) {
    final selected = _filter == status;

    final color = StandOrderData.color(status);

    return Material(
      color: AppColors.surface,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),

        side: BorderSide(
          color: selected
              ? AppColors.primary
              : AppColors.border,

          width: selected ? 1.5 : 1,
        ),
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(18),

        onTap: () => _changeFilter(
          selected ? 'all' : status,
        ),

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                width: 42,
                height: 42,

                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),

                child: Icon(
                  icon,
                  color: color,
                  size: 23,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                '$value',

                style: TextStyle(
                  color: color,
                  fontSize: 29,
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

  Widget _statistics(
    List<Map<String, dynamic>> orders,
  ) {
    final cards = [
      _statCard(
        title: 'Pesanan Baru',
        value: _count(orders, 'pending'),
        status: 'pending',
        icon: Icons.receipt_long_outlined,
      ),

      _statCard(
        title: 'Sedang Diproses',
        value: _count(orders, 'processing'),
        status: 'processing',
        icon: Icons.restaurant_menu_rounded,
      ),

      _statCard(
        title: 'Siap Diambil',
        value: _count(orders, 'ready'),
        status: 'ready',
        icon: Icons.shopping_bag_outlined,
      ),

      _statCard(
        title: 'Selesai',
        value: _count(orders, 'completed'),
        status: 'completed',
        icon: Icons.task_alt_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720
            ? 4
            : constraints.maxWidth < 280
                ? 1
                : 2;

        final width =
            (constraints.maxWidth -
                    (columns - 1) * 12) /
                columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,

          children: [
            for (final card in cards)
              SizedBox(
                width: width,
                child: card,
              ),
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

      onChanged: (_) => setState(() {}),

      textInputAction: TextInputAction.search,

      decoration: InputDecoration(
        hintText: 'Cari kode atau nama pemesan...',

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
  // FILTER CHIPS
  // =====================================

  Widget _filters() {
    const filters = {
      'all': 'Semua',
      'pending': 'Baru',
      'processing': 'Diproses',
      'ready': 'Siap Diambil',
      'completed': 'Selesai',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: Row(
        children: [
          for (final entry in filters.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),

              child: ChoiceChip(
                label: Text(entry.value),

                selected: _filter == entry.key,

                showCheckmark: false,

                selectedColor: AppColors.primary,

                backgroundColor: AppColors.surface,

                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,

                  color: _filter == entry.key
                      ? Colors.white
                      : AppColors.textSecondary,
                ),

                side: BorderSide(
                  color: _filter == entry.key
                      ? AppColors.primary
                      : AppColors.border,
                ),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),

                onSelected: (_) =>
                    _changeFilter(entry.key),
              ),
            ),
        ],
      ),
    );
  }

  // =====================================
  // INFORMATION ROW
  // =====================================

  Widget _infoLine(
    IconData icon,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),

      child: Row(
        children: [
          Icon(
            icon,
            color: AppColors.textSecondary,
            size: 19,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              value,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // ORDER CARD
  // =====================================

  Widget _orderCard(
    Map<String, dynamic> order,
  ) {
    final status = StandOrderData.status(order);

    final paid = StandOrderData.paid(order);

    final code = StandOrderData.text(order['code']);

    final items = StandOrderData.rows(order['items']);

    final quantity = order['total_items'];

    final active = paid &&
        ['pending', 'processing', 'ready'].contains(status);

    return Container(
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
          // HEADER CARD

          Padding(
            padding: const EdgeInsets.all(16),

            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,

                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(13),
                  ),

                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppColors.primary,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        code,

                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        StandOrderData.text(
                          order['created_at'],
                        ),

                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

                IconButton(
                  tooltip: 'Lihat Detail',

                  onPressed: () => _openDetail(order),

                  icon: const Icon(
                    Icons.chevron_right_rounded,
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                // STATUS

                Wrap(
                  spacing: 8,
                  runSpacing: 8,

                  children: [
                    StandOrderBadge(status: status),

                    PaymentStatusBadge(
                      status: StandOrderData.paymentStatus(
                        order,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // INFORMASI MAHASISWA

                _infoLine(
                  Icons.person_outline_rounded,

                  StandOrderData.text(
                    order['customer_name'],
                  ),
                ),

                _infoLine(
                  Icons.schedule_rounded,

                  'Pengambilan: ${StandOrderData.pickupTime(
                    order['pickup_time'],
                  )}',
                ),

                if (quantity != null)
                  _infoLine(
                    Icons.shopping_bag_outlined,
                    '$quantity produk',
                  ),

                // PREVIEW PRODUK JIKA TERSEDIA

                if (items.isNotEmpty) ...[
                  const Divider(height: 24),

                  for (final item in items.take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),

                      child: Text(
                        '${StandOrderData.text(item['qty'])} × '
                        '${StandOrderData.text(
                          item['product_name'] ?? item['name'],
                        )}',

                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                  if (items.length > 3)
                    Text(
                      '+${items.length - 3} produk lainnya',

                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                ],

                const Divider(height: 28),

                // SUBTOTAL STAND

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Subtotal Stand',

                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),

                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,

                        child: Text(
                          StandOrderData.money(
                            order['subtotal'],
                          ),

                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // ACTION

                SizedBox(
                  width: double.infinity,

                  child: active
                      ? ElevatedButton.icon(
                          onPressed: () =>
                              _openDetail(order),

                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                          ),

                          label: Text(
                            status == 'pending'
                                ? 'Lihat & Proses Pesanan'
                                : 'Kelola Pesanan',
                          ),
                        )

                      : OutlinedButton(
                          onPressed: () =>
                              _openDetail(order),

                          child: const Text(
                            'Lihat Detail Pesanan',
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
  // RESPONSIVE ORDER LIST
  // =====================================

  Widget _orderList(
    List<Map<String, dynamic>> orders,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1050
            ? 3
            : constraints.maxWidth >= 700
                ? 2
                : 1;

        final width =
            (constraints.maxWidth -
                    (columns - 1) * 16) /
                columns;

        return Wrap(
          spacing: 16,
          runSpacing: 16,

          children: [
            for (final order in orders)
              SizedBox(
                width: width,
                child: _orderCard(order),
              ),
          ],
        );
      },
    );
  }

  // =====================================
  // EMPTY STATE
  // =====================================

  Widget _emptyState(bool noOrders) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(
        vertical: 40,
        horizontal: 24,
      ),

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
              noOrders
                  ? Icons.receipt_long_outlined
                  : Icons.search_off_rounded,

              color: AppColors.primary,
              size: 44,
            ),
          ),

          const SizedBox(height: 20),

          Text(
            noOrders
                ? 'Belum Ada Pesanan'
                : 'Pesanan Tidak Ditemukan',

            textAlign: TextAlign.center,

            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            noOrders
                ? 'Pesanan akan muncul setelah mahasiswa '
                    'menyelesaikan pembayaran.'
                : 'Coba gunakan filter atau kata kunci lain.',

            textAlign: TextAlign.center,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 20),

          OutlinedButton.icon(
            onPressed: noOrders
                ? _refresh
                : () {
                    setState(() {
                      _filter = 'all';
                      _searchController.clear();
                    });
                  },

            icon: Icon(
              noOrders
                  ? Icons.refresh_rounded
                  : Icons.filter_alt_off_outlined,
            ),

            label: Text(
              noOrders
                  ? 'Perbarui Pesanan'
                  : 'Reset Filter',
            ),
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
              'Gagal Memuat Pesanan',

              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              message.replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _refresh,

              icon: const Icon(Icons.refresh_rounded),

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

      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,

        title: const Text('Pesanan Masuk'),

        actions: [
          IconButton(
            tooltip: 'Refresh Pesanan',

            onPressed: _refresh,

            icon: const Icon(Icons.refresh_rounded),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: FutureBuilder<List<Map<String, dynamic>>>(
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

          final orders =
              snapshot.data ?? <Map<String, dynamic>>[];

          final filtered = _filteredOrders(orders);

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
                          CrossAxisAlignment.stretch,

                      children: [
                        _header(orders),

                        const SizedBox(height: 24),

                        const Text(
                          'Ringkasan Pesanan',

                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 16),

                        _statistics(orders),

                        const SizedBox(height: 24),

                        _searchBar(),

                        const SizedBox(height: 12),

                        _filters(),

                        const SizedBox(height: 24),

                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Daftar Pesanan',

                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),

                            Text(
                              '${filtered.length} pesanan',

                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        if (filtered.isEmpty)
                          _emptyState(orders.isEmpty)
                        else
                          _orderList(filtered),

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
