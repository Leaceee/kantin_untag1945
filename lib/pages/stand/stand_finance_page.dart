
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

class StandFinancePage extends StatefulWidget {
  final ApiService api;

  const StandFinancePage({
    super.key,
    required this.api,
  });

  @override
  State<StandFinancePage> createState() =>
      _StandFinancePageState();
}

class _StandFinancePageState
    extends State<StandFinancePage> {
  String _period = 'week';

  late Future<Map<String, dynamic>> _financeFuture;

  late Future<List<Map<String, dynamic>>>
      _settlementFuture;

  static const periods = {
    'today': 'Hari Ini',
    'week': 'Mingguan',
    'month': 'Bulanan',
  };

  @override
  void initState() {
    super.initState();

    _financeFuture = _loadFinance(_period);
    _settlementFuture = _loadSettlements();
  }

  // =====================================
  // HELPER DATA
  // =====================================

  Map<String, dynamic> _map(dynamic value) {
    return value is Map
        ? Map<String, dynamic>.from(value)
        : {};
  }

  List<Map<String, dynamic>> _rows(dynamic value) {
    return value is List
        ? value.whereType<Map>().map(_map).toList()
        : [];
  }

  String _text(
    dynamic value, [
    String fallback = '-',
  ]) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  num? _number(dynamic value) {
    final number = num.tryParse(
      value?.toString() ?? '',
    );

    if (number == null || !number.isFinite) {
      return null;
    }

    return number;
  }

  dynamic _first(
    Map<String, dynamic> data,
    List<String> keys,
  ) {
    for (final key in keys) {
      if (data[key] != null) {
        return data[key];
      }
    }

    return null;
  }

  String _rupiah(dynamic value) {
    final number = _number(value);

    if (number == null) return '-';

    final formatted = number
        .round()
        .abs()
        .toString()
        .replaceAllMapped(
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
    final date = DateTime.tryParse(
      value?.toString() ?? '',
    );

    if (date == null) return _text(value);

    return '${date.day}/${date.month}';
  }

  String _formatDate(dynamic value) {
    final raw = _text(value, '');

    final date = DateTime.tryParse(raw);

    if (date == null) {
      return raw.isEmpty ? '-' : raw;
    }

    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    return '${date.day} '
        '${months[date.month - 1]} '
        '${date.year}';
  }

  // =====================================
  // LOAD LAPORAN KEUANGAN
  // =====================================

  Future<Map<String, dynamic>> _loadFinance(
    String period,
  ) async {
    final result = await widget.api.request(
      'stand_get_finance',
      data: {
        'period': period,
      },
    );

    var report = _map(result);

    if (report['summary'] is! Map &&
        report['data'] is Map) {
      report = _map(report['data']);
    }

    if (report['report'] is Map) {
      report = _map(report['report']);
    }

    if (report['summary'] is! Map) {
      throw const FormatException(
        'Format laporan keuangan tidak sesuai.',
      );
    }

    return report;
  }

  // =====================================
  // LOAD RIWAYAT SETTLEMENT
  // =====================================

  List<Map<String, dynamic>> _settlementRows(
    dynamic result,
  ) {
    if (result is List) {
      return _rows(result);
    }

    if (result is Map) {
      for (final key in [
        'settlements',
        'items',
        'data',
        'history',
      ]) {
        if (result[key] is List) {
          return _rows(result[key]);
        }
      }

      if (result['data'] is Map) {
        return _settlementRows(result['data']);
      }
    }

    throw const FormatException(
      'Format riwayat settlement tidak sesuai.',
    );
  }

  Future<List<Map<String, dynamic>>>
      _loadSettlements() async {
    final result = await widget.api.request(
      'stand_get_settlements',
    );

    final settlements = _settlementRows(result);

    settlements.sort((a, b) {
      final dateA = _text(a['created_at'], '');
      final dateB = _text(b['created_at'], '');

      final dateCompare = dateB.compareTo(dateA);

      if (dateCompare != 0) {
        return dateCompare;
      }

      return (_number(b['id']) ?? 0).compareTo(
        _number(a['id']) ?? 0,
      );
    });

    return settlements;
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted) return;

    final finance = _loadFinance(_period);
    final settlements = _loadSettlements();

    setState(() {
      _financeFuture = finance;
      _settlementFuture = settlements;
    });

    try {
      await Future.wait<dynamic>([
        finance,
        settlements,
      ]);
    } catch (_) {
      // Error ditampilkan pada FutureBuilder.
    }
  }

  void _changePeriod(String period) {
    if (_period == period) return;

    setState(() {
      _period = period;
      _financeFuture = _loadFinance(period);
    });
  }

  void _retrySettlement() {
    setState(() {
      _settlementFuture = _loadSettlements();
    });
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
        border: Border.all(
          color: AppColors.border,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Icon(
                icon,
                color: AppColors.primary,
                size: 23,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  title,

                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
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
      padding: const EdgeInsets.symmetric(
        vertical: 9,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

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

  Widget _notice({
    required String message,
    required Color color,
    required Color background,
    IconData icon = Icons.info_outline_rounded,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Icon(
            icon,
            color: color,
            size: 21,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,

              style: TextStyle(
                color: color,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 24,
          horizontal: 12,
        ),

        child: Column(
          children: [
            const Icon(
              Icons.insert_chart_outlined_rounded,
              color: AppColors.textDisabled,
              size: 40,
            ),

            const SizedBox(height: 12),

            Text(
              message,

              textAlign: TextAlign.center,

              style: const TextStyle(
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
  // PERIOD SELECTOR
  // =====================================

  Widget _periodSelector() {
    return Container(
      padding: const EdgeInsets.all(5),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
        ),
      ),

      child: Row(
        children: [
          for (final entry in periods.entries)
            Expanded(
              child: Material(
                color: _period == entry.key
                    ? AppColors.primary
                    : Colors.transparent,

                borderRadius:
                    BorderRadius.circular(12),

                child: InkWell(
                  borderRadius:
                      BorderRadius.circular(12),

                  onTap: () =>
                      _changePeriod(entry.key),

                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 4,
                    ),

                    child: Text(
                      entry.value,

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,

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

  String _periodLabel(
    Map<String, dynamic> report,
  ) {
    final start = report['start_date'];
    final end = report['end_date'];

    if (start == null || end == null) {
      return periods[_period] ?? 'Periode Laporan';
    }

    if (_text(start) == _text(end)) {
      return _formatDate(start);
    }

    return '${_formatDate(start)} – '
        '${_formatDate(end)}';
  }

  // =====================================
  // SALES HERO
  // =====================================

  Widget _salesHero(
    Map<String, dynamic> report,
  ) {
    final summary = _map(report['summary']);

    return Container(
      width: double.infinity,

      clipBehavior: Clip.antiAlias,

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

      child: Stack(
        children: [
          Positioned(
            top: -85,
            right: -65,

            child: Container(
              width: 240,
              height: 240,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: Colors.white.withValues(
                  alpha: 0.07,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(24),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total Penjualan',

                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight:
                              FontWeight.w600,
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

                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),

                const Divider(
                  height: 36,
                  color: Colors.white24,
                ),

                Row(
                  children: [
                    Expanded(
                      child: _heroMetric(
                        'Penjualan Tunai',
                        summary['cash_sales'],
                        Icons.payments_outlined,
                      ),
                    ),

                    Container(
                      width: 1,
                      height: 50,
                      color: Colors.white24,
                    ),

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

  Widget _heroMetric(
    String label,
    dynamic value,
    IconData icon,
  ) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        Icon(
          icon,
          color: Colors.white70,
          size: 22,
        ),

        const SizedBox(height: 10),

        Text(
          label,

          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11,
          ),
        ),

        const SizedBox(height: 6),

        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,

          child: Text(
            _rupiah(value),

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
  // FINANCE STATISTIC CARD
  // =====================================

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.border,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Container(
            width: 42,
            height: 42,

            decoration: BoxDecoration(
              color: background,
              borderRadius:
                  BorderRadius.circular(12),
            ),

            child: Icon(
              icon,
              color: color,
              size: 23,
            ),
          ),

          const SizedBox(height: 16),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,

            child: Text(
              value,

              style: TextStyle(
                color: color,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(height: 7),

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

  Widget _statistics(
    Map<String, dynamic> summary,
  ) {
    final profit =
        _number(summary['gross_profit']);

    final missingCost =
        _number(summary['orders_missing_cost']);

    final profitColor =
        profit == null || missingCost == null
            ? AppColors.textSecondary
            : profit < 0
                ? AppColors.error
                : AppColors.successDark;

    final cards = [
      _statCard(
        title: 'Modal Tercatat',
        value: _rupiah(summary['recorded_cost']),
        icon: Icons.inventory_2_outlined,
        color: AppColors.textPrimary,
        background: AppColors.background,
      ),

      _statCard(
        title: 'Laba Kotor',
        value: missingCost == 0
            ? _rupiah(profit)
            : '-',
        icon: Icons.trending_up_rounded,
        color: profitColor,
        background: profit != null && profit < 0
            ? AppColors.errorLight
            : AppColors.successLight,
      ),

      _statCard(
        title: 'Dana Diterima',
        value: _rupiah(summary['received_amount']),
        icon: Icons.check_circle_outline_rounded,
        color: AppColors.successDark,
        background: AppColors.successLight,
      ),

      _statCard(
        title: 'Dana Belum Diterima',
        value: _rupiah(
          summary['outstanding_amount'],
        ),
        icon: Icons.schedule_rounded,
        color: AppColors.warningDark,
        background: AppColors.warningLight,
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
  // ORDER SUMMARY
  // =====================================

  Widget _orderSummary(
    Map<String, dynamic> summary,
  ) {
    return _section(
      title: 'Ringkasan Transaksi',

      icon: Icons.receipt_long_outlined,

      children: [
        _infoRow(
          'Total Pesanan',
          _text(summary['total_orders']),
        ),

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

        _infoRow(
          'Total Produk Terjual',
          _text(summary['total_items']),
          color: AppColors.primary,
        ),
      ],
    );
  }

  // =====================================
  // GROSS PROFIT
  // =====================================

  Widget _profitSection(
    Map<String, dynamic> summary,
  ) {
    final sales =
        _number(summary['gross_sales']);

    final profit =
        _number(summary['gross_profit']);

    final missing =
        _number(summary['orders_missing_cost']);

    final complete = missing == 0;

    final margin =
        complete &&
                sales != null &&
                sales > 0 &&
                profit != null
            ? profit / sales * 100
            : null;

    return _section(
      title: 'Analisis Keuntungan',

      icon: Icons.analytics_outlined,

      children: [
        _infoRow(
          'Total Penjualan',
          _rupiah(sales),
        ),

        _infoRow(
          'Modal Tercatat',
          _rupiah(summary['recorded_cost']),
        ),

        _infoRow(
          'Pesanan Tanpa Data Modal',
          _text(missing),
        ),

        const Divider(height: 30),

        _infoRow(
          'Laba Kotor',
          complete ? _rupiah(profit) : '-',

          color: profit != null && profit < 0
              ? AppColors.error
              : AppColors.successDark,
        ),

        _infoRow(
          'Margin Laba Kotor',
          margin == null
              ? '-'
              : '${margin.toStringAsFixed(2).replaceAll('.', ',')}%',
        ),

        const SizedBox(height: 16),

        if (!complete)
          _notice(
            message: missing == null
                ? 'Kelengkapan data modal belum diketahui.'
                : 'Masih ada $missing pesanan tanpa '
                    'data modal lengkap. Laba kotor '
                    'belum dapat dipastikan.',

            color: AppColors.warningDark,
            background: AppColors.warningLight,
            icon: Icons.warning_amber_rounded,
          )
        else
          _notice(
            message:
                'Laba kotor belum dikurangi '
                'biaya operasional dan biaya lainnya.',

            color: AppColors.infoDark,
            background: AppColors.infoLight,
          ),
      ],
    );
  }

  // =====================================
  // PREPARE DAILY SALES
  // =====================================

  List<Map<String, dynamic>>? _chartRows(
    Map<String, dynamic> report,
  ) {
    if (report['daily_sales'] is! List) {
      return null;
    }

    final source = report['daily_sales'] as List;

    final sales = <String, double>{};

    for (final row in source) {
      if (row is! Map) return null;

      final date = DateTime.tryParse(
        row['date']?.toString() ?? '',
      );

      final amount = _number(
        row['total_sales'],
      );

      if (date == null ||
          amount == null ||
          amount < 0) {
        return null;
      }

      final key = _dateKey(date);

      sales[key] =
          (sales[key] ?? 0) + amount.toDouble();
    }

    final start = DateTime.tryParse(
      report['start_date']?.toString() ?? '',
    );

    final end = DateTime.tryParse(
      report['end_date']?.toString() ?? '',
    );

    // Lengkapi tanggal kosong jika periode
    // benar-benar diketahui dari server.

    if (start != null && end != null) {
      final first = DateTime.utc(
        start.year,
        start.month,
        start.day,
      );

      final last = DateTime.utc(
        end.year,
        end.month,
        end.day,
      );

      final days =
          last.difference(first).inDays + 1;

      if (days > 0 && days <= 62) {
        return List.generate(days, (index) {
          final date = first.add(
            Duration(days: index),
          );

          final key = _dateKey(date);

          return {
            'date': key,
            'total_sales': sales[key] ?? 0.0,
          };
        });
      }
    }

    // Jika periode tidak tersedia,
    // tampilkan tanggal dari data asli.

    final keys = sales.keys.toList()..sort();

    return [
      for (final key in keys)
        {
          'date': key,
          'total_sales': sales[key],
        },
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

  Widget _salesChart(
    Map<String, dynamic> report,
  ) {
    final rows = _chartRows(report);

    if (rows == null || rows.isEmpty) {
      return _section(
        title: 'Grafik Penjualan',
        icon: Icons.bar_chart_rounded,

        children: [
          _empty(
            rows == null
                ? 'Data grafik belum tersedia atau '
                    'formatnya tidak sesuai.'
                : 'Belum ada data penjualan.',
          ),
        ],
      );
    }

    final values = rows.map((row) {
      return (_number(row['total_sales']) ?? 0)
          .toDouble();
    }).toList();

    final highest = values.fold<double>(
      0,
      (a, b) => math.max(a, b),
    );

    final interval = highest == 0
        ? 1000.0
        : (highest / 3000).ceil() * 1000.0;

    final maxY = interval * 3;

    const chartHeight = 160.0;
    const axisWidth = 44.0;

    return _section(
      title: 'Grafik Penjualan',

      icon: Icons.bar_chart_rounded,

      subtitle: _periodLabel(report),

      children: [
        if (highest == 0) ...[
          _notice(
            message: 'Belum ada penjualan '
                'pada periode ini.',
            color: AppColors.textSecondary,
            background: AppColors.background,
          ),

          const SizedBox(height: 16),
        ],

        if (rows.length > 7) ...[
          const Text(
            'Geser grafik untuk melihat '
            'tanggal lainnya.',

            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 14),
        ],

        LayoutBuilder(
          builder: (context, constraints) {
            final width = math.max(
              constraints.maxWidth,
              axisWidth + rows.length * 40.0,
            );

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
                              mainAxisAlignment:
                                  MainAxisAlignment
                                      .spaceBetween,

                              crossAxisAlignment:
                                  CrossAxisAlignment.start,

                              children: [
                                for (int i = 3; i >= 0; i--)
                                  Text(
                                    _axisLabel(
                                      interval * i,
                                    ),

                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors
                                          .textSecondary,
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
                                        MainAxisAlignment
                                            .spaceBetween,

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
                                      for (int i = 0;
                                          i < rows.length;
                                          i++)
                                        Expanded(
                                          child: Tooltip(
                                            message:
                                                '${_formatDate(rows[i]['date'])}\n'
                                                '${_rupiah(values[i])}',

                                            child: SizedBox.expand(
                                              child: Align(
                                                alignment:
                                                    Alignment
                                                        .bottomCenter,

                                                child: Container(
                                                  width: 24,

                                                  height:
                                                      values[i] /
                                                      maxY *
                                                      chartHeight,

                                                  decoration:
                                                      const BoxDecoration(
                                                    color:
                                                        AppColors.primary,

                                                    borderRadius:
                                                        BorderRadius.vertical(
                                                      top: Radius.circular(5),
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
                        const SizedBox(
                          width: axisWidth,
                        ),

                        for (final row in rows)
                          Expanded(
                            child: Text(
                              _shortDate(row['date']),

                              textAlign: TextAlign.center,

                              style: const TextStyle(
                                color:
                                    AppColors.textSecondary,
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

        const SizedBox(height: 22),

        const Row(
          mainAxisAlignment:
              MainAxisAlignment.center,

          children: [
            Icon(
              Icons.square_rounded,
              color: AppColors.primary,
              size: 13,
            ),

            SizedBox(width: 7),

            Text(
              'Penjualan Harian',

              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),

        const Divider(height: 32),

        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,

          title: const Text(
            'Detail Penjualan Harian',

            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),

          children: [
            for (final row in rows)
              _infoRow(
                _formatDate(row['date']),
                _rupiah(row['total_sales']),
              ),
          ],
        ),
      ],
    );
  }

  // =====================================
  // PAYMENT METHOD
  // =====================================

  Widget _paymentMethods(
    Map<String, dynamic> summary,
  ) {
    final cash =
        _number(summary['cash_sales']);

    final online =
        _number(summary['online_sales']);

    final valid = cash != null &&
        online != null &&
        cash >= 0 &&
        online >= 0;

    final total = (cash ?? 0) + (online ?? 0);

    final cashRatio =
        valid && total > 0
            ? (cash / total)
                .clamp(0.0, 1.0)
                .toDouble()
            : 0.0;

    final onlineRatio = 1 - cashRatio;

    return _section(
      title: 'Metode Pembayaran',

      icon: Icons.payments_outlined,

      children: [
        if (valid && total > 0) ...[
          ClipRRect(
            borderRadius:
                BorderRadius.circular(30),

            child: SizedBox(
              height: 14,

              child: Row(
                children: [
                  if (cashRatio > 0)
                    Expanded(
                      flex: math.max(
                        1,
                        (cashRatio * 1000).round(),
                      ),

                      child: Container(
                        color: AppColors.primary,
                      ),
                    ),

                  if (onlineRatio > 0)
                    Expanded(
                      flex: math.max(
                        1,
                        (onlineRatio * 1000).round(),
                      ),

                      child: Container(
                        color: const Color(0xFFFCA5A5),
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
        ],

        _paymentMethodRow(
          title: 'Tunai',
          amount: cash,
          color: AppColors.primary,

          percentage: valid && total > 0
              ? cashRatio * 100
              : null,
        ),

        const Divider(height: 24),

        _paymentMethodRow(
          title: 'Online',
          amount: online,
          color: const Color(0xFFFCA5A5),

          percentage: valid && total > 0
              ? onlineRatio * 100
              : null,
        ),
      ],
    );
  }

  Widget _paymentMethodRow({
    required String title,
    required dynamic amount,
    required Color color,
    required double? percentage,
  }) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,

          decoration: BoxDecoration(
            color: color,
            borderRadius:
                BorderRadius.circular(4),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                title,

                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),

              if (percentage != null) ...[
                const SizedBox(height: 5),

                Text(
                  '${percentage.toStringAsFixed(1)}%',

                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),

        Flexible(
          child: Text(
            _rupiah(amount),

            textAlign: TextAlign.end,

            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  // =====================================
  // PAYMENT CHANNELS
  // =====================================

  String _channelLabel(dynamic value) {
    final channel =
        _text(value, '').toLowerCase();

    const labels = {
      'cash': 'Tunai',
      'qris': 'QRIS',
      'gopay': 'GoPay',
      'shopeepay': 'ShopeePay',
      'dana': 'DANA',
      'bank_transfer': 'Virtual Account',
      'credit_card': 'Kartu Kredit',
      'midtrans': 'Midtrans',
    };

    return labels[channel] ??
        _text(value, 'Belum diketahui');
  }

  Widget _paymentChannels(
    Map<String, dynamic> report,
  ) {
    final rows = _rows(
      report['payment_channels'],
    );

    return _section(
      title: 'Rincian Pembayaran',

      icon: Icons.account_balance_outlined,

      children: [
        if (rows.isEmpty)
          _empty('Belum ada rincian pembayaran.'),

        for (final row in rows)
          _infoRow(
            _channelLabel(
              _first(row, [
                'payment_channel',
                'channel',
                'payment_method',
              ]),
            ),

            _rupiah(
              _first(row, [
                'total_sales',
                'amount',
                'total_amount',
              ]),
            ),
          ),
      ],
    );
  }

  // =====================================
  // TOP PRODUCTS
  // =====================================

  Widget _topProducts(
    Map<String, dynamic> report,
  ) {
    final products = _rows(
      report['top_products'],
    );

    num? quantity(Map<String, dynamic> item) {
      return _number(
        _first(item, [
          'total_qty',
          'total_quantity',
          'quantity',
          'qty',
          'total_items',
        ]),
      );
    }

    products.sort(
      (a, b) => (quantity(b) ?? 0).compareTo(
        quantity(a) ?? 0,
      ),
    );

    final maxQuantity = products.fold<num>(
      0,
      (max, item) => math.max(
        max,
        quantity(item) ?? 0,
      ),
    );

    return _section(
      title: 'Produk Terlaris',

      icon: Icons.local_fire_department_outlined,

      subtitle: 'Berdasarkan jumlah produk terjual.',

      children: [
        if (products.isEmpty)
          _empty(
            'Belum ada produk terjual '
            'pada periode ini.',
          ),

        for (int i = 0;
            i < products.length && i < 10;
            i++) ...[
          _topProductRow(
            rank: i + 1,
            product: products[i],
            quantity: quantity(products[i]),
            maxQuantity: maxQuantity,
          ),

          if (i < products.length - 1 && i < 9)
            const Divider(height: 28),
        ],
      ],
    );
  }

  Widget _topProductRow({
    required int rank,
    required Map<String, dynamic> product,
    required num? quantity,
    required num maxQuantity,
  }) {
    final progress =
        maxQuantity > 0 && quantity != null
            ? (quantity / maxQuantity)
                .clamp(0.0, 1.0)
                .toDouble()
            : 0.0;

    final sales = _first(product, [
      'total_sales',
      'gross_sales',
      'revenue',
      'subtotal',
    ]);

    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        Container(
          width: 40,
          height: 40,

          alignment: Alignment.center,

          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius:
                BorderRadius.circular(12),
          ),

          child: Text(
            '$rank',

            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                _text(
                  product['product_name'] ??
                      product['name'],
                ),

                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                _rupiah(sales),

                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),

              if (quantity != null &&
                  maxQuantity > 0) ...[
                const SizedBox(height: 12),

                ClipRRect(
                  borderRadius:
                      BorderRadius.circular(20),

                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    color: AppColors.primary,
                    backgroundColor:
                        AppColors.primarySoft,
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(width: 12),

        Text(
          quantity == null
              ? '-'
              : '$quantity pcs',

          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // =====================================
  // SETTLEMENT SUMMARY
  // =====================================

  Widget _settlementSummary(
    Map<String, dynamic> summary,
  ) {
    return _section(
      title: 'Pencairan Dana',

      icon: Icons.account_balance_wallet_outlined,

      subtitle:
          'Dana penjualan yang dikelola '
          'oleh Admin Kantin Untag.',

      children: [
        _infoRow(
          'Dana Sudah Diterima',

          _rupiah(summary['received_amount']),

          color: AppColors.successDark,
        ),

        _infoRow(
          'Dana Belum Diterima',

          _rupiah(
            summary['outstanding_amount'],
          ),

          color: AppColors.warningDark,
        ),

        const Divider(height: 28),

        _infoRow(
          'Sedang Dicairkan',

          _rupiah(
            summary['pending_settlement'],
          ),

          color: AppColors.infoDark,
        ),

        const SizedBox(height: 12),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),

          decoration: BoxDecoration(
            color: AppColors.primarySoft,

            borderRadius:
                BorderRadius.circular(16),
          ),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              const Text(
                'Dana Tersedia untuk Dicairkan',

                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 10),

              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,

                child: Text(
                  _rupiah(
                    summary['available_settlement'],
                  ),

                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        _notice(
          message:
              'Pencairan dana dilakukan oleh Admin. '
              'Penjual dapat memantau statusnya '
              'melalui riwayat settlement.',

          color: AppColors.infoDark,
          background: AppColors.infoLight,
        ),
      ],
    );
  }

  // =====================================
  // SETTLEMENT STATUS
  // =====================================

  String _settlementStatusLabel(
    String status,
  ) {
    switch (status) {
      case 'pending':
        return 'Menunggu Konfirmasi';

      case 'processing':
        return 'Sedang Diproses';

      case 'confirmed':
        return 'Dikonfirmasi';

      case 'paid':
      case 'completed':
      case 'received':
        return 'Selesai';

      case 'cancelled':
      case 'canceled':
        return 'Dibatalkan';

      case 'failed':
        return 'Gagal';

      default:
        return status.isEmpty
            ? 'Belum diketahui'
            : status;
    }
  }

  Color _settlementColor(String status) {
    switch (status) {
      case 'confirmed':
      case 'paid':
      case 'completed':
      case 'received':
        return AppColors.successDark;

      case 'pending':
        return AppColors.warningDark;

      case 'processing':
        return AppColors.infoDark;

      case 'cancelled':
      case 'canceled':
      case 'failed':
        return AppColors.error;

      default:
        return AppColors.textSecondary;
    }
  }

  // =====================================
  // SETTLEMENT ITEM
  // =====================================

  Widget _settlementItem(
    Map<String, dynamic> settlement,
  ) {
    final status = _text(
      settlement['status'],
      '',
    ).toLowerCase();

    final color = _settlementColor(status);

    final amount = _first(settlement, [
      'amount',
      'total_amount',
      'settlement_amount',
    ]);

    final code = _text(
      settlement['settlement_code'] ??
          settlement['code'],
      'Settlement #${_text(settlement['id'])}',
    );

    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: AppColors.background,

        borderRadius:
            BorderRadius.circular(15),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Container(
                width: 42,
                height: 42,

                decoration: BoxDecoration(
                  color: color.withValues(
                    alpha: 0.10,
                  ),

                  borderRadius:
                      BorderRadius.circular(12),
                ),

                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: color,
                  size: 22,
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
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      _formatDate(
                        settlement['created_at'],
                      ),

                      style: const TextStyle(
                        color:
                            AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              Flexible(
                child: Text(
                  _rupiah(amount),

                  textAlign: TextAlign.end,

                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 7,
            ),

            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.10,
              ),

              borderRadius:
                  BorderRadius.circular(30),
            ),

            child: Text(
              _settlementStatusLabel(status),

              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          if (settlement['confirmed_at'] != null)
            _infoRow(
              'Dikonfirmasi',
              _formatDate(
                settlement['confirmed_at'],
              ),
            ),

          if (_text(
            settlement['note'],
            '',
          ).isNotEmpty)
            _infoRow(
              'Catatan',
              _text(settlement['note']),
            ),
        ],
      ),
    );
  }

  // =====================================
  // SETTLEMENT HISTORY
  // =====================================

  Widget _settlementHistory() {
    return _section(
      title: 'Riwayat Settlement',

      icon: Icons.history_rounded,

      subtitle:
          'Riwayat pencairan dana dari Admin. '
          'Tidak mengikuti filter laporan penjualan.',

      children: [
        FutureBuilder<
            List<Map<String, dynamic>>>(
          future: _settlementFuture,

          builder: (context, snapshot) {
            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(24),

                child: Center(
                  child:
                      CircularProgressIndicator(),
                ),
              );
            }

            if (snapshot.hasError) {
              return Column(
                children: [
                  _notice(
                    message:
                        snapshot.error.toString(),

                    color: AppColors.error,

                    background:
                        AppColors.errorLight,

                    icon: Icons.error_outline,
                  ),

                  const SizedBox(height: 12),

                  OutlinedButton.icon(
                    onPressed: _retrySettlement,

                    icon: const Icon(
                      Icons.refresh_rounded,
                    ),

                    label: const Text('Coba Lagi'),
                  ),
                ],
              );
            }

            final settlements =
                snapshot.data ?? [];

            if (settlements.isEmpty) {
              return _empty(
                'Belum ada riwayat pencairan dana.',
              );
            }

            return Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,

              children: [
                Text(
                  '${settlements.length} pencairan',

                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),

                const SizedBox(height: 16),

                for (final settlement
                    in settlements) ...[
                  _settlementItem(settlement),

                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  // =====================================
  // RESPONSIVE TWO COLUMN
  // =====================================

  Widget _responsivePair(
    Widget first,
    Widget second,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 850) {
          return Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Expanded(child: first),

              const SizedBox(width: 16),

              Expanded(child: second),
            ],
          );
        }

        return Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            first,

            const SizedBox(height: 16),

            second,
          ],
        );
      },
    );
  }

  // =====================================
  // FINANCE CONTENT
  // =====================================

  Widget _financeContent(
    Map<String, dynamic> report,
  ) {
    final summary = _map(report['summary']);

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [
        _salesHero(report),

        const SizedBox(height: 26),

        const Text(
          'Ringkasan Keuangan',

          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),

        const SizedBox(height: 16),

        _statistics(summary),

        const SizedBox(height: 20),

        _responsivePair(
          _orderSummary(summary),
          _profitSection(summary),
        ),

        const SizedBox(height: 16),

        _salesChart(report),

        const SizedBox(height: 16),

        _responsivePair(
          _paymentMethods(summary),
          _paymentChannels(report),
        ),

        const SizedBox(height: 16),

        _topProducts(report),

        const SizedBox(height: 16),

        _settlementSummary(summary),
      ],
    );
  }

  // =====================================
  // FINANCE ERROR
  // =====================================

  Widget _errorState(String message) {
    return _section(
      title: 'Gagal Memuat Keuangan',

      icon: Icons.cloud_off_outlined,

      children: [
        Text(
          message.replaceFirst('Exception: ', ''),

          style: const TextStyle(
            color: AppColors.textSecondary,
          ),
        ),

        const SizedBox(height: 18),

        SizedBox(
          width: double.infinity,

          child: ElevatedButton.icon(
            onPressed: _refresh,

            icon: const Icon(
              Icons.refresh_rounded,
            ),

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

        foregroundColor:
            AppColors.textPrimary,

        title: const Text('Keuangan Stand'),

        actions: [
          IconButton(
            tooltip: 'Perbarui Laporan',

            onPressed: _refresh,

            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _refresh,

        child: ListView(
          physics:
              const AlwaysScrollableScrollPhysics(),

          padding: const EdgeInsets.all(16),

          children: [
            Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(
                  maxWidth: 1200,
                ),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,

                  children: [
                    const Text(
                      'Laporan Keuangan',

                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Pantau penjualan, keuntungan, '
                      'dan pencairan dana stand kamu.',

                      style: TextStyle(
                        color:
                            AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 22),

                    _periodSelector(),

                    const SizedBox(height: 20),

                    FutureBuilder<
                        Map<String, dynamic>>(
                      future: _financeFuture,

                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(60),

                            child: Center(
                              child:
                                  CircularProgressIndicator(),
                            ),
                          );
                        }

                        if (snapshot.hasError) {
                          return _errorState(
                            snapshot.error.toString(),
                          );
                        }

                        final report = snapshot.data;

                        if (report == null) {
                          return _errorState(
                            'Laporan belum tersedia.',
                          );
                        }

                        return _financeContent(report);
                      },
                    ),

                    const SizedBox(height: 16),

                    _settlementHistory(),

                    const SizedBox(height: 30),

                    const Text(
                      'Kantin Untag • Merchant Center',

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textDisabled,
                      ),
                    ),

                    const SizedBox(height: 20),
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
