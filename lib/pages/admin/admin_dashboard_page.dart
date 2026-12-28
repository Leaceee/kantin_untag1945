import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_brand.dart';

class AdminDashboardPage extends StatefulWidget {
  final ApiService api;
  final VoidCallback onOpenStands;
  final VoidCallback onOpenCashier;
  final VoidCallback onOpenFinance;
  final VoidCallback onOpenProfile;

  const AdminDashboardPage({
    super.key,
    required this.api,
    required this.onOpenStands,
    required this.onOpenCashier,
    required this.onOpenFinance,
    required this.onOpenProfile,
  });

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late Future<Map<String, dynamic>> _financeFuture;
  late Future<int> _pendingFuture;

  String _period = 'week';

  static const periods = {
    'today': 'Hari Ini',
    'week': 'Mingguan',
    'month': 'Bulanan',
  };

  @override
  void initState() {
    super.initState();

    _financeFuture = _loadFinance();
    _pendingFuture = _loadPendingPayments();
  }

  // =====================================
  // HELPER DATA
  // =====================================

  Map<String, dynamic> _map(dynamic value) {
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  String _text(dynamic value, [String fallback = '-']) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? fallback : text;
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

    final formatted = number.round().abs().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    return '${number < 0 ? '-' : ''}Rp$formatted';
  }

  String _dateKey(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _shortDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return _text(value);

    return '${date.day}/${date.month}';
  }

  // =====================================
  // LOAD FINANCE
  // =====================================

  Future<Map<String, dynamic>> _loadFinance() async {
    final result = await widget.api.request(
      'admin_get_finance',

      data: {'period': _period},
    );

    var report = _map(result);

    if (report['data'] is Map && report['summary'] is! Map) {
      report = _map(report['data']);
    }

    if (report['report'] is Map) {
      report = _map(report['report']);
    }

    if (report['summary'] is! Map) {
      throw const FormatException('Format laporan keuangan tidak sesuai.');
    }

    return report;
  }

  // =====================================
  // LOAD PENDING CASH PAYMENTS
  // =====================================

  Future<int> _loadPendingPayments() async {
    final result = await widget.api.request('admin_get_pending_payments');

    if (result is List) {
      return result.length;
    }

    if (result is Map) {
      for (final key in ['payments', 'orders', 'items', 'data']) {
        if (result[key] is List) {
          return (result[key] as List).length;
        }
      }
    }

    throw const FormatException('Format antrean pembayaran tidak sesuai.');
  }

  // =====================================
  // REFRESH DASHBOARD
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final finance = _loadFinance();
    final pending = _loadPendingPayments();

    setState(() {
      _financeFuture = finance;
      _pendingFuture = pending;
    });

    try {
      await Future.wait<dynamic>([finance, pending]);
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  void _changePeriod(String value) {
    if (_period == value) return;

    setState(() {
      _period = value;
      _financeFuture = _loadFinance();
    });
  }

  // =====================================
  // APP BAR
  // =====================================

  PreferredSizeWidget _appBar() {
    return AppBar(
      automaticallyImplyLeading: false,

      backgroundColor: AppColors.surface,

      foregroundColor: AppColors.textPrimary,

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
          tooltip: 'Profil Admin',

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
          'Admin Center',

          style: TextStyle(
            color: AppColors.primary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 10),

        Text(
          'Halo, ${widget.api.name}!',

          style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),

        const SizedBox(height: 6),

        const Text(
          'Dashboard Admin',

          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.8,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Pantau aktivitas, transaksi, dan '
          'keuangan seluruh stand Kantin Untag.',

          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  // =====================================
  // PERIOD FILTER
  // =====================================

  Widget _periodSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,

      children: [
        for (final entry in periods.entries)
          ChoiceChip(
            label: Text(entry.value),

            selected: _period == entry.key,

            showCheckmark: false,

            selectedColor: AppColors.primary,

            backgroundColor: AppColors.surface,

            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,

              color: _period == entry.key
                  ? Colors.white
                  : AppColors.textSecondary,
            ),

            side: BorderSide(
              color: _period == entry.key
                  ? AppColors.primary
                  : AppColors.border,
            ),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),

            onSelected: (_) {
              _changePeriod(entry.key);
            },
          ),
      ],
    );
  }

  String _periodLabel(Map<String, dynamic> report) {
    final start = report['start_date'];
    final end = report['end_date'];

    if (start == null || end == null) {
      return periods[_period] ?? 'Periode Laporan';
    }

    if (start.toString() == end.toString()) {
      return _text(start);
    }

    return '${_shortDate(start)} – ${_text(end)}';
  }

  // =====================================
  // SECTION COMPONENT
  // =====================================

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
    String? subtitle,
  }) {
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
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 23),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  title,

                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
              ),
            ],
          ),

          if (subtitle != null) ...[
            const SizedBox(height: 8),

            Text(
              subtitle,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],

          const SizedBox(height: 20),

          ...children,
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,

      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 21,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
    );
  }

  // =====================================
  // SALES HERO
  // =====================================

  Widget _salesHero(Map<String, dynamic> report) {
    final summary = _map(report['summary']);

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
            top: -80,
            right: -60,

            child: Container(
              width: 240,
              height: 240,

              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),

                shape: BoxShape.circle,
              ),
            ),
          ),

          Positioned(
            bottom: -110,
            left: -80,

            child: Container(
              width: 240,
              height: 240,

              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),

                shape: BoxShape.circle,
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
                    Expanded(
                      child: Text(
                        'Total Penjualan Kantin',

                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),

                    Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Colors.white,
                      size: 28,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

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
                  _periodLabel(report),

                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),

                const Divider(height: 36, color: Colors.white24),

                Row(
                  children: [
                    Expanded(
                      child: _heroMetric(
                        'Penjualan Tunai',

                        summary['cash_sales'],

                        Icons.payments_outlined,
                      ),
                    ),

                    Container(height: 64, width: 1, color: Colors.white24),

                    const SizedBox(width: 16),

                    Expanded(
                      child: _heroMetric(
                        'Penjualan Online',

                        summary['online_sales'],

                        Icons.qr_code_rounded,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                OutlinedButton.icon(
                  onPressed: widget.onOpenFinance,

                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,

                    side: const BorderSide(color: Colors.white54),
                  ),

                  icon: const Icon(Icons.bar_chart_rounded),

                  label: const Text('Lihat Laporan Keuangan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String title, dynamic value, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Icon(icon, color: Colors.white70, size: 22),

        const SizedBox(height: 10),

        Text(
          title,

          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),

        const SizedBox(height: 6),

        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,

          child: Text(
            _rupiah(value),

            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 19,
            ),
          ),
        ),
      ],
    );
  }

  // =====================================
  // STATISTIC CARD
  // =====================================

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color background,
    String? subtitle,
    VoidCallback? onTap,
  }) {
    return Material(
      color: AppColors.surface,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),

        side: const BorderSide(color: AppColors.border),
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(18),

        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                width: 44,
                height: 44,

                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(13),
                ),

                child: Icon(icon, color: color, size: 24),
              ),

              const SizedBox(height: 16),

              FittedBox(
                fit: BoxFit.scaleDown,

                child: Text(
                  value,

                  style: TextStyle(
                    color: color,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(height: 6),

              Text(
                title,

                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),

              if (subtitle != null) ...[
                const SizedBox(height: 5),

                Text(
                  subtitle,

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // RESPONSIVE GRID
  // =====================================

  Widget _responsiveGrid(List<Widget> children) {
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
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }

  // =====================================
  // STATISTICS
  // =====================================

  Widget _statistics(Map<String, dynamic> summary) {
    return FutureBuilder<int>(
      future: _pendingFuture,

      builder: (context, snapshot) {
        final pending = snapshot.connectionState == ConnectionState.waiting
            ? '...'
            : snapshot.hasError
            ? '-'
            : _text(snapshot.data);

        return Column(
          children: [
            _responsiveGrid([
              _statCard(
                title: 'Total Pesanan',

                value: _text(summary['total_orders']),

                icon: Icons.receipt_long_outlined,

                color: AppColors.primary,

                background: AppColors.primarySoft,

                subtitle: 'Sesuai periode laporan',
              ),

              _statCard(
                title: 'Menunggu Bayar Tunai',

                value: pending,

                icon: Icons.schedule_rounded,

                color: AppColors.warningDark,

                background: AppColors.warningLight,

                subtitle: 'Antrean kasir saat ini',

                onTap: widget.onOpenCashier,
              ),

              _statCard(
                title: 'Belum Selesai',

                value: _text(summary['unfinished_orders']),

                icon: Icons.restaurant_menu_rounded,

                color: AppColors.infoDark,

                background: AppColors.infoLight,

                subtitle: 'Sesuai periode laporan',
              ),

              _statCard(
                title: 'Pesanan Selesai',

                value: _text(summary['completed_orders']),

                icon: Icons.task_alt_rounded,

                color: AppColors.successDark,

                background: AppColors.successLight,

                subtitle: 'Sesuai periode laporan',
              ),
            ]),

            if (snapshot.hasError) ...[
              const SizedBox(height: 12),

              Text(
                'Antrean kasir belum berhasil dimuat: '
                '${snapshot.error}',

                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ],
          ],
        );
      },
    );
  }

  // =====================================
  // CHART DATA
  // =====================================

  List<Map<String, dynamic>>? _chartRows(Map<String, dynamic> report) {
    final source = report['daily_sales'];

    if (source is! List) return null;

    final sales = <String, double>{};

    for (final item in source) {
      if (item is! Map) return null;

      final date = DateTime.tryParse(item['date']?.toString() ?? '');

      final amount = _number(item['total_sales']);

      if (date == null || amount == null || amount < 0) {
        return null;
      }

      final key = _dateKey(date);

      sales[key] = (sales[key] ?? 0) + amount.toDouble();
    }

    final start = DateTime.tryParse(report['start_date']?.toString() ?? '');

    final end = DateTime.tryParse(report['end_date']?.toString() ?? '');

    // Lengkapi tanggal yang tidak memiliki penjualan.

    if (start != null && end != null) {
      final first = DateTime.utc(start.year, start.month, start.day);

      final last = DateTime.utc(end.year, end.month, end.day);

      final days = last.difference(first).inDays + 1;

      if (days > 0 && days <= 62) {
        return List.generate(days, (index) {
          final date = first.add(Duration(days: index));

          final key = _dateKey(date);

          return {'date': key, 'total_sales': sales[key] ?? 0.0};
        });
      }
    }

    final keys = sales.keys.toList()..sort();

    return [
      for (final key in keys) {'date': key, 'total_sales': sales[key]},
    ];
  }

  String _axisLabel(double value) {
    if (value == 0) return '0';

    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}jt';
    }

    return '${(value / 1000).toStringAsFixed(0)}rb';
  }

  // =====================================
  // SALES CHART
  // =====================================

  Widget _salesChart(Map<String, dynamic> report) {
    final rows = _chartRows(report);

    if (rows == null || rows.isEmpty) {
      return _section(
        title: 'Grafik Penjualan Kantin',

        icon: Icons.bar_chart_rounded,

        children: [
          Padding(
            padding: const EdgeInsets.all(24),

            child: Center(
              child: Text(
                rows == null
                    ? 'Format data grafik belum sesuai.'
                    : 'Belum ada data penjualan.',

                textAlign: TextAlign.center,

                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
        ],
      );
    }

    final values = rows.map((row) {
      return (_number(row['total_sales']) ?? 0).toDouble();
    }).toList();

    double highest = 0;

    for (final value in values) {
      if (value > highest) {
        highest = value;
      }
    }

    final interval = highest == 0 ? 1000.0 : (highest / 3000).ceil() * 1000.0;

    final maxY = interval * 3;

    const chartHeight = 160.0;
    const axisWidth = 48.0;

    return _section(
      title: 'Grafik Penjualan Kantin',

      icon: Icons.bar_chart_rounded,

      subtitle: _periodLabel(report),

      children: [
        Text(
          _rupiah(values.fold<double>(0, (sum, value) => sum + value)),

          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Total berdasarkan data grafik harian',

          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),

        const SizedBox(height: 24),

        LayoutBuilder(
          builder: (context, constraints) {
            final minimumWidth = axisWidth + rows.length * 40.0;

            final width = constraints.maxWidth < minimumWidth
                ? minimumWidth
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
                            width: axisWidth,

                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,

                              crossAxisAlignment: CrossAxisAlignment.start,

                              children: [
                                for (int i = 3; i >= 0; i--)
                                  Text(
                                    _axisLabel(interval * i),

                                    style: const TextStyle(
                                      color: AppColors.textSecondary,

                                      fontSize: 10,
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

                                Positioned.fill(
                                  child: Row(
                                    children: [
                                      for (int i = 0; i < rows.length; i++)
                                        Expanded(
                                          child: Tooltip(
                                            message:
                                                '${rows[i]['date']}\n'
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

                                                  decoration: const BoxDecoration(
                                                    color: AppColors.primary,

                                                    borderRadius:
                                                        BorderRadius.vertical(
                                                          top: Radius.circular(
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

                    // SUMBU X
                    Row(
                      children: [
                        const SizedBox(width: axisWidth),

                        for (final row in rows)
                          Expanded(
                            child: Text(
                              _shortDate(row['date']),

                              textAlign: TextAlign.center,

                              style: const TextStyle(
                                color: AppColors.textSecondary,

                                fontSize: 10,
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

        const SizedBox(height: 20),

        const Row(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Icon(Icons.square_rounded, color: AppColors.primary, size: 13),

            SizedBox(width: 8),

            Text(
              'Penjualan Harian',

              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),

        const Divider(height: 32),

        ExpansionTile(
          tilePadding: EdgeInsets.zero,

          title: const Text(
            'Detail Penjualan Harian',

            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),

          children: [
            for (final row in rows)
              _infoRow(_text(row['date']), _rupiah(row['total_sales'])),
          ],
        ),
      ],
    );
  }

  // =====================================
  // INFORMATION ROW
  // =====================================

  Widget _infoRow(
    String title,
    String value, {
    Color color = AppColors.textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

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

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              value,

              textAlign: TextAlign.end,

              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // FINANCE SUMMARY
  // =====================================

  Widget _settlementSummary(Map<String, dynamic> summary) {
    return _section(
      title: 'Settlement Stand',

      icon: Icons.account_balance_wallet_outlined,

      subtitle:
          'Ringkasan dana penjualan seluruh stand '
          'berdasarkan laporan server.',

      children: [
        _infoRow(
          'Dana Sudah Diterima Stand',

          _rupiah(summary['received_amount']),

          color: AppColors.successDark,
        ),

        _infoRow(
          'Dana Sedang Dicairkan',

          _rupiah(summary['pending_settlement']),

          color: AppColors.infoDark,
        ),

        const Divider(height: 32),

        Container(
          width: double.infinity,

          padding: const EdgeInsets.all(18),

          decoration: BoxDecoration(
            color: AppColors.warningLight,

            borderRadius: BorderRadius.circular(16),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Text(
                'Dana Belum Diterima Stand',

                style: TextStyle(
                  color: AppColors.warningDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 10),

              FittedBox(
                fit: BoxFit.scaleDown,

                alignment: Alignment.centerLeft,

                child: Text(
                  _rupiah(summary['outstanding_amount']),

                  style: const TextStyle(
                    color: AppColors.warningDark,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,

          child: ElevatedButton.icon(
            onPressed: widget.onOpenFinance,

            icon: const Icon(Icons.account_balance_wallet_outlined),

            label: const Text('Kelola Keuangan & Settlement'),
          ),
        ),
      ],
    );
  }

  // =====================================
  // QUICK ACTION
  // =====================================

  Widget _quickAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),

        side: const BorderSide(color: AppColors.border),
      ),

      child: InkWell(
        onTap: onTap,

        borderRadius: BorderRadius.circular(18),

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                width: 46,
                height: 46,

                decoration: BoxDecoration(
                  color: AppColors.primarySoft,

                  borderRadius: BorderRadius.circular(14),
                ),

                child: Icon(icon, color: AppColors.primary, size: 25),
              ),

              const SizedBox(height: 14),

              Text(
                title,

                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                subtitle,

                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 12),

              const Icon(
                Icons.arrow_forward_rounded,

                color: AppColors.primary,

                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickActions() {
    return _responsiveGrid([
      _quickAction(
        title: 'Kelola Stand',

        subtitle: 'Atur stand dan akun penjual.',

        icon: Icons.storefront_outlined,

        onTap: widget.onOpenStands,
      ),

      _quickAction(
        title: 'Kasir Kantin',

        subtitle: 'Kelola pembayaran mahasiswa.',

        icon: Icons.qr_code_scanner_rounded,

        onTap: widget.onOpenCashier,
      ),

      _quickAction(
        title: 'Laporan Keuangan',

        subtitle: 'Lihat seluruh transaksi.',

        icon: Icons.analytics_outlined,

        onTap: widget.onOpenFinance,
      ),

      _quickAction(
        title: 'Settlement',

        subtitle: 'Kelola dana penjualan stand.',

        icon: Icons.account_balance_wallet_outlined,

        onTap: widget.onOpenFinance,
      ),
    ]);
  }

  // =====================================
  // RESPONSIVE DASHBOARD CONTENT
  // =====================================

  Widget _dashboardContent(Map<String, dynamic> report) {
    final summary = _map(report['summary']);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 850;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _salesHero(report),

            const SizedBox(height: 26),

            _sectionTitle('Ringkasan Transaksi'),

            const SizedBox(height: 16),

            _statistics(summary),

            const SizedBox(height: 24),

            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Expanded(flex: 3, child: _salesChart(report)),

                  const SizedBox(width: 16),

                  Expanded(flex: 2, child: _settlementSummary(summary)),
                ],
              )
            else ...[
              _salesChart(report),

              const SizedBox(height: 16),

              _settlementSummary(summary),
            ],
          ],
        );
      },
    );
  }

  // =====================================
  // ERROR STATE
  // =====================================

  Widget _errorState(String message) {
    return _section(
      title: 'Gagal Memuat Dashboard',

      icon: Icons.cloud_off_outlined,

      children: [
        Text(
          message.replaceFirst('Exception: ', ''),

          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),

        const SizedBox(height: 20),

        SizedBox(
          width: double.infinity,

          child: ElevatedButton.icon(
            onPressed: _refresh,

            icon: const Icon(Icons.refresh_rounded),

            label: const Text('Coba Lagi'),
          ),
        ),
      ],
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

          padding: const EdgeInsets.all(16),

          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    _header(),

                    const SizedBox(height: 20),

                    _periodSelector(),

                    const SizedBox(height: 20),

                    FutureBuilder<Map<String, dynamic>>(
                      future: _financeFuture,

                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(50),

                            child: Center(child: CircularProgressIndicator()),
                          );
                        }

                        if (snapshot.hasError) {
                          return _errorState(snapshot.error.toString());
                        }

                        final report = snapshot.data;

                        if (report == null) {
                          return _errorState('Laporan belum tersedia.');
                        }

                        return _dashboardContent(report);
                      },
                    ),

                    const SizedBox(height: 28),

                    _sectionTitle('Akses Cepat'),

                    const SizedBox(height: 16),

                    _quickActions(),

                    const SizedBox(height: 32),

                    const Text(
                      'Kantin Untag • Admin Center',

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        color: AppColors.textDisabled,
                        fontSize: 11,
                      ),
                    ),

                    const SizedBox(height: 24),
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
