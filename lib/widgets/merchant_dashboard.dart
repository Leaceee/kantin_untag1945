
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class MerchantDashboard extends StatefulWidget {
  final ApiService api;
  final VoidCallback onLogout;
  final bool isAdmin;

  const MerchantDashboard({
    super.key,
    required this.api,
    required this.onLogout,
    required this.isAdmin,
  });

  @override
  State<MerchantDashboard> createState() =>
      _MerchantDashboardState();
}

class _MerchantDashboardState
    extends State<MerchantDashboard> {
  static const navy = Color(0xFF112B50);
  static const yellow = Color(0xFFFFC107);

  late Future<Map<String, dynamic>> _future;

  String _period = 'today';

  @override
  void initState() {
    super.initState();
    _future = _loadData();
  }

  Future<Map<String, dynamic>> _loadData() async {
    final result = await widget.api.request(
      widget.isAdmin
          ? 'admin_get_finance'
          : 'stand_get_finance',
      data: {'period': _period},
    );

    return Map<String, dynamic>.from(result);
  }

  Future<void> _refresh() async {
    final future = _loadData();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  String _rupiah(dynamic value) {
    final number = (value as num?)?.round() ?? 0;

    final formatted = number.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    return 'Rp$formatted';
  }

  Widget _metric({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE8ECF2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: navy, size: 24),
          const Spacer(),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: Text(
          widget.isAdmin
              ? 'Admin KantinUntag'
              : 'Dashboard Stand',
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Halo, ${widget.api.name}!',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.isAdmin
                  ? 'Kelola seluruh aktivitas kantin.'
                  : 'Pantau aktivitas penjualan stand kamu.',
              style: const TextStyle(
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 24),

            // FILTER PERIODE

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in {
                  'today': 'Hari ini',
                  'week': 'Minggu ini',
                  'month': 'Bulan ini',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _period == entry.key,
                    selectedColor: yellow,
                    onSelected: (_) {
                      setState(() {
                        _period = entry.key;
                        _future = _loadData();
                      });
                    },
                  ),
              ],
            ),

            const SizedBox(height: 20),

            FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Column(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 40,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        snapshot.error.toString(),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: _refresh,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  );
                }

                final report = snapshot.data ?? {};

                final summary =
                    Map<String, dynamic>.from(
                  report['summary'] ?? {},
                );

                return Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: navy,
                        borderRadius:
                            BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Omzet',
                            style: TextStyle(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _rupiah(summary['gross_sales']),
                            style: const TextStyle(
                              fontSize: 30,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Divider(
                            color: Colors.white24,
                          ),
                          const Text(
                            'Estimasi Laba Kotor',
                            style: TextStyle(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            summary['gross_profit'] == null
                                ? 'Data modal belum lengkap'
                                : _rupiah(
                                    summary['gross_profit'],
                                  ),
                            style: const TextStyle(
                              fontSize: 18,
                              color: yellow,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    GridView.count(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.35,
                      shrinkWrap: true,
                      physics:
                          const NeverScrollableScrollPhysics(),
                      children: [
                        _metric(
                          title: 'Total Pesanan',
                          value:
                              '${summary['total_orders'] ?? 0}',
                          icon: Icons.receipt_long,
                        ),
                        _metric(
                          title: 'Produk Terjual',
                          value:
                              '${summary['total_items'] ?? 0}',
                          icon: Icons.shopping_bag_outlined,
                        ),
                        _metric(
                          title: 'Pembayaran Cash',
                          value: _rupiah(
                            summary['cash_sales'],
                          ),
                          icon: Icons.payments_outlined,
                        ),
                        _metric(
                          title: 'Pembayaran Online',
                          value: _rupiah(
                            summary['online_sales'],
                          ),
                          icon: Icons.account_balance_wallet,
                        ),
                        _metric(
                          title: 'Dana Diserahkan',
                          value: _rupiah(
                            summary['received_amount'],
                          ),
                          icon: Icons.check_circle_outline,
                        ),
                        _metric(
                          title: 'Belum Diserahkan',
                          value: _rupiah(
                            summary['outstanding_amount'],
                          ),
                          icon: Icons.pending_actions,
                        ),
                      ],
                    ),

                    // LAPORAN PER STAND KHUSUS ADMIN

                    if (widget.isAdmin) ...[
                      const SizedBox(height: 24),
                      const Text(
                        'Pendapatan Per Stand',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: navy,
                        ),
                      ),
                      const SizedBox(height: 12),

                      for (final stand
                          in report['stands'] ?? [])
                        Card(
                          color: Colors.white,
                          elevation: 0,
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: navy,
                              foregroundColor: Colors.white,
                              child: Icon(Icons.storefront),
                            ),
                            title: Text(
                              stand['name'].toString(),
                            ),
                            subtitle: Text(
                              'Stand ${stand['stand_number']}',
                            ),
                            trailing: Text(
                              _rupiah(
                                stand['finance']['gross_sales'],
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
