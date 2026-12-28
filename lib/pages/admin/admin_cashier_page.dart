import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

import 'admin_cash_payment_page.dart';

class AdminCashierPage extends StatefulWidget {
  final ApiService api;

  const AdminCashierPage({super.key, required this.api});

  @override
  State<AdminCashierPage> createState() => _AdminCashierPageState();
}

class _AdminCashierPageState extends State<AdminCashierPage> {
  final _searchController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _future;

  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _future = _loadPayments();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =====================================
  // LOAD ANTREAN PEMBAYARAN
  // =====================================

  Future<List<Map<String, dynamic>>> _loadPayments() async {
    final result = await widget.api.request('admin_get_pending_payments');

    dynamic source = result;

    if (result is Map) {
      source = result['payments'] ?? result['orders'] ?? result['data'];
    }

    if (source is! List) {
      throw const FormatException('Format antrean pembayaran tidak sesuai.');
    }

    final payments = source
        .map((item) {
          if (item is! Map) {
            throw const FormatException('Data pembayaran tidak valid.');
          }

          final payment = Map<String, dynamic>.from(item);

          if (CashierData.orderId(payment) == null ||
              CashierData.amount(payment['amount']) == null) {
            throw const FormatException('ID atau nominal tagihan tidak valid.');
          }

          return payment;
        })
        .where((payment) {
          return payment['status']?.toString() == 'pending';
        })
        .toList();

    payments.sort(
      (a, b) => CashierData.orderId(b)!.compareTo(CashierData.orderId(a)!),
    );

    return payments;
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadPayments();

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
  // BUKA HALAMAN PEMBAYARAN
  // =====================================

  Future<void> _openPayment(Map<String, dynamic> payment) async {
    if (_opening) return;

    setState(() {
      _opening = true;
    });

    try {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) =>
              AdminCashPaymentPage(api: widget.api, payment: payment),
        ),
      );

      if (mounted) {
        await _refresh();
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  // =====================================
  // FILTER PENCARIAN
  // =====================================

  List<Map<String, dynamic>> _filteredPayments(
    List<Map<String, dynamic>> payments,
  ) {
    final keyword = _searchController.text.trim().toLowerCase();

    return payments.where((payment) {
      final searchable =
          [
                payment['payment_code'],
                payment['code'],
                payment['customer_name'],
                payment['nim'],
              ]
              .map((value) {
                return CashierData.text(value, '').toLowerCase();
              })
              .join(' ');

      return keyword.isEmpty || searchable.contains(keyword);
    }).toList();
  }

  // =====================================
  // HEADER KASIR
  // =====================================

  Widget _header(List<Map<String, dynamic>> payments) {
    final total = payments.fold<int>(
      0,
      (sum, payment) => sum + (CashierData.amount(payment['amount']) ?? 0),
    );

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -70,
            right: -50,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.point_of_sale_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Kasir Kantin Untag',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'Menunggu Pembayaran Tunai',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  '${payments.length} Pesanan',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Divider(height: 36, color: Colors.white24),
                const Text(
                  'Total Tagihan Antrean',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CashierData.money(total),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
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
  // INFORMASI KASIR
  // =====================================

  Widget _notice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.infoLight,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.infoDark),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Pastikan kode pembayaran sesuai dengan '
              'yang ditunjukkan mahasiswa sebelum '
              'menerima uang tunai.',
              style: TextStyle(
                color: AppColors.infoDark,
                fontSize: 12,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // SEARCH BAR
  // =====================================

  Widget _searchBar() {
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Cari kode, nama, atau NBI...',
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
  // STATUS BADGE
  // =====================================

  Widget _pendingBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(30),
      ),
      child: const Text(
        'Menunggu Bayar',
        style: TextStyle(
          color: AppColors.warningDark,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _infoLine(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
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
  // PAYMENT CARD
  // =====================================

  Widget _paymentCard(Map<String, dynamic> payment) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.payments_outlined,
                    color: AppColors.primary,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kode Pembayaran',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        CashierData.text(payment['payment_code']),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _pendingBadge(),

                const SizedBox(height: 14),

                _infoLine(
                  Icons.receipt_long_outlined,
                  'Pesanan: ${CashierData.text(payment['code'])}',
                ),

                _infoLine(
                  Icons.person_outline_rounded,
                  CashierData.text(payment['customer_name']),
                ),

                _infoLine(
                  Icons.badge_outlined,
                  'NBI: ${CashierData.text(payment['nim'])}',
                ),

                _infoLine(
                  Icons.schedule_rounded,
                  CashierData.text(payment['created_at']),
                ),

                const Divider(height: 30),

                const Text(
                  'Total Tagihan',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 8),

                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CashierData.money(CashierData.amount(payment['amount'])),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _opening ? null : () => _openPayment(payment),
                    icon: const Icon(Icons.payments_outlined, size: 20),
                    label: const Text('Terima Pembayaran'),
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
  // RESPONSIVE PAYMENT LIST
  // =====================================

  Widget _paymentList(List<Map<String, dynamic>> payments) {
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
            for (final payment in payments)
              SizedBox(width: width, child: _paymentCard(payment)),
          ],
        );
      },
    );
  }

  // =====================================
  // EMPTY STATE
  // =====================================

  Widget _emptyState(bool noPayments) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 85,
            height: 85,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              noPayments ? Icons.task_alt_rounded : Icons.search_off_rounded,
              color: AppColors.primary,
              size: 42,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            noPayments ? 'Tidak Ada Antrean' : 'Pembayaran Tidak Ditemukan',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(
            noPayments
                ? 'Belum ada tagihan tunai yang '
                      'menunggu pembayaran.'
                : 'Periksa kembali kode pembayaran '
                      'atau nama mahasiswa.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: noPayments
                ? _refresh
                : () {
                    setState(() {
                      _searchController.clear();
                    });
                  },
            icon: Icon(
              noPayments ? Icons.refresh_rounded : Icons.clear_rounded,
            ),
            label: Text(noPayments ? 'Perbarui Antrean' : 'Hapus Pencarian'),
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
              'Gagal Memuat Antrean',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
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
        title: const Text('Kasir Kantin'),
        actions: [
          IconButton(
            tooltip: 'Perbarui Antrean',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _errorState(snapshot.error.toString());
          }

          final payments = snapshot.data ?? <Map<String, dynamic>>[];

          final filtered = _filteredPayments(payments);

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
                        _header(payments),

                        const SizedBox(height: 18),

                        _notice(),

                        const SizedBox(height: 24),

                        _searchBar(),

                        const SizedBox(height: 24),

                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Antrean Pembayaran',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              '${filtered.length} tagihan',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        if (filtered.isEmpty)
                          _emptyState(payments.isEmpty)
                        else
                          _paymentList(filtered),

                        const SizedBox(height: 30),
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
