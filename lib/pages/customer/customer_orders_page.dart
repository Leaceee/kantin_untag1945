import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/payment_components.dart';

import 'customer_order_detail_page.dart' show CustomerOrderDetailPage;

class CustomerOrdersPage extends StatefulWidget {
  final ApiService api;
  final bool active;

  const CustomerOrdersPage({super.key, required this.api, this.active = true});

  @override
  State<CustomerOrdersPage> createState() => _CustomerOrdersPageState();
}

class _CustomerOrdersPageState extends State<CustomerOrdersPage> {
  String _filter = 'all';

  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();

    _future = widget.active ? _load() : Future.value(<Map<String, dynamic>>[]);
  }

  @override
  void didUpdateWidget(covariant CustomerOrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.active && !oldWidget.active) {
      _future = _load();
    }
  }

  // =====================================
  // LOAD RIWAYAT PESANAN
  // =====================================

  Future<List<Map<String, dynamic>>> _load() async {
    final result = await widget.api.request('customer_get_orders');

    final orders = CustomerOrderView.listFrom(result, [
      'orders',
      'items',
      'data',
    ]);

    orders.sort(
      (a, b) => (CustomerOrderView.orderId(b) ?? 0).compareTo(
        CustomerOrderView.orderId(a) ?? 0,
      ),
    );

    return orders;
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _load();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan pada FutureBuilder.
    }
  }

  // =====================================
  // BUKA DETAIL PESANAN
  // =====================================

  Future<void> _open(Map<String, dynamic> order) async {
    final id = CustomerOrderView.orderId(order);

    if (id == null || id < 1) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('ID pesanan tidak valid.')));

      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CustomerOrderDetailPage(api: widget.api, orderId: id),
      ),
    );

    if (mounted) {
      await _refresh();
    }
  }

  // =====================================
  // FILTER CHIP
  // =====================================

  Widget _filterChip(String value, String label) {
    final selected = _filter == value;

    return ChoiceChip(
      label: Text(label),

      selected: selected,

      showCheckmark: false,

      selectedColor: AppColors.primary,

      backgroundColor: AppColors.surface,

      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),

      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 13,

        color: selected ? Colors.white : AppColors.textSecondary,
      ),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),

      onSelected: (_) {
        setState(() {
          _filter = value;
        });
      },
    );
  }

  Widget _filters() {
    return Container(
      width: double.infinity,

      color: AppColors.surface,

      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,

        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),

        child: Row(
          children: [
            _filterChip('all', 'Semua'),

            const SizedBox(width: 8),

            _filterChip('active', 'Aktif'),

            const SizedBox(width: 8),

            _filterChip('done', 'Selesai'),

            const SizedBox(width: 8),

            _filterChip('cancelled', 'Dibatalkan'),
          ],
        ),
      ),
    );
  }

  // =====================================
  // STAND RINGKASAN
  // =====================================

  Widget _standItem(Map<String, dynamic> stand) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),

      child: Row(
        children: [
          const Icon(
            Icons.storefront_outlined,
            color: AppColors.primary,
            size: 22,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  CustomerOrderView.text(
                    stand['stand_name'],
                    'Stand ${stand['stand_id']}',
                  ),

                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  CustomerOrderView.standLabel(stand['status']),

                  style: TextStyle(
                    color: CustomerOrderView.standColor(stand['status']),

                    fontSize: 12,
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
  // ORDER CARD
  // =====================================

  Widget _card(Map<String, dynamic> order) {
    final paymentStatus = CustomerOrderView.paymentStatus(order);

    final group = CustomerOrderView.group(order);

    final stands = CustomerOrderView.rows(order['stands']);

    final standCount =
        order['total_stands'] ??
        order['stand_count'] ??
        (stands.isNotEmpty ? stands.length : null);

    final String action;

    if (paymentStatus == 'expired') {
      action = 'Pesan Ulang';
    } else if (paymentStatus == 'pending' && group == 'active') {
      action = 'Lanjutkan Pembayaran';
    } else if (paymentStatus == 'paid' && group == 'active') {
      action = 'Lacak Pesanan';
    } else {
      action = 'Lihat Detail';
    }

    final primary =
        paymentStatus == 'expired' ||
        (paymentStatus == 'pending' && group == 'active');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          // HEADER

          Padding(
            padding: const EdgeInsets.all(16),

            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,

                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),

                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppColors.primary,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        CustomerOrderView.text(order['code']),

                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        CustomerOrderView.text(order['created_at']),

                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

                IconButton(
                  tooltip: 'Detail Pesanan',

                  onPressed: () => _open(order),

                  icon: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // INFORMASI PESANAN
          Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                PaymentStatusBadge(status: paymentStatus),

                const SizedBox(height: 16),

                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: Text(
                        CustomerOrderView.methodLabel(order),

                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),

                    if (standCount != null)
                      Text(
                        '$standCount stand',

                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 14),

                for (final stand in stands.take(3)) _standItem(stand),

                if (stands.length > 3)
                  Text(
                    '+${stands.length - 3} stand lainnya',

                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),

                Text(
                  CustomerOrderView.text(order['status']),

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),

                const Divider(height: 28),

                // TOTAL
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total Pesanan',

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
                          CustomerOrderView.money(
                            CustomerOrderView.total(order),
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

                  child: primary
                      ? ElevatedButton(
                          onPressed: () => _open(order),

                          child: Text(action),
                        )
                      : OutlinedButton(
                          onPressed: () => _open(order),

                          child: Text(action),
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
  // EMPTY STATE
  // =====================================

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 70, horizontal: 24),

      child: Column(
        children: [
          Container(
            width: 110,
            height: 110,

            decoration: const BoxDecoration(
              color: AppColors.primaryLight,
              shape: BoxShape.circle,
            ),

            child: const Icon(
              Icons.receipt_long_outlined,
              color: AppColors.primary,
              size: 52,
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Belum Ada Pesanan',

            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),

          const SizedBox(height: 10),

          const Text(
            'Belum ada transaksi pada kategori ini.',

            textAlign: TextAlign.center,

            style: TextStyle(color: AppColors.textSecondary),
          ),

          const SizedBox(height: 18),

          TextButton.icon(
            onPressed: _refresh,

            icon: const Icon(Icons.refresh),

            label: const Text('Perbarui Pesanan'),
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
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.primary,
              size: 54,
            ),

            const SizedBox(height: 18),

            const Text(
              'Gagal Memuat Pesanan',

              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 10),

            Text(message, textAlign: TextAlign.center),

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

      appBar: AppBar(
        automaticallyImplyLeading: false,

        title: const Text('Pesanan Saya'),

        actions: [
          IconButton(
            tooltip: 'Refresh Pesanan',

            onPressed: _refresh,

            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),

      body: Column(
        children: [
          _filters(),

          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,

              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return _errorState(snapshot.error.toString());
                }

                final orders = (snapshot.data ?? [])
                    .where(
                      (order) =>
                          _filter == 'all' ||
                          CustomerOrderView.group(order) == _filter,
                    )
                    .toList();

                return RefreshIndicator(
                  onRefresh: _refresh,

                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),

                    padding: const EdgeInsets.all(16),

                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 800),

                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,

                            children: [
                              if (orders.isEmpty)
                                _emptyState()
                              else ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 16),

                                  child: Text(
                                    '${orders.length} pesanan',

                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),

                                for (final order in orders) _card(order),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
