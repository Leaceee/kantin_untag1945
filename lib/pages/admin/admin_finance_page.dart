
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

class AdminFinancePage extends StatefulWidget {
  final ApiService api;

  const AdminFinancePage({
    super.key,
    required this.api,
  });

  @override
  State<AdminFinancePage> createState() =>
      _AdminFinancePageState();
}

class _AdminFinancePageState extends State<AdminFinancePage> {
  String _period = 'today';
  String _historyFilter = 'all';
  int _selectedTab = 0;

  bool _busy = false;

  final _searchController = TextEditingController();

  late Future<Map<String, dynamic>> _future;

  static const _periods = {
    'today': 'Hari Ini',
    'week': 'Minggu Ini',
    'month': 'Bulan Ini',
  };

  @override
  void initState() {
    super.initState();
    _future = _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =====================================
  // HELPER DATA
  // =====================================

  Map<String, dynamic> _map(dynamic value) {
    return Map<String, dynamic>.from(value as Map);
  }

  List<Map<String, dynamic>> _rows(dynamic value) {
    return (value as List).map(_map).toList();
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

    final formatted = number.abs().round().toString()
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

  // =====================================
  // LOAD DATA
  // =====================================

  Future<Map<String, dynamic>> _loadData() async {
    final period = _period;

    final results = await Future.wait([
      widget.api.request(
        'admin_get_finance',
        data: {'period': period},
      ),
      widget.api.request('admin_get_settlements'),
    ]);

    final report = _map(results[0]);

    if (report['summary'] is! Map ||
        report['stands'] is! List ||
        report['daily_sales'] is! List ||
        report['payment_channels'] is! List ||
        report['top_products'] is! List) {
      throw const FormatException(
        'Format laporan keuangan tidak sesuai.',
      );
    }

    return {
      'report': report,
      'settlements': _rows(results[1]),
    };
  }

  Future<void> _refresh() async {
    if (!mounted || _busy) return;
    await _reload();
  }

  Future<void> _reload() async {
    if (!mounted) return;

    final future = _loadData();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error
              ? AppColors.error
              : AppColors.successDark,
        ),
      );
  }

  // =====================================
  // BUAT PENCAIRAN
  // =====================================

  Future<void> _createSettlement(
    Map<String, dynamic> stand,
    Map<String, dynamic> report,
  ) async {
    if (_busy) return;

    final finance = _map(stand['finance']);
    final available = _number(finance['available_settlement']);
    final standId = int.tryParse(_text(stand['id'], ''));

    if (available == null ||
        available <= 0 ||
        standId == null ||
        standId <= 0) {
      return;
    }

    final period = _period;

    setState(() => _busy = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Buat Pencairan'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _text(stand['name']),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${report['start_date']} — '
                    '${report['end_date']}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Estimasi dana siap dicairkan'),
                  const SizedBox(height: 8),
                  Text(
                    _rupiah(available),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 29,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _notice(
                    'Nominal akhir dihitung ulang oleh server. '
                    'Pencairan berstatus pending sampai '
                    'dana benar-benar diserahkan.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, true),
                child: const Text('Buat Pencairan'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) return;

      final result = _map(
        await widget.api.request(
          'admin_create_settlement',
          data: {
            'stand_id': standId,
            'period': period,
          },
        ),
      );

      if (result['status'] != 'pending' ||
          int.tryParse(_text(result['stand_id'])) != standId ||
          _number(result['net_amount']) == null) {
        throw Exception(
          'Pencairan belum berhasil diverifikasi.',
        );
      }

      if (!mounted) return;

      setState(() {
        _selectedTab = 2;
        _historyFilter = 'pending';
        _searchController.clear();
      });

      _message(
        'Pencairan ${_rupiah(result['net_amount'])} '
        'berhasil dibuat.',
      );
    } catch (e) {
      _message(
        '${e.toString().replaceFirst('Exception: ', '')} '
        'Periksa riwayat sebelum mencoba kembali.',
        error: true,
      );
    } finally {
      if (mounted) {
        await _reload();

        if (mounted) {
          setState(() => _busy = false);
        }
      }
    }
  }

  // =====================================
  // KONFIRMASI PENYERAHAN DANA
  // =====================================

  Future<void> _confirmSettlement(
    Map<String, dynamic> settlement,
  ) async {
    if (_busy || settlement['status'] != 'pending') {
      return;
    }

    final settlementId = int.tryParse(
      _text(settlement['id'], ''),
    );

    final amount = _number(settlement['net_amount']);

    if (settlementId == null ||
        settlementId <= 0 ||
        amount == null ||
        amount <= 0) {
      return;
    }

    String method = 'cash';
    String note = '';
    bool received = false;

    setState(() => _busy = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, dialogSetState) {
              return AlertDialog(
                title: const Text('Konfirmasi Penyerahan'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _text(settlement['stand_name']),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _rupiah(amount),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 29,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        _text(settlement['settlement_code']),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text('Metode Penyerahan'),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: method,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'cash',
                            child: Text('Tunai'),
                          ),
                          DropdownMenuItem(
                            value: 'bank_transfer',
                            child: Text('Transfer Bank'),
                          ),
                        ],
                        onChanged: (value) {
                          dialogSetState(() {
                            method = value ?? 'cash';
                          });
                        },
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        maxLines: 3,
                        maxLength: 1000,
                        onChanged: (value) => note = value,
                        decoration: const InputDecoration(
                          labelText: 'Catatan (Opsional)',
                          hintText: 'Referensi atau bukti transfer',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _notice(
                        'Konfirmasi hanya mencatat penyerahan '
                        'dana. Sistem tidak melakukan transfer bank.',
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity:
                            ListTileControlAffinity.leading,
                        activeColor: AppColors.primary,
                        value: received,
                        title: const Text(
                          'Dana sudah benar-benar diserahkan '
                          'kepada penjual.',
                          style: TextStyle(fontSize: 13),
                        ),
                        onChanged: (value) {
                          dialogSetState(() {
                            received = value ?? false;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () =>
                        Navigator.pop(dialogContext, false),
                    child: const Text('Batal'),
                  ),
                  ElevatedButton(
                    onPressed: received
                        ? () => Navigator.pop(dialogContext, true)
                        : null,
                    child: const Text('Konfirmasi'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!mounted || confirmed != true) return;

      final result = _map(
        await widget.api.request(
          'admin_confirm_settlement',
          data: {
            'settlement_id': settlementId,
            'payment_method': method,
            'note': note.trim(),
          },
        ),
      );

      if (result['status'] != 'paid' ||
          int.tryParse(_text(result['id'])) != settlementId) {
        throw Exception(
          'Status penyerahan belum terkonfirmasi.',
        );
      }

      if (!mounted) return;

      setState(() {
        _historyFilter = 'all';
      });

      _message('Status penyerahan dana tercatat lunas.');
    } catch (e) {
      _message(
        '${e.toString().replaceFirst('Exception: ', '')} '
        'Periksa riwayat sebelum mengulang konfirmasi.',
        error: true,
      );
    } finally {
      if (mounted) {
        await _reload();

        if (mounted) {
          setState(() => _busy = false);
        }
      }
    }
  }

  // =====================================
  // REUSABLE COMPONENTS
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
                    fontSize: 18,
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
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }

  Widget _detailRow(
    String title,
    String value, {
    Color color = AppColors.textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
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

  Widget _notice(
    String message, {
    Color color = AppColors.warningDark,
    Color background = AppColors.warningLight,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: color),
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
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 52,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // FILTER TAB
  // =====================================

  Widget _tabs() {
    const labels = ['Laporan', 'Per Stand', 'Riwayat'];

    const icons = [
      Icons.analytics_outlined,
      Icons.storefront_outlined,
      Icons.history_rounded,
    ];

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Material(
                color: _selectedTab == i
                    ? AppColors.primary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _busy
                      ? null
                      : () {
                          setState(() {
                            _selectedTab = i;
                            _searchController.clear();
                          });
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 3,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          icons[i],
                          size: 21,
                          color: _selectedTab == i
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          labels[i],
                          style: TextStyle(
                            color: _selectedTab == i
                                ? Colors.white
                                : AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _periodSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in _periods.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: _period == entry.key,
            showCheckmark: false,
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            labelStyle: TextStyle(
              fontSize: 12,
              color: _period == entry.key
                  ? Colors.white
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            side: BorderSide(
              color: _period == entry.key
                  ? AppColors.primary
                  : AppColors.border,
            ),
            onSelected: _busy
                ? null
                : (_) {
                    if (_period == entry.key) return;

                    setState(() {
                      _period = entry.key;
                      _future = _loadData();
                    });
                  },
          ),
      ],
    );
  }

  // =====================================
  // TOTAL OMZET
  // =====================================

  Widget _summary(Map<String, dynamic> report) {
    final summary = _map(report['summary']);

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Total Omzet Kantin',
                  style: TextStyle(
                    color: Colors.white70,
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
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _rupiah(summary['gross_sales']),
              style: const TextStyle(
                fontSize: 36,
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${report['start_date']} — ${report['end_date']}',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
            ),
          ),
          const Divider(height: 36, color: Colors.white24),
          Row(
            children: [
              Expanded(
                child: _heroMetric(
                  'Tunai',
                  summary['cash_sales'],
                  Icons.payments_outlined,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _heroMetric(
                  'Online',
                  summary['online_sales'],
                  Icons.qr_code_rounded,
                ),
              ),
            ],
          ),
          const Divider(height: 36, color: Colors.white24),
          _heroMetric(
            'Dana Belum Diserahkan',
            summary['outstanding_amount'],
            Icons.schedule_rounded,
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white70, size: 22),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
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
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  // =====================================
  // RESPONSIVE GRID
  // =====================================

  Widget _grid(
    List<Widget> children, {
    bool statistics = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = statistics
            ? constraints.maxWidth >= 800
                ? 4
                : constraints.maxWidth >= 280
                    ? 2
                    : 1
            : constraints.maxWidth >= 800
                ? 2
                : 1;

        final width =
            (constraints.maxWidth - (columns - 1) * 12) /
                columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final child in children)
              SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }

  Widget _statCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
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
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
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
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statistics(Map<String, dynamic> summary) {
    return _grid(
      [
        _statCard(
          'Pesanan Stand',
          _text(summary['total_orders']),
          Icons.receipt_long_outlined,
          AppColors.primary,
        ),
        _statCard(
          'Dana Diserahkan',
          _rupiah(summary['received_amount']),
          Icons.check_circle_outline,
          AppColors.successDark,
        ),
        _statCard(
          'Siap Dicairkan',
          _rupiah(summary['available_settlement']),
          Icons.account_balance_wallet_outlined,
          AppColors.warningDark,
        ),
        _statCard(
          'Menunggu Penyerahan',
          _rupiah(summary['pending_settlement']),
          Icons.schedule_rounded,
          AppColors.infoDark,
        ),
      ],
      statistics: true,
    );
  }

  // =====================================
  // ANALISIS KEUNTUNGAN
  // =====================================

  Widget _profitSection(Map<String, dynamic> summary) {
    final sales = _number(summary['gross_sales']);
    final profit = _number(summary['gross_profit']);
    final missingCost = _number(summary['orders_missing_cost']);

    final complete = missingCost == 0 && profit != null;

    final margin = complete && sales != null && sales > 0
        ? profit / sales * 100
        : null;

    return _section(
      title: 'Analisis Keuntungan Stand',
      icon: Icons.trending_up_rounded,
      children: [
        _detailRow(
          'Total Omzet',
          _rupiah(sales),
        ),
        _detailRow(
          'Modal Tercatat',
          _rupiah(summary['recorded_cost']),
        ),
        _detailRow(
          'Pesanan Tanpa Modal Lengkap',
          _text(missingCost),
        ),
        const Divider(),
        _detailRow(
          'Total Laba Kotor Stand',
          complete ? _rupiah(profit) : '-',
          color: profit != null && profit < 0
              ? AppColors.error
              : AppColors.successDark,
        ),
        _detailRow(
          'Margin Laba Kotor',
          margin == null
              ? '-'
              : '${margin.toStringAsFixed(2)}%',
        ),
        const SizedBox(height: 12),
        _notice(
          complete
              ? 'Laba kotor merupakan gabungan laba stand, '
                  'bukan pendapatan Admin. Belum dikurangi '
                  'biaya operasional.'
              : 'Data harga modal belum lengkap. '
                  'Laba kotor belum dapat dipastikan.',
          color: complete
              ? AppColors.infoDark
              : AppColors.warningDark,
          background: complete
              ? AppColors.infoLight
              : AppColors.warningLight,
        ),
      ],
    );
  }

  // =====================================
  // GRAFIK PENJUALAN
  // =====================================

  List<Map<String, dynamic>> _dailyRows(
    Map<String, dynamic> report,
  ) {
    final source = _rows(report['daily_sales']);
    final sales = <String, double>{};

    for (final row in source) {
      final date = DateTime.tryParse(_text(row['date'], ''));
      final amount = _number(row['total_sales']);

      if (date == null || amount == null || amount < 0) {
        throw const FormatException(
          'Data penjualan harian tidak valid.',
        );
      }

      final key = _dateKey(date);
      sales[key] = (sales[key] ?? 0) + amount.toDouble();
    }

    final start = DateTime.tryParse(
      _text(report['start_date'], ''),
    );

    final end = DateTime.tryParse(
      _text(report['end_date'], ''),
    );

    if (start != null && end != null) {
      final first = DateTime.utc(
        start.year, start.month, start.day,
      );

      final last = DateTime.utc(
        end.year, end.month, end.day,
      );

      final days = last.difference(first).inDays + 1;

      if (days > 0 && days <= 31) {
        return List.generate(days, (index) {
          final date = first.add(Duration(days: index));
          final key = _dateKey(date);

          return {
            'date': key,
            'total_sales': sales[key] ?? 0.0,
          };
        });
      }
    }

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

  Widget _salesChart(Map<String, dynamic> report) {
    final List<Map<String, dynamic>> rows;

    try {
      rows = _dailyRows(report);
    } catch (_) {
      return _section(
        title: 'Grafik Penjualan',
        icon: Icons.bar_chart_rounded,
        children: [
          _empty('Format data grafik tidak sesuai.'),
        ],
      );
    }

    if (rows.isEmpty) {
      return _section(
        title: 'Grafik Penjualan',
        icon: Icons.bar_chart_rounded,
        children: [
          _empty('Belum ada penjualan.'),
        ],
      );
    }

    final values = rows.map((row) {
      return (row['total_sales'] as num).toDouble();
    }).toList();

    double highest = 0;

    for (final value in values) {
      if (value > highest) highest = value;
    }

    final interval = highest == 0
        ? 1000.0
        : (highest / 3000).ceil() * 1000.0;

    final maxY = interval * 3;

    const height = 170.0;
    const axisWidth = 48.0;

    return _section(
      title: 'Grafik Penjualan',
      icon: Icons.bar_chart_rounded,
      subtitle: 'Omzet berdasarkan tanggal pembayaran.',
      children: [
        if (highest == 0) ...[
          const Text('Belum ada penjualan pada periode ini.'),
          const SizedBox(height: 16),
        ],

        LayoutBuilder(
          builder: (context, constraints) {
            final minimumWidth =
                axisWidth + rows.length * 42.0;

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
                      height: height,
                      child: Row(
                        children: [
                          SizedBox(
                            width: axisWidth,
                            child: Column(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                for (int i = 3; i >= 0; i--)
                                  Text(
                                    _axisLabel(interval * i),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textSecondary,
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
                                      for (int i = 0;
                                          i < rows.length;
                                          i++)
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
                                                  height: values[i] /
                                                      maxY * height,
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: AppColors.primary,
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
                    Row(
                      children: [
                        const SizedBox(width: axisWidth),
                        for (final row in rows)
                          Expanded(
                            child: Text(
                              _shortDate(row['date']),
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
        const Divider(height: 32),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text(
            'Detail Penjualan Harian',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          children: [
            for (final row in rows)
              _detailRow(
                _text(row['date']),
                _rupiah(row['total_sales']),
              ),
          ],
        ),
      ],
    );
  }

  // =====================================
  // METODE PEMBAYARAN
  // =====================================

  String _channelLabel(dynamic value) {
    const labels = {
      'cash': 'Tunai',
      'qris': 'QRIS',
      'midtrans': 'Midtrans',
      'gopay': 'GoPay',
      'shopeepay': 'ShopeePay',
      'bank_transfer': 'Virtual Account',
      'credit_card': 'Kartu Kredit',
    };

    return labels[_text(value).toLowerCase()] ?? _text(value);
  }

  Widget _paymentSection(Map<String, dynamic> report) {
    final summary = _map(report['summary']);

    final cash = _number(summary['cash_sales']);
    final online = _number(summary['online_sales']);

    final total = (cash ?? 0) + (online ?? 0);

    final valid = cash != null &&
        online != null &&
        cash >= 0 &&
        online >= 0 &&
        total > 0;

    final ratio = valid
        ? (cash / total).clamp(0.0, 1.0).toDouble()
        : 0.0;

    final channels = _rows(report['payment_channels']);

    return _section(
      title: 'Metode Pembayaran',
      icon: Icons.payments_outlined,
      children: [
        if (valid) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 12,
              color: AppColors.primary,
              backgroundColor: const Color(0xFFFCA5A5),
            ),
          ),
          const SizedBox(height: 16),
        ],
        _detailRow('Tunai', _rupiah(cash)),
        _detailRow('Online', _rupiah(online)),
        const Divider(height: 28),
        const Text(
          'Rincian Channel Pembayaran',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (channels.isEmpty)
          _empty('Belum ada pembayaran.'),
        for (final channel in channels)
          _detailRow(
            _channelLabel(channel['channel']),
            _rupiah(channel['total_sales']),
          ),
      ],
    );
  }

  // =====================================
  // PRODUK TERLARIS
  // =====================================

  Widget _topProducts(Map<String, dynamic> report) {
    final products = _rows(report['top_products']);
    final stands = _rows(report['stands']);

    final names = {
      for (final stand in stands)
        _text(stand['id']): _text(stand['name']),
    };

    return _section(
      title: 'Produk Terlaris',
      icon: Icons.local_fire_department_outlined,
      subtitle: 'Berdasarkan jumlah produk yang terjual.',
      children: [
        if (products.isEmpty)
          _empty('Belum ada produk terjual.'),
        for (int i = 0; i < products.length; i++) ...[
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _text(products[i]['product_name']),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      names[_text(products[i]['stand_id'])] ??
                          'Stand #${products[i]['stand_id']}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _rupiah(products[i]['total_sales']),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${_text(products[i]['total_sold'])} pcs',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (i < products.length - 1)
            const Divider(height: 28),
        ],
      ],
    );
  }

  // =====================================
  // RINGKASAN TRANSAKSI
  // =====================================

  Widget _transactions(Map<String, dynamic> summary) {
    return _section(
      title: 'Ringkasan Transaksi',
      icon: Icons.receipt_long_outlined,
      children: [
        _detailRow(
          'Total Pesanan Stand Lunas',
          _text(summary['total_orders']),
        ),
        _detailRow(
          'Pesanan Stand Selesai',
          _text(summary['completed_orders']),
          color: AppColors.successDark,
        ),
        _detailRow(
          'Pesanan Stand Belum Selesai',
          _text(summary['unfinished_orders']),
          color: AppColors.warningDark,
        ),
        _detailRow(
          'Produk Terjual',
          _text(summary['total_items']),
        ),
      ],
    );
  }

  // =====================================
  // SEARCH BAR
  // =====================================

  Widget _searchBar(String hint) {
    return TextField(
      controller: _searchController,
      enabled: !_busy,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: _busy
                    ? null
                    : () {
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
  // CARD PENDAPATAN STAND
  // =====================================

  Widget _standCard(
    Map<String, dynamic> stand,
    Map<String, dynamic> report,
  ) {
    final finance = _map(stand['finance']);

    final available = _number(finance['available_settlement']);
    final gross = _number(finance['gross_sales']);
    final received = _number(finance['received_amount']);

    final progress = gross != null &&
            gross > 0 &&
            received != null
        ? (received / gross).clamp(0.0, 1.0).toDouble()
        : null;

    return _section(
      title: _text(stand['name']),
      icon: Icons.storefront_outlined,
      subtitle: 'Stand ${_text(stand['stand_number'])}',
      children: [
        _detailRow(
          'Total Omzet',
          _rupiah(gross),
        ),
        _detailRow(
          'Penjualan Tunai',
          _rupiah(finance['cash_sales']),
        ),
        _detailRow(
          'Penjualan Online',
          _rupiah(finance['online_sales']),
        ),
        _detailRow(
          'Pesanan Selesai',
          _text(finance['completed_orders']),
        ),
        const Divider(height: 28),
        _detailRow(
          'Dana Sudah Diserahkan',
          _rupiah(received),
          color: AppColors.successDark,
        ),
        _detailRow(
          'Dana Belum Diserahkan',
          _rupiah(finance['outstanding_amount']),
          color: AppColors.warningDark,
        ),
        _detailRow(
          'Menunggu Penyerahan',
          _rupiah(finance['pending_settlement']),
          color: AppColors.infoDark,
        ),
        if (progress != null) ...[
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            color: AppColors.primary,
            backgroundColor: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(height: 8),
          Text(
            '${(progress * 100).toStringAsFixed(1)}% '
            'dana telah diserahkan',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Dana Siap Dicairkan',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _rupiah(available),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 27,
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
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _busy ||
                    available == null ||
                    available <= 0
                ? null
                : () => _createSettlement(stand, report),
            icon: const Icon(
              Icons.account_balance_wallet_outlined,
            ),
            label: const Text('Buat Pencairan'),
          ),
        ),
      ],
    );
  }

  // =====================================
  // STATUS SETTLEMENT
  // =====================================

  Widget _statusBadge(String status) {
    final paid = status == 'paid';
    final pending = status == 'pending';

    final color = paid
        ? AppColors.successDark
        : pending
            ? AppColors.warningDark
            : status == 'cancelled'
                ? AppColors.error
                : AppColors.textSecondary;

    final label = paid
        ? 'Sudah Diserahkan'
        : pending
            ? 'Menunggu Penyerahan'
            : status == 'cancelled'
                ? 'Dibatalkan'
                : status;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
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
  // CARD RIWAYAT SETTLEMENT
  // =====================================

  Widget _settlementCard(
    Map<String, dynamic> settlement,
  ) {
    final status = _text(settlement['status']);
    final paid = status == 'paid';
    final pending = status == 'pending';

    final method = settlement['payment_method'] == 'cash'
        ? 'Tunai'
        : settlement['payment_method'] == 'bank_transfer'
            ? 'Transfer Bank'
            : '-';

    return _section(
      title: _text(settlement['stand_name']),
      icon: Icons.receipt_long_outlined,
      subtitle: 'Stand ${_text(settlement['stand_number'])}',
      children: [
        _statusBadge(status),
        const SizedBox(height: 14),
        SelectableText(
          _text(settlement['settlement_code']),
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
        const Divider(height: 28),
        _detailRow(
          'Periode',
          '${settlement['period_start']} — '
          '${settlement['period_end']}',
        ),
        _detailRow(
          'Jumlah Pesanan',
          _text(settlement['total_orders']),
        ),
        _detailRow(
          'Total Penjualan',
          _rupiah(settlement['total_sales']),
        ),
        _detailRow(
          'Biaya Admin',
          _rupiah(settlement['admin_fee']),
        ),
        const Divider(height: 28),
        const Text(
          'Total Dana Pencairan',
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _rupiah(settlement['net_amount']),
            style: TextStyle(
              color: paid
                  ? AppColors.successDark
                  : AppColors.primary,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (paid) ...[
          const Divider(height: 28),
          _detailRow('Metode Penyerahan', method),
          _detailRow(
            'Waktu Penyerahan',
            _text(settlement['paid_at']),
          ),
          if (_text(settlement['note'], '').isNotEmpty)
            _detailRow(
              'Catatan',
              _text(settlement['note']),
            ),
        ],
        if (pending) ...[
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _busy
                  ? null
                  : () => _confirmSettlement(settlement),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Konfirmasi Penyerahan'),
            ),
          ),
        ],
      ],
    );
  }

  // =====================================
  // TAB LAPORAN
  // =====================================

  Widget _reportTab(Map<String, dynamic> report) {
    final summary = _map(report['summary']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _periodSelector(),
        const SizedBox(height: 20),
        _summary(report),
        const SizedBox(height: 24),
        const Text(
          'Ringkasan Keuangan',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _statistics(summary),
        const SizedBox(height: 18),
        _salesChart(report),
        const SizedBox(height: 18),
        _grid([
          _transactions(summary),
          _profitSection(summary),
          _paymentSection(report),
          _topProducts(report),
        ]),
      ],
    );
  }

  // =====================================
  // TAB PER STAND
  // =====================================

  Widget _standsTab(Map<String, dynamic> report) {
    final keyword =
        _searchController.text.trim().toLowerCase();

    final stands = _rows(report['stands']).where((stand) {
      final text =
          '${stand['name']} ${stand['stand_number']}'
              .toLowerCase();

      return text.contains(keyword);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _periodSelector(),
        const SizedBox(height: 20),
        _summary(report),
        const SizedBox(height: 20),
        _notice(
          'Hanya pesanan lunas, selesai, dan belum '
          'dialokasikan ke settlement yang dapat dicairkan. '
          'Gunakan periode pembayaran yang sesuai.',
          color: AppColors.infoDark,
          background: AppColors.infoLight,
        ),
        const SizedBox(height: 24),
        const Text(
          'Pendapatan Per Stand',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _searchBar('Cari nama atau nomor stand...'),
        const SizedBox(height: 16),
        Text(
          '${stands.length} stand',
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        if (stands.isEmpty)
          _empty('Stand tidak ditemukan.')
        else
          _grid([
            for (final stand in stands)
              _standCard(stand, report),
          ]),
      ],
    );
  }

  // =====================================
  // TAB RIWAYAT
  // =====================================

  Widget _historyTab(
    List<Map<String, dynamic>> settlements,
  ) {
    final keyword =
        _searchController.text.trim().toLowerCase();

    final filtered = settlements.where((settlement) {
      final matchesStatus = _historyFilter == 'all' ||
          settlement['status'] == _historyFilter;

      final text =
          '${settlement['stand_name']} '
          '${settlement['stand_number']} '
          '${settlement['settlement_code']}'
              .toLowerCase();

      return matchesStatus && text.contains(keyword);
    }).toList();

    const filters = {
      'all': 'Semua',
      'pending': 'Menunggu',
      'paid': 'Diserahkan',
      'cancelled': 'Dibatalkan',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Riwayat Pencairan',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '100 pencairan terbaru dari seluruh periode.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 20),
        _grid(
          [
            _statCard(
              'Riwayat Terbaru',
              '${settlements.length}',
              Icons.history_rounded,
              AppColors.primary,
            ),
            _statCard(
              'Menunggu Penyerahan',
              '${settlements.where(
                (item) => item['status'] == 'pending',
              ).length}',
              Icons.schedule_rounded,
              AppColors.warningDark,
            ),
          ],
          statistics: true,
        ),
        const SizedBox(height: 20),
        _searchBar('Cari stand atau kode settlement...'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in filters.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: _historyFilter == entry.key,
                selectedColor: AppColors.primary,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 12,
                  color: _historyFilter == entry.key
                      ? Colors.white
                      : AppColors.textSecondary,
                ),
                onSelected: _busy
                    ? null
                    : (_) {
                        setState(() {
                          _historyFilter = entry.key;
                        });
                      },
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          '${filtered.length} pencairan',
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _empty('Belum ada riwayat pencairan yang sesuai.')
        else
          _grid([
            for (final settlement in filtered)
              _settlementCard(settlement),
          ]),
      ],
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
            const SizedBox(height: 18),
            const Text(
              'Gagal Memuat Keuangan',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message.replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _busy ? null : _refresh,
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
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          title: const Text('Keuangan Admin'),
          actions: [
            IconButton(
              tooltip: 'Perbarui Laporan',
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16, 12, 16, 12,
              ),
              child: _tabs(),
            ),
            if (_busy)
              const LinearProgressIndicator(),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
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

                  final data = snapshot.data;

                  if (data == null) {
                    return _errorState(
                      'Data belum tersedia.',
                    );
                  }

                  final report = _map(data['report']);
                  final settlements = _rows(data['settlements']);

                  final Widget content;

                  switch (_selectedTab) {
                    case 1:
                      content = _standsTab(report);
                      break;

                    case 2:
                      content = _historyTab(settlements);
                      break;

                    default:
                      content = _reportTab(report);
                  }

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
                                content,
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
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
