import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_brand.dart';

class StandDashboardPage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onOpenProducts;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenFinance;
  final VoidCallback onOpenProfile;

  const StandDashboardPage({
    super.key,
    required this.api,
    required this.onOpenProducts,
    required this.onOpenOrders,
    required this.onOpenFinance,
    required this.onOpenProfile,
  });

  @override
  State<StandDashboardPage> createState() => _StandDashboardPageState();
}

class _StandDashboardPageState extends State<StandDashboardPage> {
  late Future<_DashboardData> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadDashboard();
  }

  // =====================================
  // HELPER DATA
  // =====================================

  Map<String, dynamic> _map(dynamic value) {
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  List<Map<String, dynamic>> _rows(dynamic value) {
    if (value is! List) return [];

    return value.whereType<Map>().map(_map).toList();
  }

  String _text(dynamic value, [String fallback = '-']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  bool? _bool(dynamic value) {
    final text = value.toString().toLowerCase();

    if (text == '1' || text == 'true') return true;
    if (text == '0' || text == 'false') return false;

    return null;
  }

  num? _number(dynamic value) {
    final number = num.tryParse(value?.toString() ?? '');

    if (number == null || !number.isFinite) {
      return null;
    }

    return number;
  }

  String _rupiah(dynamic value) {
    final number = _number(value);

    if (number == null) return '-';

    return 'Rp${number.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  }

  String _date(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }

  String _shortDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return _text(value);

    return '${date.day}/${date.month}';
  }

  // =====================================
  // LOAD DASHBOARD
  // =====================================

  Future<_DashboardData> _loadDashboard() async {
    final today = DateTime.now();

    final start = DateTime(today.year, today.month, today.day - 6);

    final results = await Future.wait([
      widget.api.request('stand_get_profile'),

      widget.api.request(
        'stand_get_finance',
        data: {'start_date': _date(start), 'end_date': _date(today)},
      ),
    ]);

    var stand = _map(results[0]);
    var finance = _map(results[1]);

    if (stand['stand'] is Map) {
      stand = _map(stand['stand']);
    } else if (stand['profile'] is Map) {
      stand = _map(stand['profile']);
    }

    if (finance['report'] is Map) {
      finance = _map(finance['report']);
    }

    if (stand.isEmpty || finance['summary'] is! Map) {
      throw const FormatException('Format data dashboard tidak sesuai.');
    }

    return _DashboardData(
      stand: stand,
      summary: _map(finance['summary']),
      dailySales: _rows(finance['daily_sales']),
      startDate: _text(finance['start_date'], _date(start)),
      endDate: _text(finance['end_date'], _date(today)),
    );
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadDashboard();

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
  // APP BAR
  // =====================================

  PreferredSizeWidget _appBar() {
    return AppBar(
      automaticallyImplyLeading: false,

      title: const FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: AppBrand(logoSize: 36, fontSize: 21),
      ),

      actions: [
        IconButton(
          tooltip: 'Refresh Dashboard',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),

        IconButton(
          tooltip: 'Profil Stand',
          onPressed: widget.onOpenProfile,
          icon: const Icon(Icons.account_circle_outlined),
        ),

        const SizedBox(width: 8),
      ],
    );
  }

  // =====================================
  // HEADER
  // =====================================

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        const Text(
          'Merchant Center',

          style: TextStyle(
            color: AppColors.primary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'Halo, ${widget.api.name}!',

          style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),

        const SizedBox(height: 6),

        const Text(
          'Dashboard Stand',

          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Kelola penjualan dan pesanan kantinmu.',

          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      ],
    );
  }

  // =====================================
  // STATUS STAND
  // =====================================

  Widget _standStatus(bool? isOpen) {
    final label = isOpen == null
        ? 'Belum diketahui'
        : isOpen
        ? 'Buka'
        : 'Tutup';

    final color = isOpen == null
        ? AppColors.textSecondary
        : isOpen
        ? AppColors.successDark
        : AppColors.error;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(Icons.circle, size: 9, color: color),

          const SizedBox(width: 6),

          Text(
            label,

            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // SALES HERO
  // =====================================

  Widget _salesHero(_DashboardData data) {
    final stand = data.stand;
    final summary = data.summary;

    final isOpen = _bool(stand['is_open']);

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
            top: -90,
            right: -70,

            child: Container(
              width: 240,
              height: 240,

              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),

          Positioned(
            bottom: -100,
            right: 30,

            child: Container(
              width: 200,
              height: 200,

              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(24),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,

                  children: [
                    Text(
                      'STAND ${_text(stand['stand_number'])}',

                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    _standStatus(isOpen),
                  ],
                ),

                const SizedBox(height: 12),

                Text(
                  _text(stand['name'] ?? stand['stand_name'], 'Stand Kantin'),

                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const Divider(height: 36, color: Colors.white24),

                const Text(
                  'Total Penjualan',

                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),

                const SizedBox(height: 10),

                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,

                  child: Text(
                    _rupiah(summary['gross_sales']),

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  '${_shortDate(data.startDate)}'
                  ' – ${_shortDate(data.endDate)}',

                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),

                const SizedBox(height: 24),

                OutlinedButton.icon(
                  onPressed: widget.onOpenFinance,

                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,

                    minimumSize: const Size(0, 44),

                    side: const BorderSide(color: Colors.white54),
                  ),

                  icon: const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 19,
                  ),

                  label: const Text('Lihat Keuangan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // SECTION TITLE
  // =====================================

  Widget _sectionTitle(String title) {
    return Text(
      title,

      style: const TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        letterSpacing: -0.3,
      ),
    );
  }

  // =====================================
  // STATISTIC CARD
  // =====================================

  Widget _statCard({
    required String title,
    required dynamic value,
    required IconData icon,
    required Color color,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(14),
            ),

            child: Icon(icon, color: color, size: 24),
          ),

          const SizedBox(height: 16),

          Text(
            _text(value),

            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 29,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            title,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATISTICS GRID
  // =====================================

  Widget _statistics(Map<String, dynamic> summary) {
    final cards = [
      _statCard(
        title: 'Total Pesanan',
        value: summary['total_orders'],
        icon: Icons.receipt_long_outlined,
        color: AppColors.primary,
        background: AppColors.primarySoft,
      ),

      _statCard(
        title: 'Belum Selesai',
        value: summary['unfinished_orders'],
        icon: Icons.schedule_rounded,
        color: AppColors.warningDark,
        background: AppColors.warningLight,
      ),

      _statCard(
        title: 'Pesanan Selesai',
        value: summary['completed_orders'],
        icon: Icons.task_alt_rounded,
        color: AppColors.successDark,
        background: AppColors.successLight,
      ),

      _statCard(
        title: 'Produk Terjual',
        value: summary['total_items'],
        icon: Icons.inventory_2_outlined,
        color: AppColors.infoDark,
        background: AppColors.infoLight,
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
  // DAILY SALES CHART
  // =====================================

  Widget _salesChart(_DashboardData data) {
    final today = DateTime.now();

    final endDate = DateTime.tryParse(data.endDate) ?? today;

    final startDate =
        DateTime.tryParse(data.startDate) ??
        DateTime(endDate.year, endDate.month, endDate.day - 6);

    // =====================================
    // DATA PENJUALAN DARI DATABASE
    // =====================================

    final salesMap = <String, double>{};

    for (final row in data.dailySales) {
      final date = DateTime.tryParse(row['date'].toString());

      final amount = _number(row['total_sales']);

      if (date == null || amount == null || amount < 0) {
        continue;
      }

      final key = _date(date);

      salesMap[key] = (salesMap[key] ?? 0) + amount.toDouble();
    }

    // =====================================
    // LENGKAPI TANGGAL YANG KOSONG
    // =====================================

    final dates = List.generate(
      7,
      (index) =>
          DateTime(startDate.year, startDate.month, startDate.day + index),
    );

    final values = dates.map((date) {
      return salesMap[_date(date)] ?? 0.0;
    }).toList();

    final total = values.fold<double>(0, (sum, value) => sum + value);

    double highest = 0;

    for (final value in values) {
      if (value > highest) {
        highest = value;
      }
    }

    // Menentukan skala sumbu Y.

    final interval = highest == 0 ? 1000.0 : (highest / 3000).ceil() * 1000.0;

    final maxY = interval * 3;

    const chartHeight = 150.0;

    String axisLabel(double value) {
      if (value == 0) return '0';

      if (value >= 1000000) {
        return '${(value / 1000000).toStringAsFixed(1)}jt';
      }

      return '${(value / 1000).toStringAsFixed(0)}rb';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _sectionTitle('Grafik Penjualan'),

          const SizedBox(height: 6),

          Text(
            '${_shortDate(_date(dates.first))} – '
            '${_shortDate(_date(dates.last))}',

            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            _rupiah(total),

            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),

          const SizedBox(height: 4),

          const Text(
            'Total penjualan selama periode ini',

            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),

          const SizedBox(height: 28),

          // =====================================
          // BAR CHART
          // =====================================
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth < 300
                  ? 300.0
                  : constraints.maxWidth;

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,

                child: SizedBox(
                  width: width,

                  child: Column(
                    children: [
                      SizedBox(
                        height: chartHeight,

                        child: Row(
                          children: [
                            // SUMBU Y

                            SizedBox(
                              width: 42,

                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,

                                crossAxisAlignment: CrossAxisAlignment.start,

                                children: [
                                  for (int i = 3; i >= 0; i--)
                                    Text(
                                      axisLabel(interval * i),

                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            // AREA GRAFIK
                            Expanded(
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,

                                      children: [
                                        for (int i = 0; i < 4; i++)
                                          Container(
                                            height: 1,
                                            color: AppColors.border,
                                          ),
                                      ],
                                    ),
                                  ),

                                  // BATANG PENJUALAN
                                  Positioned.fill(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,

                                      children: [
                                        for (int i = 0; i < values.length; i++)
                                          Expanded(
                                            child: Tooltip(
                                              message:
                                                  '${_date(dates[i])}\n'
                                                  '${_rupiah(values[i])}',

                                              child: SizedBox.expand(
                                                child: Align(
                                                  alignment:
                                                      Alignment.bottomCenter,

                                                  child: Container(
                                                    width: 24,

                                                    height:
                                                        values[i] /
                                                        maxY *
                                                        chartHeight,

                                                    decoration: BoxDecoration(
                                                      color: AppColors.primary,

                                                      borderRadius:
                                                          const BorderRadius.vertical(
                                                            top:
                                                                Radius.circular(
                                                                  5,
                                                                ),
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // SUMBU X / TANGGAL
                      Row(
                        children: [
                          const SizedBox(width: 42),

                          for (final date in dates)
                            Expanded(
                              child: Text(
                                '${date.day}/${date.month}',

                                textAlign: TextAlign.center,

                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 24),

          // LEGENDA
          Row(
            mainAxisAlignment: MainAxisAlignment.center,

            children: [
              Container(
                width: 12,
                height: 12,

                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),

              const SizedBox(width: 8),

              const Text(
                'Penjualan Harian',

                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),

          const Divider(height: 36),

          // =====================================
          // DETAIL PENJUALAN HARIAN
          // =====================================
          const Text(
            'Detail Penjualan Harian',

            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),

          const SizedBox(height: 12),

          for (int i = 0; i < dates.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),

              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _date(dates[i]),

                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),

                  Text(
                    _rupiah(values[i]),

                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,

                      color: values[i] > 0
                          ? AppColors.primary
                          : AppColors.textSecondary,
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
  // FINANCE SUMMARY
  // =====================================

  Widget _financeRow(
    String title,
    dynamic value, {
    Color color = AppColors.textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),

      child: Row(
        children: [
          Expanded(
            child: Text(
              title,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),

          const SizedBox(width: 10),

          Flexible(
            child: Text(
              _rupiah(value),
              textAlign: TextAlign.end,

              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _financeSummary(Map<String, dynamic> summary) {
    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _sectionTitle('Ringkasan Keuangan'),

          const SizedBox(height: 12),

          _financeRow('Penjualan Tunai', summary['cash_sales']),

          _financeRow('Penjualan Online', summary['online_sales']),

          const Divider(),

          _financeRow(
            'Dana Diterima',
            summary['received_amount'],
            color: AppColors.successDark,
          ),

          _financeRow(
            'Dana Belum Diterima',
            summary['outstanding_amount'],
            color: AppColors.warningDark,
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,

            child: OutlinedButton(
              onPressed: widget.onOpenFinance,
              child: const Text('Detail Keuangan'),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // QUICK ACTION
  // =====================================

  Widget _quickAction({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),

        side: const BorderSide(color: AppColors.border),
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(16),

        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.all(14),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                width: 40,
                height: 40,

                decoration: BoxDecoration(
                  color: AppColors.primarySoft,

                  borderRadius: BorderRadius.circular(12),
                ),

                child: Icon(icon, color: AppColors.primary),
              ),

              const SizedBox(height: 12),

              Text(
                title,

                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 8),

              const Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.primary,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickActions() {
    final actions = [
      _quickAction(
        title: 'Kelola Produk',
        icon: Icons.inventory_2_outlined,
        onTap: widget.onOpenProducts,
      ),

      _quickAction(
        title: 'Lihat Pesanan',
        icon: Icons.receipt_long_outlined,
        onTap: widget.onOpenOrders,
      ),

      _quickAction(
        title: 'Keuangan',
        icon: Icons.account_balance_wallet_outlined,
        onTap: widget.onOpenFinance,
      ),

      _quickAction(
        title: 'Pengaturan Stand',
        icon: Icons.settings_outlined,
        onTap: widget.onOpenProfile,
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
            for (final action in actions) SizedBox(width: width, child: action),
          ],
        );
      },
    );
  }

  // =====================================
  // DASHBOARD CONTENT
  // =====================================

  Widget _dashboardContent(_DashboardData data) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 850;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _header(),

            const SizedBox(height: 24),

            _salesHero(data),

            const SizedBox(height: 28),

            _sectionTitle('Ringkasan Penjualan'),

            const SizedBox(height: 16),

            _statistics(data.summary),

            const SizedBox(height: 24),

            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Expanded(flex: 3, child: _salesChart(data)),

                  const SizedBox(width: 16),

                  Expanded(flex: 2, child: _financeSummary(data.summary)),
                ],
              )
            else ...[
              _salesChart(data),

              const SizedBox(height: 16),

              _financeSummary(data.summary),
            ],

            const SizedBox(height: 28),

            _sectionTitle('Akses Cepat'),

            const SizedBox(height: 16),

            _quickActions(),

            const SizedBox(height: 24),
          ],
        );
      },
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
              size: 56,
              color: AppColors.primary,
            ),

            const SizedBox(height: 20),

            const Text(
              'Gagal Memuat Dashboard',

              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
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
      appBar: _appBar(),

      body: FutureBuilder<_DashboardData>(
        future: _future,

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _errorState(snapshot.error.toString());
          }

          final data = snapshot.data;

          if (data == null) {
            return _errorState('Data dashboard belum tersedia.');
          }

          return RefreshIndicator(
            onRefresh: _refresh,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),

                    child: _dashboardContent(data),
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

// =====================================
// MODEL DASHBOARD DATA
// =====================================

class _DashboardData {
  final Map<String, dynamic> stand;
  final Map<String, dynamic> summary;
  final List<Map<String, dynamic>> dailySales;
  final String startDate;
  final String endDate;

  const _DashboardData({
    required this.stand,
    required this.summary,
    required this.dailySales,
    required this.startDate,
    required this.endDate,
  });
}
