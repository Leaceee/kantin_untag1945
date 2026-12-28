import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

import 'admin_finance_page.dart';

class AdminFinanceOverviewPage extends StatefulWidget {
  final ApiService api;

  const AdminFinanceOverviewPage({super.key, required this.api});

  @override
  State<AdminFinanceOverviewPage> createState() =>
      _AdminFinanceOverviewPageState();
}

class _AdminFinanceOverviewPageState extends State<AdminFinanceOverviewPage> {
  String _period = 'week';

  late Future<Map<String, dynamic>> _future;

  bool _opening = false;

  static const _periods = {
    'today': 'Harian',
    'week': 'Mingguan',
    'month': 'Bulanan',
  };

  @override
  void initState() {
    super.initState();

    _future = _loadFinance(_period);
  }

  // =====================================
  // HELPER DATA
  // =====================================

  Map<String, dynamic> _map(dynamic value) {
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  String _text(dynamic value, [String fallback = '-']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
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

  String _shortDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return _text(value);

    return '${date.day}/${date.month}';
  }

  String _periodLabel(Map<String, dynamic> report) {
    final start = report['start_date'];
    final end = report['end_date'];

    if (start == null || end == null) {
      return _periods[_period] ?? 'Periode laporan';
    }

    if (start.toString() == end.toString()) {
      return _text(start);
    }

    return '${_text(start)} — ${_text(end)}';
  }

  // =====================================
  // LOAD DATA KEUANGAN
  // =====================================

  Future<Map<String, dynamic>> _loadFinance(String period) async {
    final result = await widget.api.request(
      'admin_get_finance',
      data: {'period': period},
    );

    var report = _map(result);

    if (report['summary'] is! Map && report['data'] is Map) {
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
  // REFRESH LAPORAN
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadFinance(_period);

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  void _changePeriod(String period) {
    if (_period == period) return;

    setState(() {
      _period = period;
      _future = _loadFinance(period);
    });
  }

  // =====================================
  // BUKA SETTLEMENT LAMA
  // =====================================

  Future<void> _openSettlement() async {
    if (_opening) return;

    setState(() {
      _opening = true;
    });

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Pengelolaan Keuangan')),

            body: AdminFinancePage(api: widget.api),
          ),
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
  // REUSABLE SECTION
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
              Icon(icon, color: AppColors.primary, size: 24),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  title,

                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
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

  Widget _infoRow(
    String label,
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
              label,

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
  // PAGE HEADER
  // =====================================

  Widget _header() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          'Admin Center',

          style: TextStyle(
            color: AppColors.primary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Laporan Keuangan',

          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Pantau penjualan, transaksi, dan '
          'penyaluran dana seluruh stand.',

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
  // PERIOD SELECTOR
  // =====================================

  Widget _periodSelector() {
    return Container(
      padding: const EdgeInsets.all(5),

      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: AppColors.border),
      ),

      child: Row(
        children: [
          for (final entry in _periods.entries)
            Expanded(
              child: Material(
                color: _period == entry.key
                    ? AppColors.primary
                    : Colors.transparent,

                borderRadius: BorderRadius.circular(12),

                child: InkWell(
                  borderRadius: BorderRadius.circular(12),

                  onTap: () => _changePeriod(entry.key),

                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 4,
                    ),

                    child: Text(
                      entry.value,

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,

                        color: _period == entry.key
                            ? Colors.white
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =====================================
  // HERO PENJUALAN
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
            right: -65,
            top: -80,

            child: Container(
              width: 230,
              height: 230,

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
                    Expanded(
                      child: Text(
                        'Total Penjualan Kantin',

                        style: TextStyle(color: Colors.white70, fontSize: 14),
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

                    Container(width: 1, height: 60, color: Colors.white24),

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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String title, dynamic amount, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Icon(icon, color: Colors.white70, size: 23),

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
            _rupiah(amount),

            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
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
  }) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(18),

        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),

              borderRadius: BorderRadius.circular(13),
            ),

            child: Icon(icon, color: color, size: 23),
          ),

          const SizedBox(height: 16),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,

            child: Text(
              value,

              style: TextStyle(
                color: color,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            title,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATISTIK KEUANGAN
  // =====================================

  Widget _statistics(Map<String, dynamic> summary) {
    final cards = [
      _statCard(
        title: 'Total Pesanan',

        value: _text(summary['total_orders']),

        icon: Icons.receipt_long_outlined,

        color: AppColors.primary,
      ),

      _statCard(
        title: 'Dana Disalurkan',

        value: _rupiah(summary['received_amount']),

        icon: Icons.check_circle_outline,

        color: AppColors.successDark,
      ),

      _statCard(
        title: 'Dana Belum Disalurkan',

        value: _rupiah(summary['outstanding_amount']),

        icon: Icons.schedule_rounded,

        color: AppColors.warningDark,
      ),

      _statCard(
        title: 'Sedang Dicairkan',

        value: _rupiah(summary['pending_settlement']),

        icon: Icons.account_balance_wallet_outlined,

        color: AppColors.infoDark,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 800
            ? 4
            : constraints.maxWidth >= 280
            ? 2
            : 1;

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
  // DATA GRAFIK
  // =====================================

  List<Map<String, dynamic>>? _chartRows(Map<String, dynamic> report) {
    final source = report['daily_sales'];

    if (source is! List) return null;

    final rows = <Map<String, dynamic>>[];

    for (final item in source) {
      if (item is! Map) return null;

      final row = _map(item);

      final date = DateTime.tryParse(row['date']?.toString() ?? '');

      final amount = _number(row['total_sales']);

      if (date == null || amount == null || amount < 0) {
        return null;
      }

      rows.add({
        'date': date.toIso8601String(),
        'total_sales': amount.toDouble(),
      });
    }

    rows.sort((a, b) => a['date'].toString().compareTo(b['date'].toString()));

    return rows;
  }

  String _axisLabel(double value) {
    if (value == 0) return '0';

    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}jt';
    }

    return '${(value / 1000).toStringAsFixed(0)}rb';
  }

  // =====================================
  // GRAFIK PENJUALAN
  // =====================================

  Widget _salesChart(Map<String, dynamic> report) {
    final rows = _chartRows(report);

    if (rows == null || rows.isEmpty) {
      return _section(
        title: 'Grafik Penjualan',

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

    const chartHeight = 170.0;
    const axisWidth = 48.0;

    return _section(
      title: 'Grafik Penjualan',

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
            final minimumWidth = axisWidth + rows.length * 44.0;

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
                                                '${_shortDate(rows[i]['date'])}\n'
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

        const Divider(height: 30),

        ExpansionTile(
          tilePadding: EdgeInsets.zero,

          title: const Text(
            'Detail Penjualan Harian',

            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),

          children: [
            for (final row in rows)
              _infoRow(_shortDate(row['date']), _rupiah(row['total_sales'])),
          ],
        ),
      ],
    );
  }

  // =====================================
  // METODE PEMBAYARAN
  // =====================================

  Widget _paymentMethods(Map<String, dynamic> summary) {
    final cash = _number(summary['cash_sales']);

    final online = _number(summary['online_sales']);

    final total = (cash ?? 0) + (online ?? 0);

    final valid =
        cash != null && online != null && cash >= 0 && online >= 0 && total > 0;

    final ratio = valid ? (cash / total).clamp(0.0, 1.0).toDouble() : 0.0;

    return _section(
      title: 'Metode Pembayaran',

      icon: Icons.payments_outlined,

      children: [
        if (valid) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(30),

            child: LinearProgressIndicator(
              value: ratio,

              minHeight: 14,

              color: AppColors.primary,

              backgroundColor: const Color(0xFFFCA5A5),
            ),
          ),

          const SizedBox(height: 20),
        ],

        _methodRow(
          title: 'Pembayaran Tunai',
          value: cash,
          color: AppColors.primary,
          percentage: valid ? ratio * 100 : null,
        ),

        const Divider(height: 24),

        _methodRow(
          title: 'Pembayaran Online',
          value: online,
          color: const Color(0xFFFCA5A5),

          percentage: valid ? (1 - ratio) * 100 : null,
        ),
      ],
    );
  }

  Widget _methodRow({
    required String title,
    required num? value,
    required Color color,
    double? percentage,
  }) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,

          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                title,

                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),

              if (percentage != null)
                Text(
                  '${percentage.toStringAsFixed(1)}%',

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ),

        Flexible(
          child: Text(
            _rupiah(value),

            textAlign: TextAlign.end,

            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
      ],
    );
  }

  // =====================================
  // RINGKASAN TRANSAKSI
  // =====================================

  Widget _transactionSummary(Map<String, dynamic> summary) {
    return _section(
      title: 'Ringkasan Transaksi',

      icon: Icons.receipt_long_outlined,

      children: [
        _infoRow('Total Pesanan', _text(summary['total_orders'])),

        _infoRow(
          'Pesanan Selesai',
          _text(summary['completed_orders']),

          color: AppColors.successDark,
        ),

        _infoRow(
          'Pesanan Belum Selesai',
          _text(summary['unfinished_orders']),

          color: AppColors.warningDark,
        ),

        const Divider(),

        _infoRow('Total Produk Terjual', _text(summary['total_items'])),
      ],
    );
  }

  // =====================================
  // SETTLEMENT SUMMARY
  // =====================================

  Widget _settlementSummary(Map<String, dynamic> summary) {
    return _section(
      title: 'Settlement Stand',

      icon: Icons.account_balance_wallet_outlined,

      subtitle:
          'Ringkasan penyaluran dana berdasarkan '
          'data laporan server.',

      children: [
        _infoRow(
          'Dana Sudah Disalurkan',

          _rupiah(summary['received_amount']),

          color: AppColors.successDark,
        ),

        _infoRow(
          'Sedang Dicairkan',

          _rupiah(summary['pending_settlement']),

          color: AppColors.infoDark,
        ),

        const Divider(height: 30),

        Container(
          width: double.infinity,

          padding: const EdgeInsets.all(20),

          decoration: BoxDecoration(
            color: AppColors.warningLight,

            borderRadius: BorderRadius.circular(16),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Text(
                'Dana Belum Disalurkan',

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
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        const Text(
          'Periksa rincian dana setiap stand sebelum '
          'membuat atau mengonfirmasi settlement.',

          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,

          child: ElevatedButton.icon(
            onPressed: _opening ? null : _openSettlement,

            icon: const Icon(Icons.account_balance_wallet_outlined),

            label: const Text('Kelola Settlement'),
          ),
        ),
      ],
    );
  }

  // =====================================
  // RESPONSIVE LAYOUT
  // =====================================

  Widget _responsivePair(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 850) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Expanded(child: first),

              const SizedBox(width: 16),

              Expanded(child: second),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [first, const SizedBox(height: 16), second],
        );
      },
    );
  }

  // =====================================
  // FINANCE CONTENT
  // =====================================

  Widget _financeContent(Map<String, dynamic> report) {
    final summary = _map(report['summary']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        _salesHero(report),

        const SizedBox(height: 24),

        const Text(
          'Ringkasan Keuangan',

          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 16),

        _statistics(summary),

        const SizedBox(height: 20),

        _salesChart(report),

        const SizedBox(height: 16),

        _responsivePair(_transactionSummary(summary), _paymentMethods(summary)),

        const SizedBox(height: 16),

        _settlementSummary(summary),

        const SizedBox(height: 16),

        const Text(
          'Tanda (-) menunjukkan data belum tersedia '
          'atau belum sesuai dengan format laporan.',

          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // =====================================
  // ERROR STATE
  // =====================================

  Widget _errorState(String message) {
    return _section(
      title: 'Gagal Memuat Keuangan',

      icon: Icons.cloud_off_outlined,

      children: [
        Text(
          message.replaceFirst('Exception: ', ''),

          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),

        const SizedBox(height: 18),

        SizedBox(
          width: double.infinity,

          child: OutlinedButton.icon(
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

      appBar: AppBar(
        automaticallyImplyLeading: false,

        backgroundColor: AppColors.surface,

        foregroundColor: AppColors.textPrimary,

        title: const Text('Keuangan Admin'),

        actions: [
          IconButton(
            tooltip: 'Perbarui Laporan',

            onPressed: _refresh,

            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),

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

                    const SizedBox(height: 16),

                    // Settlement tetap dapat dibuka
                    // walaupun laporan gagal dimuat.
                    OutlinedButton.icon(
                      onPressed: _opening ? null : _openSettlement,

                      icon: const Icon(Icons.account_balance_wallet_outlined),

                      label: const Text('Laporan Per Stand & Settlement'),
                    ),

                    const SizedBox(height: 20),

                    FutureBuilder<Map<String, dynamic>>(
                      future: _future,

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

                        return _financeContent(report);
                      },
                    ),

                    const SizedBox(height: 32),

                    const Text(
                      'Kantin Untag • Admin Center',

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        color: AppColors.textSecondary,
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
