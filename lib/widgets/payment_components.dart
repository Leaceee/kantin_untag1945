import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';

import 'checkout_components.dart';

// =====================================
// HELPER DATA PESANAN
// =====================================

class CustomerOrderView {
  static const navy = AppColors.textPrimary;
  static const yellow = AppColors.primary;
  static const background = AppColors.background;

  static Map<String, dynamic> map(dynamic value) {
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  static List<Map<String, dynamic>> rows(dynamic value) {
    return value is List ? value.whereType<Map>().map(map).toList() : [];
  }

  static List<Map<String, dynamic>> listFrom(dynamic value, List<String> keys) {
    if (value is List) return rows(value);

    if (value is Map) {
      for (final key in keys) {
        if (value[key] is List) {
          return rows(value[key]);
        }
      }

      if (value['data'] is Map) {
        return listFrom(value['data'], keys);
      }
    }

    throw const FormatException('Format daftar dari API tidak sesuai.');
  }

  static String text(dynamic value, [String fallback = '-']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  static int? id(dynamic value) {
    return int.tryParse(text(value));
  }

  static int? orderId(Map<String, dynamic> order) {
    return id(order['id'] ?? order['order_id']);
  }

  static num number(dynamic value) {
    final n = num.tryParse(text(value));

    return n != null && n.isFinite ? n : 0;
  }

  static String money(dynamic value) {
    final n = num.tryParse(text(value));

    if (n == null || !n.isFinite) return '-';

    return 'Rp${n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  }

  static String normalizeStatus(dynamic value) {
    final raw = text(value, '').toLowerCase();

    switch (raw) {
      case 'sudah dibayar':
      case 'lunas':
      case 'paid':
        return 'paid';

      case 'belum dibayar':
      case 'belum bayar':
      case 'menunggu pembayaran':
      case 'pending':
        return 'pending';

      case 'expired':
      case 'expire':
      case 'kedaluwarsa':
        return 'expired';

      case 'cancelled':
      case 'canceled':
      case 'dibatalkan':
        return 'cancelled';

      default:
        return raw;
    }
  }

  static String paymentStatus(Map<String, dynamic> order) {
    return normalizeStatus(
      map(order['payment'])['status'] ??
          order['payment_state'] ??
          order['payment_status_raw'] ??
          order['payment_status'],
    );
  }

  static String paymentMethod(Map<String, dynamic> order) {
    return text(
      map(order['payment'])['payment_method'] ?? order['payment_method'],
      '',
    ).toLowerCase();
  }

  static String methodLabel(Map<String, dynamic> order) {
    final method = paymentMethod(order);

    final channel = text(
      map(order['payment'])['payment_channel'] ?? order['payment_channel'],
      '',
    ).toLowerCase();

    const labels = {
      'cash': 'Tunai',
      'tunai': 'Tunai',
      'midtrans': 'Midtrans',
      'qris': 'QRIS',
      'gopay': 'GoPay',
      'shopeepay': 'ShopeePay',
      'dana': 'DANA',
      'bank_transfer': 'Virtual Account',
      'credit_card': 'Kartu Kredit',
    };

    return labels[channel] ?? labels[method] ?? text(method, 'Belum diketahui');
  }

  static String paymentLabel(Map<String, dynamic> order) {
    return PaymentStatusStyle.fromStatus(paymentStatus(order)).label;
  }

  static Color paymentColor(Map<String, dynamic> order) {
    return PaymentStatusStyle.fromStatus(paymentStatus(order)).color;
  }

  static dynamic total(Map<String, dynamic> order) {
    return map(order['payment'])['amount'] ?? order['total'];
  }

  static String group(Map<String, dynamic> order) {
    final payment = paymentStatus(order);

    final status = text(order['status'], '').toLowerCase();

    if (['expired', 'cancelled', 'failed', 'refunded'].contains(payment) ||
        ['dibatalkan', 'cancelled', 'canceled'].contains(status)) {
      return 'cancelled';
    }

    if (payment == 'paid' && ['selesai', 'completed'].contains(status)) {
      return 'done';
    }

    return 'active';
  }

  static String standLabel(dynamic value) {
    switch (text(value, '').toLowerCase()) {
      case 'waiting_payment':
        return 'Menunggu pembayaran';

      case 'pending':
        return 'Menunggu diproses';

      case 'processing':
        return 'Sedang diproses';

      case 'ready':
        return 'Siap diambil';

      case 'completed':
        return 'Selesai';

      case 'cancelled':
        return 'Dibatalkan';

      default:
        return text(value);
    }
  }

  static Color standColor(dynamic value) {
    switch (text(value, '').toLowerCase()) {
      case 'ready':
      case 'completed':
        return AppColors.successDark;

      case 'processing':
        return AppColors.infoDark;

      case 'cancelled':
        return AppColors.error;

      case 'pending':
      case 'waiting_payment':
        return AppColors.warningDark;

      default:
        return AppColors.textSecondary;
    }
  }
}

// =====================================
// PAYMENT STATUS STYLE
// =====================================

class PaymentStatusStyle {
  final String label;
  final String description;
  final IconData icon;
  final Color color;
  final Color background;

  const PaymentStatusStyle({
    required this.label,
    required this.description,
    required this.icon,
    required this.color,
    required this.background,
  });

  factory PaymentStatusStyle.fromStatus(String status) {
    switch (CustomerOrderView.normalizeStatus(status)) {
      case 'paid':
        return const PaymentStatusStyle(
          label: 'Pembayaran Berhasil',
          description: 'Pesanan dapat diproses oleh masing-masing stand.',
          icon: Icons.check_circle_rounded,
          color: AppColors.successDark,
          background: AppColors.successLight,
        );

      case 'pending':
        return const PaymentStatusStyle(
          label: 'Menunggu Pembayaran',
          description: 'Selesaikan pembayaran untuk melanjutkan pesanan.',
          icon: Icons.schedule_rounded,
          color: AppColors.warningDark,
          background: AppColors.warningLight,
        );

      case 'expired':
        return const PaymentStatusStyle(
          label: 'Pembayaran Kedaluwarsa',
          description: 'Kamu dapat melakukan pemesanan ulang.',
          icon: Icons.timer_off_outlined,
          color: AppColors.error,
          background: AppColors.errorLight,
        );

      case 'cancelled':
        return const PaymentStatusStyle(
          label: 'Pesanan Dibatalkan',
          description: 'Transaksi ini sudah dibatalkan.',
          icon: Icons.cancel_outlined,
          color: AppColors.error,
          background: AppColors.errorLight,
        );

      case 'failed':
        return const PaymentStatusStyle(
          label: 'Pembayaran Gagal',
          description: 'Periksa kembali status pembayaran.',
          icon: Icons.error_outline,
          color: AppColors.error,
          background: AppColors.errorLight,
        );

      case 'refunded':
        return const PaymentStatusStyle(
          label: 'Dana Dikembalikan',
          description: 'Pembayaran berstatus refund.',
          icon: Icons.currency_exchange,
          color: AppColors.infoDark,
          background: AppColors.infoLight,
        );

      default:
        return const PaymentStatusStyle(
          label: 'Status Belum Diketahui',
          description: 'Silakan perbarui status transaksi.',
          icon: Icons.info_outline,
          color: AppColors.textSecondary,
          background: AppColors.background,
        );
    }
  }
}

// =====================================
// STATUS CARD
// =====================================

class PaymentStatusCard extends StatelessWidget {
  final String status;

  const PaymentStatusCard({super.key, required this.status});

  factory PaymentStatusCard.fromOrder({
    Key? key,
    required Map<String, dynamic> order,
  }) {
    return PaymentStatusCard(
      key: key,
      status: CustomerOrderView.paymentStatus(order),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = PaymentStatusStyle.fromStatus(status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,

            decoration: BoxDecoration(
              color: style.background,
              shape: BoxShape.circle,
            ),

            child: Icon(style.icon, size: 46, color: style.color),
          ),

          const SizedBox(height: 20),

          Text(
            style.label,
            textAlign: TextAlign.center,

            style: TextStyle(
              color: style.color,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            style.description,
            textAlign: TextAlign.center,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================
// STATUS BADGE
// =====================================

class PaymentStatusBadge extends StatelessWidget {
  final String status;

  const PaymentStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final style = PaymentStatusStyle.fromStatus(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),

      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(30),
      ),

      child: Text(
        style.label,

        style: TextStyle(
          color: style.color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// =====================================
// INFORMATION NOTICE
// =====================================

class PaymentNotice extends StatelessWidget {
  final String message;
  final IconData icon;
  final Color background;
  final Color foreground;

  const PaymentNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.background = AppColors.primarySoft,
    this.foreground = AppColors.primaryDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: foreground, size: 22),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              message,

              style: TextStyle(color: foreground, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================
// INFORMATION ROW
// =====================================

class PaymentInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasized;

  const PaymentInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),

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
                color: emphasized ? AppColors.primary : AppColors.textPrimary,

                fontSize: emphasized ? 17 : 14,

                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================
// TRACKING TIMELINE
// =====================================

class StandTrackingTimeline extends StatelessWidget {
  final String status;
  final bool paid;

  const StandTrackingTimeline({
    super.key,
    required this.status,
    required this.paid,
  });

  @override
  Widget build(BuildContext context) {
    const states = ['pending', 'processing', 'ready', 'completed'];

    const labels = [
      'Menunggu Diproses',
      'Sedang Diproses',
      'Siap Diambil',
      'Selesai',
    ];

    const descriptions = [
      'Pesanan menunggu diproses penjual.',
      'Penjual sedang menyiapkan makanan.',
      'Makanan siap diambil di stand.',
      'Pesanan telah diselesaikan.',
    ];

    const icons = [
      Icons.receipt_long_outlined,
      Icons.restaurant_menu_rounded,
      Icons.shopping_bag_outlined,
      Icons.check_rounded,
    ];

    final normalized = status.toLowerCase().trim();

    if (normalized == 'cancelled' || normalized == 'canceled') {
      return const PaymentNotice(
        message: 'Pesanan pada stand ini dibatalkan.',
        background: AppColors.errorLight,
        foreground: AppColors.error,
        icon: Icons.cancel_outlined,
      );
    }

    if (!paid || normalized == 'waiting_payment') {
      return const PaymentNotice(
        message: 'Tracking tersedia setelah pembayaran dikonfirmasi.',
        background: AppColors.warningLight,
        foreground: AppColors.warningDark,
        icon: Icons.schedule_rounded,
      );
    }

    final current = states.indexOf(normalized);

    if (current < 0) {
      return const PaymentNotice(message: 'Status stand belum diketahui.');
    }

    return Column(
      children: [
        for (int i = 0; i < states.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Column(
                children: [
                  Container(
                    width: 40,
                    height: 40,

                    decoration: BoxDecoration(
                      color: i < current
                          ? AppColors.successLight
                          : i == current
                          ? AppColors.primary
                          : AppColors.background,

                      shape: BoxShape.circle,
                    ),

                    child: Icon(
                      i < current ? Icons.check_rounded : icons[i],

                      size: 21,

                      color: i < current
                          ? AppColors.successDark
                          : i == current
                          ? Colors.white
                          : AppColors.textDisabled,
                    ),
                  ),

                  if (i < states.length - 1)
                    Container(
                      width: 2,
                      height: 34,

                      color: i < current ? AppColors.success : AppColors.border,
                    ),
                ],
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 16),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        labels[i],

                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,

                          color: i == current
                              ? AppColors.primary
                              : i < current
                              ? AppColors.textPrimary
                              : AppColors.textDisabled,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        descriptions[i],

                        style: TextStyle(
                          fontSize: 11,

                          color: i <= current
                              ? AppColors.textSecondary
                              : AppColors.textDisabled,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

// =====================================
// RINGKASAN PESANAN STAND
// =====================================

class PaymentStandCard extends StatelessWidget {
  final Map<String, dynamic> stand;
  final bool paid;
  final bool showTracking;

  const PaymentStandCard({
    super.key,
    required this.stand,
    required this.paid,
    this.showTracking = false,
  });

  @override
  Widget build(BuildContext context) {
    final items = CustomerOrderView.rows(stand['items']);

    final status = CustomerOrderView.text(stand['status'], '').toLowerCase();

    return CheckoutSection(
      title: CustomerOrderView.text(
        stand['stand_name'],
        'Stand ${stand['stand_number'] ?? stand['stand_id'] ?? '-'}',
      ),

      icon: Icons.storefront_outlined,

      children: [
        if (showTracking) ...[
          Text(
            CustomerOrderView.standLabel(status),

            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: CustomerOrderView.standColor(status),
            ),
          ),

          const SizedBox(height: 20),

          StandTrackingTimeline(status: status, paid: paid),

          const Divider(height: 30),
        ],

        for (final item in items) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                padding: const EdgeInsets.all(8),

                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),

                child: Text(
                  '${item['qty']}×',

                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      CustomerOrderView.text(
                        item['product_name'] ?? item['name'],
                      ),

                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),

                    if (CustomerOrderView.text(
                      item['option_label'],
                      '',
                    ).isNotEmpty)
                      Text(
                        'Catatan: ${item['option_label']}',

                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Flexible(
                child: Text(
                  CustomerOrderView.money(
                    item['subtotal'] ??
                        CustomerOrderView.number(item['price']) *
                            CustomerOrderView.number(item['qty']),
                  ),

                  textAlign: TextAlign.end,

                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
        ],

        const Divider(),

        PaymentInfoRow(
          label: 'Subtotal Stand',
          value: CustomerOrderView.money(stand['subtotal']),
          emphasized: true,
        ),

        if (paid && status == 'ready') ...[
          const SizedBox(height: 12),

          const PaymentNotice(
            message: 'Makanan siap diambil di stand ini.',
            icon: Icons.check_circle_outline,
            background: AppColors.successLight,
            foreground: AppColors.successDark,
          ),
        ],
      ],
    );
  }
}

// =====================================
// HALAMAN PEMBAYARAN BERSAMA
// CASH DAN MIDTRANS
// =====================================

class CustomerPaymentScreen extends StatefulWidget {
  final ApiService api;
  final Map<String, dynamic> order;
  final int? estimatedTotal;
  final bool online;

  const CustomerPaymentScreen({
    super.key,
    required this.api,
    required this.order,
    required this.online,
    this.estimatedTotal,
  });

  @override
  State<CustomerPaymentScreen> createState() => _CustomerPaymentScreenState();
}

class _CustomerPaymentScreenState extends State<CustomerPaymentScreen>
    with WidgetsBindingObserver {
  late Map<String, dynamic> _order;

  bool _busy = false;
  bool _verified = false;
  bool _openedExternal = false;
  bool _refreshQueued = false;

  String? _error;
  String? _snapUrl;

  @override
  void initState() {
    super.initState();

    _order = Map<String, dynamic>.from(widget.order);

    WidgetsBinding.instance.addObserver(this);

    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // =====================================
  // REFRESH SETELAH KEMBALI DARI BROWSER
  // =====================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.online &&
        _openedExternal) {
      _openedExternal = false;

      if (_busy) {
        _refreshQueued = true;
      } else {
        _refresh();
      }
    }
  }

  // =====================================
  // GETTER
  // =====================================

  Map<String, dynamic> get _payment => CustomerOrderView.map(_order['payment']);

  String get _status => CustomerOrderView.paymentStatus(_order);

  bool get _isPending => _status == 'pending';

  bool get _isPaid => _status == 'paid';

  bool get _isExpired => _status == 'expired';

  int get _orderId {
    final id = CustomerOrderView.orderId(widget.order);

    if (id == null || id < 1) {
      throw Exception('ID pesanan tidak valid.');
    }

    return id;
  }

  // =====================================
  // VALIDASI URL MIDTRANS SANDBOX
  // =====================================

  String? _validateSnapUrl(dynamic value) {
    final raw = CustomerOrderView.text(value, '');

    final uri = Uri.tryParse(raw);

    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'app.sandbox.midtrans.com' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443) ||
        !uri.path.startsWith('/snap/')) {
      return null;
    }

    return uri.toString();
  }

  // =====================================
  // REQUEST DETAIL
  // =====================================

  Future<void> _loadDetail() async {
    final result = await widget.api.request(
      'customer_get_order_detail',

      data: {'order_id': _orderId},
    );

    final order = CustomerOrderView.map(result);

    if (CustomerOrderView.orderId(order) != _orderId ||
        order['payment'] is! Map) {
      throw Exception('Detail pesanan tidak valid.');
    }

    final method = CustomerOrderView.paymentMethod(order);

    if (method != (widget.online ? 'midtrans' : 'cash')) {
      throw Exception('Metode pembayaran tidak sesuai.');
    }

    if (!mounted) return;

    setState(() {
      _order = order;
      _verified = true;

      if (_isPending && widget.online) {
        final freshUrl = _validateSnapUrl(_payment['snap_redirect_url']);

        _snapUrl = freshUrl ?? _snapUrl;
      } else {
        _snapUrl = null;
      }
    });
  }

  // =====================================
  // PROTEKSI REQUEST GANDA
  // =====================================

  Future<void> _run(Future<void> Function() operation) async {
    if (!mounted || _busy) return;

    setState(() {
      _busy = true;
      _verified = false;
      _error = null;
    });

    try {
      await operation();
    } catch (e) {
      if (mounted) {
        setState(() {
          _verified = false;

          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });

        if (_refreshQueued) {
          _refreshQueued = false;
          _refresh();
        }
      }
    }
  }

  // =====================================
  // CEK STATUS PEMBAYARAN
  // =====================================

  Future<void> _syncOnline() async {
    await widget.api.request(
      'customer_check_payment',

      data: {'order_id': _orderId},
    );

    await _loadDetail();
  }

  Future<void> _refresh() {
    return _run(() async {
      await _loadDetail();

      if (!mounted) return;

      if (widget.online &&
          _isPending &&
          (_snapUrl != null ||
              CustomerOrderView.text(
                _payment['snap_redirect_url'],
                '',
              ).isNotEmpty)) {
        await _syncOnline();
      }
    });
  }

  // =====================================
  // BUKA PEMBAYARAN MIDTRANS
  // =====================================

  Future<void> _openPayment() {
    return _run(() async {
      // Selalu ambil status database terlebih dahulu.

      await _loadDetail();

      if (!mounted || !_isPending || !widget.online) {
        return;
      }

      // Jangan membuat Snap baru jika transaksi lama
      // sudah memiliki URL pembayaran.

      if (_snapUrl != null ||
          CustomerOrderView.text(
            _payment['snap_redirect_url'],
            '',
          ).isNotEmpty) {
        await _syncOnline();
      }

      if (!mounted || !_isPending) return;

      if (_snapUrl == null) {
        final result = await widget.api.request(
          'customer_create_snap',

          data: {'order_id': _orderId},
        );

        if (!mounted) return;

        final payment = CustomerOrderView.map(result);

        _snapUrl = _validateSnapUrl(payment['snap_redirect_url']);

        await _loadDetail();
      }

      if (!mounted || !_isPending) return;

      final url = _snapUrl;

      if (url == null) {
        throw Exception('URL pembayaran Midtrans tidak valid.');
      }

      _openedExternal = true;

      try {
        final opened = await launchUrl(
          Uri.parse(url),

          mode: LaunchMode.externalApplication,
        );

        if (!opened) {
          throw Exception('Halaman pembayaran gagal dibuka.');
        }
      } catch (_) {
        _openedExternal = false;
        rethrow;
      }
    });
  }

  // =====================================
  // BATALKAN CASH PAYMENT
  // =====================================

  Future<void> _cancelCash() async {
    if (_busy || !_verified || !_isPending || widget.online) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Batalkan Pesanan?'),

          content: const Text(
            'Pesanan yang belum dibayar akan dibatalkan. '
            'Stok produk dikembalikan oleh server.',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },

              child: const Text('Kembali'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },

              child: const Text('Batalkan'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    await _run(() async {
      await _loadDetail();

      if (!mounted || !_isPending) return;

      await widget.api.request(
        'customer_cancel_order',

        data: {'order_id': _orderId},
      );

      await _loadDetail();
    });
  }

  // =====================================
  // SALIN KODE PEMBAYARAN
  // =====================================

  Future<void> _copyCode(String code) async {
    if (code.isEmpty || code == '-') return;

    await Clipboard.setData(ClipboardData(text: code));

    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Kode berhasil disalin.')));
  }

  // =====================================
  // PAYMENT SUMMARY
  // =====================================

  Widget _paymentSummary() {
    final amount = CustomerOrderView.total(_order);

    final orderCode = CustomerOrderView.text(_order['code']);

    final paymentCode = CustomerOrderView.text(
      _payment['payment_code'],
      orderCode,
    );

    final estimated = widget.estimatedTotal;

    final actual = num.tryParse(amount.toString());

    final priceChanged =
        estimated != null && actual != null && actual != estimated;

    return CheckoutSection(
      title: 'Ringkasan Pembayaran',
      icon: Icons.account_balance_wallet_outlined,

      children: [
        const Center(
          child: Text(
            'Total Pembayaran',

            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),

        const SizedBox(height: 8),

        Center(
          child: Text(
            CustomerOrderView.money(amount),

            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 32,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),

        if (priceChanged) ...[
          const SizedBox(height: 16),

          PaymentNotice(
            message:
                'Total akhir dari server berbeda dengan '
                'estimasi sebelumnya (${CustomerOrderView.money(estimated)}). '
                'Gunakan nominal pembayaran terbaru.',

            background: AppColors.warningLight,
            foreground: AppColors.warningDark,
          ),
        ],

        const Divider(height: 32),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),

          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(16),
          ),

          child: Column(
            children: [
              const Text(
                'Kode Pembayaran',

                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      paymentCode,
                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Salin kode',

                    onPressed: () => _copyCode(paymentCode),

                    icon: const Icon(
                      Icons.copy_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        PaymentInfoRow(label: 'Kode Pesanan', value: orderCode),

        PaymentInfoRow(
          label: 'Metode Pembayaran',
          value: CustomerOrderView.methodLabel(_order),
        ),

        PaymentInfoRow(
          label: 'Nama Pemesan',
          value: CustomerOrderView.text(_order['customer_name']),
        ),

        PaymentInfoRow(
          label: 'NBI / NIM',
          value: CustomerOrderView.text(_order['nim']),
        ),

        PaymentInfoRow(
          label: 'Waktu Pengambilan',
          value: CustomerOrderView.text(_order['pickup_time']),
        ),

        if (_isPaid && _payment['paid_at'] != null)
          PaymentInfoRow(
            label: 'Waktu Pembayaran',
            value: CustomerOrderView.text(_payment['paid_at']),
          ),

        if (_isPaid && !widget.online && _payment['cash_received'] != null)
          PaymentInfoRow(
            label: 'Uang Diterima',
            value: CustomerOrderView.money(_payment['cash_received']),
          ),

        if (_isPaid && !widget.online && _payment['change_amount'] != null)
          PaymentInfoRow(
            label: 'Kembalian',
            value: CustomerOrderView.money(_payment['change_amount']),
          ),
      ],
    );
  }

  // =====================================
  // PANDUAN CASH
  // =====================================

  Widget _cashGuide() {
    const steps = [
      'Datang ke kasir kantin kampus.',
      'Tunjukkan kode pembayaran kepada kasir.',
      'Bayar sesuai nominal yang tertera.',
      'Tekan Cek Pembayaran setelah dikonfirmasi.',
    ];

    return CheckoutSection(
      title: 'Cara Pembayaran',
      icon: Icons.payments_outlined,

      children: [
        for (int i = 0; i < steps.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              CircleAvatar(
                radius: 15,

                backgroundColor: AppColors.primarySoft,

                child: Text(
                  '${i + 1}',

                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),

                  child: Text(
                    steps[i],

                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),

          if (i < steps.length - 1) const SizedBox(height: 16),
        ],
      ],
    );
  }

  // =====================================
  // PANDUAN MIDTRANS
  // =====================================

  Widget _onlineGuide() {
    return const CheckoutSection(
      title: 'Pembayaran Online',
      icon: Icons.qr_code_rounded,

      children: [
        Text(
          'Midtrans',

          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Pilih metode pembayaran yang tersedia '
          'pada halaman Midtrans. Setelah selesai, '
          'kembali ke aplikasi dan cek status pembayaran.',

          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.6,
          ),
        ),

        SizedBox(height: 16),

        PaymentNotice(
          message:
              'Mode Sandbox. Pembayaran ini hanya untuk pengujian '
              'dan bukan transaksi uang sungguhan.',

          icon: Icons.science_outlined,
          background: AppColors.infoLight,
          foreground: AppColors.infoDark,
        ),
      ],
    );
  }

  // =====================================
  // TOMBOL BERDASARKAN STATUS
  // =====================================

  Widget _bottomActions() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,

        border: Border(top: BorderSide(color: AppColors.border)),
      ),

      child: SafeArea(
        top: false,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Center(
            heightFactor: 1,

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),

              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  if (_busy) const LinearProgressIndicator(),

                  if (!_verified) ...[
                    ElevatedButton.icon(
                      onPressed: _busy ? null : _refresh,

                      icon: const Icon(Icons.refresh),

                      label: const Text('Cek Status Pembayaran'),
                    ),
                  ] else if (_isPending) ...[
                    if (widget.online) ...[
                      ElevatedButton.icon(
                        onPressed: _busy ? null : _openPayment,

                        icon: const Icon(Icons.account_balance_wallet_outlined),

                        label: Text(
                          _snapUrl == null
                              ? 'Bayar Sekarang'
                              : 'Lanjutkan Pembayaran',
                        ),
                      ),

                      const SizedBox(height: 10),

                      OutlinedButton.icon(
                        onPressed: _busy ? null : _refresh,

                        icon: const Icon(Icons.refresh),

                        label: const Text('Cek Status'),
                      ),
                    ] else ...[
                      ElevatedButton.icon(
                        onPressed: _busy ? null : _refresh,

                        icon: const Icon(Icons.refresh),

                        label: const Text('Cek Pembayaran'),
                      ),

                      TextButton(
                        onPressed: _busy ? null : _cancelCash,

                        child: const Text('Batalkan Pesanan'),
                      ),
                    ],
                  ] else if (_isExpired && widget.online) ...[
                    ElevatedButton(
                      onPressed: _busy
                          ? null
                          : () {
                              Navigator.pop(context, 'midtrans');
                            },

                      child: const Text('Bayar Ulang'),
                    ),

                    const SizedBox(height: 10),

                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () {
                              Navigator.pop(context, 'cash');
                            },

                      child: const Text('Ganti Metode'),
                    ),
                  ] else ...[
                    ElevatedButton.icon(
                      onPressed: _busy ? null : () => Navigator.pop(context),

                      icon: Icon(
                        _isPaid
                            ? Icons.check_rounded
                            : Icons.arrow_back_rounded,
                      ),

                      label: Text(_isPaid ? 'Selesai' : 'Kembali'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // BUILD PAYMENT SCREEN
  // =====================================

  @override
  Widget build(BuildContext context) {
    final stands = CustomerOrderView.rows(_order['stands']);

    return PopScope(
      canPop: !_busy,

      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          title: Text(widget.online ? 'Pembayaran Online' : 'Pembayaran Tunai'),

          automaticallyImplyLeading: !_busy,

          actions: [
            IconButton(
              tooltip: 'Refresh Status',

              onPressed: _busy ? null : _refresh,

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
                  constraints: const BoxConstraints(maxWidth: 700),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,

                    children: [
                      const CheckoutSteps(activeStep: 2),

                      const SizedBox(height: 20),

                      PaymentStatusCard.fromOrder(order: _order),

                      const SizedBox(height: 16),

                      if (!_verified)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),

                          child: PaymentNotice(
                            message: _busy
                                ? 'Memeriksa status terbaru...'
                                : 'Status belum berhasil diperbarui. '
                                      'Informasi yang tampil adalah data terakhir.',
                            background: AppColors.warningLight,
                            foreground: AppColors.warningDark,
                          ),
                        ),

                      if (_error != null) ...[
                        PaymentNotice(
                          message: _error!,
                          background: AppColors.errorLight,
                          foreground: AppColors.error,
                          icon: Icons.error_outline,
                        ),

                        const SizedBox(height: 16),
                      ],

                      _paymentSummary(),

                      const SizedBox(height: 16),

                      if (_isPending) ...[
                        widget.online ? _onlineGuide() : _cashGuide(),

                        const SizedBox(height: 20),
                      ],

                      if (_isExpired && widget.online) ...[
                        const PaymentNotice(
                          message:
                              'Transaksi lama telah kedaluwarsa. '
                              'Gunakan Bayar Ulang atau Ganti Metode '
                              'untuk kembali ke proses checkout.',

                          background: AppColors.warningLight,
                          foreground: AppColors.warningDark,
                        ),

                        const SizedBox(height: 20),
                      ],

                      const Text(
                        'Detail Pesanan',

                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 16),

                      for (final stand in stands) ...[
                        PaymentStandCard(stand: stand, paid: _isPaid),

                        const SizedBox(height: 16),
                      ],

                      if (stands.isEmpty)
                        const Text('Detail stand belum tersedia.'),

                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        bottomNavigationBar: _bottomActions(),
      ),
    );
  }
}
