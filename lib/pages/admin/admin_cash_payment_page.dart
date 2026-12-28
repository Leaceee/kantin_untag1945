import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

// =====================================
// HELPER DATA KASIR
// =====================================

class CashierData {
  static String text(dynamic value, [String fallback = '-']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  static int? amount(dynamic value) {
    final number = num.tryParse(value?.toString() ?? '');

    if (number == null ||
        !number.isFinite ||
        number < 0 ||
        number > 9999999999 ||
        number != number.round()) {
      return null;
    }

    return number.toInt();
  }

  static int? orderId(Map<String, dynamic> payment) {
    final id = int.tryParse(payment['order_id']?.toString() ?? '');

    return id != null && id > 0 ? id : null;
  }

  static String money(int? value) {
    if (value == null) return '-';

    final formatted = value.abs().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );

    return '${value < 0 ? '-' : ''}Rp$formatted';
  }
}

// =====================================
// HALAMAN PEMBAYARAN TUNAI
// =====================================

class AdminCashPaymentPage extends StatefulWidget {
  final ApiService api;
  final Map<String, dynamic> payment;

  const AdminCashPaymentPage({
    super.key,
    required this.api,
    required this.payment,
  });

  @override
  State<AdminCashPaymentPage> createState() => _AdminCashPaymentPageState();
}

class _AdminCashPaymentPageState extends State<AdminCashPaymentPage> {
  final _formKey = GlobalKey<FormState>();

  final _cashController = TextEditingController();

  Map<String, dynamic>? _receipt;

  bool _loading = false;
  bool _attempted = false;
  bool _cashMismatch = false;

  String? _error;

  int? get _total => CashierData.amount(widget.payment['amount']);

  int? get _cash => CashierData.amount(_cashController.text);

  int? get _orderId => CashierData.orderId(widget.payment);

  bool get _isPaid => _receipt != null;

  bool get _valid {
    final total = _total;
    final cash = _cash;

    return total != null &&
        total > 0 &&
        cash != null &&
        cash >= total &&
        _orderId != null &&
        widget.payment['status']?.toString() == 'pending';
  }

  int get _change {
    if (!_valid) return 0;

    return _cash! - _total!;
  }

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  // =====================================
  // SNACKBAR
  // =====================================

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  // =====================================
  // QUICK CASH INPUT
  // =====================================

  void _setCash(int amount) {
    if (_loading || _attempted || _isPaid) return;

    setState(() {
      _cashController.text = amount.toString();
      _error = null;
    });
  }

  List<int> _suggestedCash() {
    final total = _total;

    if (total == null || total <= 0) return [];

    final amounts = <int>{
      for (final value in [5000, 10000, 20000, 50000, 100000])
        if (value > total) value,
    };

    final sorted = amounts.toList()..sort();

    return sorted.take(3).toList();
  }

  // =====================================
  // COPY PAYMENT CODE
  // =====================================

  Future<void> _copyCode() async {
    final code = CashierData.text(widget.payment['payment_code'], '');

    if (code.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: code));

    _message('Kode pembayaran berhasil disalin.');
  }

  // =====================================
  // REUSABLE INFORMATION ROW
  // =====================================

  Widget _infoRow(
    String title,
    String value, {
    Color color = AppColors.textPrimary,
    bool emphasized = false,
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
                fontSize: emphasized ? 18 : 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // CONFIRMATION DIALOG
  // =====================================

  Future<bool> _confirmDialog(int total, int cash) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.payments_outlined,
                  color: AppColors.primary,
                  size: 36,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _attempted
                    ? 'Periksa Ulang Pembayaran'
                    : 'Konfirmasi Pembayaran?',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _attempted
                      ? 'Gunakan nominal transaksi yang sama. '
                            'Jangan menerima uang untuk kedua kalinya.'
                      : 'Pastikan uang tunai benar-benar '
                            'sudah diterima dari mahasiswa.',
                  textAlign: TextAlign.center,
                ),

                const Divider(height: 30),

                _infoRow(
                  'Kode Pembayaran',
                  CashierData.text(widget.payment['payment_code']),
                ),

                _infoRow('Total Tagihan', CashierData.money(total)),

                _infoRow('Uang Diterima', CashierData.money(cash)),

                const Divider(),

                _infoRow(
                  'Kembalian',
                  CashierData.money(cash - total),
                  color: AppColors.successDark,
                  emphasized: true,
                ),
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            OutlinedButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Konfirmasi'),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // =====================================
  // VALIDASI RESPONS PEMBAYARAN
  // =====================================

  Map<String, dynamic> _validateReceipt(
    dynamic result,
    int orderId,
    int total,
  ) {
    if (result is! Map) {
      throw const FormatException('Respons pembayaran tidak valid.');
    }

    dynamic source = result;

    if (result['payment'] is Map) {
      source = result['payment'];
    } else if (result['data'] is Map) {
      source = result['data'];
    }

    final receipt = Map<String, dynamic>.from(source);

    final received = CashierData.amount(receipt['cash_received']);

    final change = CashierData.amount(receipt['change_amount']);

    if (CashierData.orderId(receipt) != orderId ||
        receipt['status']?.toString() != 'paid' ||
        receipt['payment_method']?.toString() != 'cash' ||
        receipt['payment_code']?.toString() !=
            widget.payment['payment_code']?.toString() ||
        CashierData.amount(receipt['amount']) != total ||
        received == null ||
        change == null ||
        received < total ||
        received - total != change) {
      throw const FormatException(
        'Status atau nominal pembayaran belum '
        'berhasil diverifikasi.',
      );
    }

    return receipt;
  }

  // =====================================
  // KONFIRMASI PEMBAYARAN TUNAI
  // =====================================

  Future<void> _confirmPayment() async {
    if (_loading || _isPaid) return;

    if (_formKey.currentState?.validate() != true || !_valid) {
      _message('Periksa kembali nominal pembayaran.');
      return;
    }

    final orderId = _orderId!;
    final total = _total!;
    final cash = _cash!;

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final confirmed = await _confirmDialog(total, cash);

      if (!mounted || !confirmed) return;

      setState(() {
        _attempted = true;
      });

      // Endpoint sesuai dengan payments.php.
      // Status paid dan kembalian ditentukan backend.

      final result = await widget.api.request(
        'admin_confirm_cash',
        data: {'order_id': orderId, 'cash_received': cash},
      );

      final receipt = _validateReceipt(result, orderId, total);

      if (!mounted) return;

      setState(() {
        _receipt = receipt;

        _cashMismatch = CashierData.amount(receipt['cash_received']) != cash;

        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });

      _message(
        'Pembayaran belum berhasil dipastikan. '
        'Jangan menerima uang dua kali.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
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
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          ...children,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 12, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // TOTAL TAGIHAN HERO
  // =====================================

  Widget _paymentHero() {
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
            right: -60,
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
                        'Total Tagihan',
                        style: TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ),
                    Icon(
                      Icons.payments_outlined,
                      color: Colors.white,
                      size: 30,
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CashierData.money(_total),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Text(
                    'Pembayaran Tunai',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                const Divider(height: 36, color: Colors.white24),

                const Text(
                  'Kode Pembayaran',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),

                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        CashierData.text(widget.payment['payment_code']),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Salin Kode',
                      onPressed: _copyCode,
                      icon: const Icon(Icons.copy_rounded, color: Colors.white),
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
  // INFORMASI MAHASISWA
  // =====================================

  Widget _customerInformation() {
    return _section(
      title: 'Informasi Pemesan',
      icon: Icons.person_outline_rounded,
      children: [
        Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.person_rounded,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    CashierData.text(widget.payment['customer_name']),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'NBI: ${CashierData.text(widget.payment['nim'])}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const Divider(height: 30),

        _infoRow('Kode Pesanan', CashierData.text(widget.payment['code'])),

        _infoRow(
          'Tanggal Pesanan',
          CashierData.text(widget.payment['created_at']),
        ),

        _infoRow('Metode Pembayaran', 'Tunai'),
      ],
    );
  }

  // =====================================
  // QUICK AMOUNT BUTTON
  // =====================================

  Widget _quickAmount(String label, int value) {
    final selected = _cash == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surface,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.primary,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      side: const BorderSide(color: AppColors.primary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: _loading || _attempted ? null : (_) => _setCash(value),
    );
  }

  // =====================================
  // UANG KEMBALIAN
  // =====================================

  Widget _changeCard() {
    final total = _total;
    final cash = _cash;

    final hasCash = _cashController.text.isNotEmpty && cash != null;

    final sufficient = total != null && hasCash && cash >= total;

    final shortage = total != null && hasCash && cash < total;

    final color = sufficient
        ? AppColors.successDark
        : shortage
        ? AppColors.error
        : AppColors.textSecondary;

    final background = sufficient
        ? AppColors.successLight
        : shortage
        ? AppColors.errorLight
        : AppColors.background;

    final value = sufficient
        ? _change
        : shortage
        ? total - cash
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                sufficient
                    ? Icons.check_circle_outline_rounded
                    : Icons.calculate_outlined,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  shortage ? 'Kekurangan Pembayaran' : 'Uang Kembalian',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              CashierData.money(value),
              style: TextStyle(
                color: color,
                fontSize: 34,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            sufficient
                ? 'Estimasi kembalian sebelum konfirmasi.'
                : shortage
                ? 'Uang yang diterima masih kurang.'
                : 'Masukkan nominal uang diterima.',
            style: TextStyle(color: color, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  // =====================================
  // INPUT PEMBAYARAN
  // =====================================

  Widget _cashSection() {
    return _section(
      title: 'Pembayaran Tunai',
      icon: Icons.account_balance_wallet_outlined,
      children: [
        const Text(
          'Nominal Uang Diterima',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),

        const SizedBox(height: 10),

        TextFormField(
          controller: _cashController,
          enabled: !_loading && !_attempted,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          onChanged: (_) {
            setState(() {
              _error = null;
            });
          },
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(
            prefixText: 'Rp ',
            hintText: '0',
            prefixIcon: Icon(Icons.payments_outlined),
          ),
          validator: (value) {
            final cash = CashierData.amount(value);
            final total = _total;

            if (cash == null || cash <= 0) {
              return 'Masukkan nominal uang yang valid.';
            }

            if (total == null || total <= 0) {
              return 'Nominal tagihan tidak valid.';
            }

            if (cash < total) {
              return 'Uang pembayaran masih kurang.';
            }

            return null;
          },
        ),

        const SizedBox(height: 18),

        const Text(
          'Pilihan Nominal Cepat',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 10),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_total != null && _total! > 0)
              _quickAmount('Uang Pas', _total!),

            for (final value in _suggestedCash())
              _quickAmount(CashierData.money(value), value),
          ],
        ),

        const SizedBox(height: 22),

        _changeCard(),

        const SizedBox(height: 18),

        _notice(
          message: _attempted
              ? 'Nominal dikunci karena konfirmasi sudah '
                    'pernah dikirim. Jika hasil belum pasti, '
                    'periksa ulang dengan nominal yang sama. '
                    'Jangan menerima uang lagi.'
              : 'Periksa uang yang diterima sebelum '
                    'melakukan konfirmasi pembayaran.',
          color: _attempted ? AppColors.warningDark : AppColors.infoDark,
          background: _attempted ? AppColors.warningLight : AppColors.infoLight,
        ),
      ],
    );
  }

  // =====================================
  // PAYMENT FORM
  // =====================================

  Widget _paymentForm() {
    return Form(
      key: _formKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 800;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _paymentHero(),

              const SizedBox(height: 20),

              if (desktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _customerInformation()),

                    const SizedBox(width: 18),

                    Expanded(child: _cashSection()),
                  ],
                )
              else ...[
                _customerInformation(),

                const SizedBox(height: 18),

                _cashSection(),
              ],

              if (_error != null) ...[
                const SizedBox(height: 18),

                _notice(
                  message: _error!,
                  color: AppColors.error,
                  background: AppColors.errorLight,
                  icon: Icons.error_outline_rounded,
                ),
              ],

              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  // =====================================
  // PAYMENT SUCCESS
  // =====================================

  Widget _successPage(Map<String, dynamic> receipt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: const BoxDecoration(
                  color: AppColors.successLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.successDark,
                  size: 64,
                ),
              ),

              const SizedBox(height: 22),

              const Text(
                'Pembayaran Lunas',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),

              const SizedBox(height: 10),

              Text(
                _cashMismatch
                    ? 'Pembayaran sudah tercatat pada server. '
                          'Nominal penerimaan sebelumnya berbeda.'
                    : 'Pembayaran telah terverifikasi dan '
                          'pesanan diteruskan ke stand terkait.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 22),

              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  CashierData.money(CashierData.amount(receipt['amount'])),
                  style: const TextStyle(
                    color: AppColors.successDark,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_cashMismatch) ...[
          const SizedBox(height: 18),

          _notice(
            message:
                'Transaksi kemungkinan sudah dikonfirmasi '
                'sebelumnya. Jangan menerima uang atau '
                'memberikan kembalian lagi sebelum '
                'mencocokkan catatan kasir.',
            color: AppColors.warningDark,
            background: AppColors.warningLight,
            icon: Icons.warning_amber_rounded,
          ),
        ],

        const SizedBox(height: 18),

        _section(
          title: 'Bukti Pembayaran',
          icon: Icons.receipt_long_outlined,
          children: [
            _infoRow(
              'Kode Pembayaran',
              CashierData.text(receipt['payment_code']),
            ),

            _infoRow('Kode Pesanan', CashierData.text(widget.payment['code'])),

            _infoRow(
              'Nama Pemesan',
              CashierData.text(widget.payment['customer_name']),
            ),

            _infoRow('Metode', 'Tunai'),

            _infoRow('Waktu Pembayaran', CashierData.text(receipt['paid_at'])),

            const Divider(height: 30),

            _infoRow(
              'Total Tagihan',
              CashierData.money(CashierData.amount(receipt['amount'])),
            ),

            _infoRow(
              'Uang Diterima',
              CashierData.money(CashierData.amount(receipt['cash_received'])),
            ),

            _infoRow(
              'Kembalian Tercatat',
              CashierData.money(CashierData.amount(receipt['change_amount'])),
              color: AppColors.successDark,
              emphasized: true,
            ),
          ],
        ),

        const SizedBox(height: 18),

        if (!_cashMismatch)
          _notice(
            message:
                'Pembayaran telah tercatat lunas. '
                'Pastikan kembalian diberikan dengan benar.',
            color: AppColors.successDark,
            background: AppColors.successLight,
            icon: Icons.verified_outlined,
          ),

        const SizedBox(height: 24),
      ],
    );
  }

  // =====================================
  // BOTTOM ACTION
  // =====================================

  Widget _bottomAction() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _loading
                      ? null
                      : _isPaid
                      ? () => Navigator.pop(context, true)
                      : _valid
                      ? _confirmPayment
                      : null,
                  icon: _loading
                      ? const SizedBox(
                          width: 21,
                          height: 21,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _isPaid
                              ? Icons.arrow_back_rounded
                              : _attempted
                              ? Icons.refresh_rounded
                              : Icons.check_circle_outline,
                        ),
                  label: Text(
                    _loading
                        ? 'Memproses Pembayaran...'
                        : _isPaid
                        ? 'Kembali ke Kasir'
                        : _attempted
                        ? 'Periksa Ulang Pembayaran'
                        : 'Konfirmasi Pembayaran',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    final receipt = _receipt;

    return PopScope(
      canPop: !_loading,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          automaticallyImplyLeading: !_loading,
          title: Text(_isPaid ? 'Pembayaran Lunas' : 'Pembayaran Tunai'),
        ),

        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: receipt == null ? _paymentForm() : _successPage(receipt),
              ),
            ),
          ],
        ),

        bottomNavigationBar: _bottomAction(),
      ),
    );
  }
}
