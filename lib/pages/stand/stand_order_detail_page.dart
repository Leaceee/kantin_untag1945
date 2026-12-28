import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

import '../../widgets/checkout_components.dart';
import '../../widgets/payment_components.dart';

// =====================================
// HELPER DATA PESANAN STAND
// =====================================

class StandOrderData {
  static Map<String, dynamic> map(dynamic value) {
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  static List<Map<String, dynamic>> rows(dynamic value) {
    return value is List ? value.whereType<Map>().map(map).toList() : [];
  }

  static List<Map<String, dynamic>> listFrom(dynamic result) {
    if (result is List) {
      return rows(result);
    }

    if (result is Map) {
      for (final key in ['orders', 'stand_orders', 'items', 'data']) {
        if (result[key] is List) {
          return rows(result[key]);
        }
      }

      if (result['data'] is Map) {
        return listFrom(result['data']);
      }
    }

    throw const FormatException('Format daftar pesanan stand tidak sesuai.');
  }

  static String text(dynamic value, [String fallback = '-']) {
    final result = value?.toString().trim() ?? '';

    return result.isEmpty ? fallback : result;
  }

  static int? id(Map<String, dynamic> order) {
    return int.tryParse(text(order['stand_order_id'] ?? order['id'], ''));
  }

  static String money(dynamic value) {
    final number = num.tryParse(value?.toString() ?? '');

    if (number == null || !number.isFinite) {
      return '-';
    }

    return 'Rp${number.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  }

  static String pickupTime(dynamic value) {
    final raw = text(value, '');

    if (raw.isEmpty) return '-';

    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw);

    if (match == null) return raw;

    return '${match.group(1)!.padLeft(2, '0')}'
        ':${match.group(2)} WIB';
  }

  // =====================================
  // STATUS PEMBAYARAN
  // =====================================

  static String paymentStatus(Map<String, dynamic> order) {
    final payment = map(order['payment']);

    final raw =
        payment['status'] ??
        order['payment_state'] ??
        order['payment_status_raw'] ??
        order['payment_status'];

    final status = CustomerOrderView.normalizeStatus(raw);

    if (status.isNotEmpty) {
      return status;
    }

    // Endpoint stand hanya menampilkan pesanan lunas.
    // Gunakan paid_at jika field status tidak tersedia.

    final paidAt = text(payment['paid_at'] ?? order['paid_at'], '');

    if (paidAt.isNotEmpty && DateTime.tryParse(paidAt) != null) {
      return 'paid';
    }

    return '';
  }

  static bool paid(Map<String, dynamic> order) {
    return paymentStatus(order) == 'paid';
  }

  // =====================================
  // STATUS STAND
  // =====================================

  static String status(Map<String, dynamic> order) {
    return text(order['stand_status'] ?? order['status'], '').toLowerCase();
  }

  static String label(String status) {
    switch (status) {
      case 'waiting_payment':
        return 'Menunggu Pembayaran';

      case 'pending':
        return 'Pesanan Baru';

      case 'processing':
        return 'Sedang Diproses';

      case 'ready':
        return 'Siap Diambil';

      case 'completed':
        return 'Selesai';

      case 'cancelled':
        return 'Dibatalkan';

      default:
        return 'Status Belum Diketahui';
    }
  }

  static Color color(String status) {
    switch (status) {
      case 'pending':
      case 'waiting_payment':
        return AppColors.warningDark;

      case 'processing':
        return AppColors.infoDark;

      case 'ready':
      case 'completed':
        return AppColors.successDark;

      case 'cancelled':
        return AppColors.error;

      default:
        return AppColors.textSecondary;
    }
  }

  static Color background(String status) {
    switch (status) {
      case 'pending':
      case 'waiting_payment':
        return AppColors.warningLight;

      case 'processing':
        return AppColors.infoLight;

      case 'ready':
      case 'completed':
        return AppColors.successLight;

      case 'cancelled':
        return AppColors.errorLight;

      default:
        return AppColors.background;
    }
  }

  static IconData icon(String status) {
    switch (status) {
      case 'pending':
        return Icons.receipt_long_outlined;

      case 'processing':
        return Icons.restaurant_menu_rounded;

      case 'ready':
        return Icons.shopping_bag_outlined;

      case 'completed':
        return Icons.task_alt_rounded;

      case 'cancelled':
        return Icons.cancel_outlined;

      default:
        return Icons.schedule_rounded;
    }
  }

  // =====================================
  // TRANSISI STATUS
  // =====================================

  static String? nextStatus(String current) {
    switch (current) {
      case 'pending':
        return 'processing';

      case 'processing':
        return 'ready';

      case 'ready':
        return 'completed';

      default:
        return null;
    }
  }

  static String actionLabel(String current) {
    switch (current) {
      case 'pending':
        return 'Proses Pesanan';

      case 'processing':
        return 'Tandai Siap Diambil';

      case 'ready':
        return 'Selesaikan Pesanan';

      default:
        return 'Kembali';
    }
  }
}

// =====================================
// BADGE STATUS PESANAN STAND
// =====================================

class StandOrderBadge extends StatelessWidget {
  final String status;

  const StandOrderBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = StandOrderData.color(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),

      decoration: BoxDecoration(
        color: StandOrderData.background(status),
        borderRadius: BorderRadius.circular(30),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(StandOrderData.icon(status), color: color, size: 15),

          const SizedBox(width: 6),

          Text(
            StandOrderData.label(status),

            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================
// DETAIL PESANAN PAGE
// =====================================

class StandOrderDetailPage extends StatefulWidget {
  final ApiService api;
  final int standOrderId;

  const StandOrderDetailPage({
    super.key,
    required this.api,
    required this.standOrderId,
  });

  @override
  State<StandOrderDetailPage> createState() => _StandOrderDetailPageState();
}

class _StandOrderDetailPageState extends State<StandOrderDetailPage> {
  Map<String, dynamic>? _order;

  bool _busy = false;
  bool _verified = false;

  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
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
  // LOAD DETAIL PESANAN
  // =====================================

  Future<Map<String, dynamic>> _fetchDetail() async {
    final result = await widget.api.request(
      'stand_get_order_detail',

      data: {'stand_order_id': widget.standOrderId},
    );

    var order = StandOrderData.map(result);

    if (StandOrderData.id(order) == null && order['data'] is Map) {
      order = StandOrderData.map(order['data']);
    }

    if (StandOrderData.id(order) != widget.standOrderId) {
      throw const FormatException('Detail pesanan stand tidak sesuai.');
    }

    if (order['items'] is! List) {
      throw const FormatException('Daftar produk pesanan tidak tersedia.');
    }

    return order;
  }

  // =====================================
  // REFRESH
  // =====================================

  Future<void> _refresh() async {
    if (!mounted || _busy) return;

    setState(() {
      _busy = true;
      _verified = false;
      _error = null;
    });

    try {
      final order = await _fetchDetail();

      if (!mounted) return;

      setState(() {
        _order = order;
        _verified = true;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // =====================================
  // PESAN KONFIRMASI STATUS
  // =====================================

  String _confirmationMessage(String next) {
    switch (next) {
      case 'processing':
        return 'Pastikan kamu sudah siap menyiapkan '
            'seluruh produk dalam pesanan ini.';

      case 'ready':
        return 'Pastikan seluruh makanan dan minuman '
            'pada pesanan ini sudah siap diambil.';

      case 'completed':
        return 'Pastikan pesanan sudah benar-benar '
            'diserahkan kepada mahasiswa sebelum '
            'menyelesaikan transaksi.';

      default:
        return 'Apakah kamu yakin ingin mengubah status?';
    }
  }

  // =====================================
  // UPDATE STATUS PESANAN
  // =====================================

  Future<void> _updateStatus() async {
    final order = _order;

    if (_busy || !_verified || order == null || !StandOrderData.paid(order)) {
      return;
    }

    final current = StandOrderData.status(order);

    final next = StandOrderData.nextStatus(current);

    if (next == null) return;

    setState(() {
      _busy = true;
    });

    try {
      final confirmed = await showDialog<bool>(
        context: context,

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

                  child: Icon(
                    StandOrderData.icon(next),
                    color: AppColors.primary,
                    size: 34,
                  ),
                ),

                const SizedBox(height: 18),

                Text(
                  StandOrderData.actionLabel(current),

                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
              ],
            ),

            content: Text(
              _confirmationMessage(next),

              textAlign: TextAlign.center,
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

      if (!mounted || confirmed != true) return;

      setState(() {
        _verified = false;
        _error = null;
      });

      // =====================================
      // PERIKSA STATUS TERBARU DARI SERVER
      // =====================================

      final latest = await _fetchDetail();

      if (!mounted) return;

      setState(() {
        _order = latest;
        _verified = true;
      });

      final latestStatus = StandOrderData.status(latest);

      if (!StandOrderData.paid(latest)) {
        throw Exception('Pembayaran belum terverifikasi.');
      }

      // Cegah perubahan berdasarkan data lama
      // apabila perangkat lain sudah mengubah status.

      if (latestStatus != current) {
        _message(
          'Status pesanan sudah berubah. '
          'Periksa kembali informasi terbaru.',
        );

        return;
      }

      // =====================================
      // KIRIM PERUBAHAN KE BACKEND
      // =====================================

      setState(() {
        _verified = false;
      });

      await widget.api.request(
        'stand_update_order_status',

        data: {'stand_order_id': widget.standOrderId, 'status': next},
      );

      // Ambil ulang data setelah update.
      // Jangan mengubah status hanya di sisi Flutter.

      final updated = await _fetchDetail();

      if (!mounted) return;

      setState(() {
        _order = updated;
        _verified = true;
      });

      final actualStatus = StandOrderData.status(updated);

      if (actualStatus == next) {
        _message(
          'Pesanan berhasil diperbarui menjadi '
          '${StandOrderData.label(next)}.',
        );
      } else {
        _message(
          'Status terbaru: '
          '${StandOrderData.label(actualStatus)}.',
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _verified = false;

        _error = e.toString().replaceFirst('Exception: ', '');
      });

      _message(
        'Gagal memastikan perubahan status. '
        'Silakan refresh pesanan.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // =====================================
  // SALIN KODE PESANAN
  // =====================================

  Future<void> _copyCode(String code) async {
    if (code.isEmpty || code == '-') return;

    await Clipboard.setData(ClipboardData(text: code));

    _message('Kode pesanan berhasil disalin.');
  }

  // =====================================
  // ORDER HERO
  // =====================================

  Widget _orderHero(Map<String, dynamic> order) {
    final code = StandOrderData.text(order['code']);

    final status = StandOrderData.status(order);

    final paid = StandOrderData.paid(order);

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
            top: -80,
            right: -55,

            child: Container(
              width: 240,
              height: 240,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(24),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const Text(
                  'Kode Pesanan',

                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        code,

                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),

                    IconButton(
                      tooltip: 'Salin Kode',

                      onPressed: () => _copyCode(code),

                      icon: const Icon(Icons.copy_rounded, color: Colors.white),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,

                  children: [
                    StandOrderBadge(status: status),

                    PaymentStatusBadge(
                      status: StandOrderData.paymentStatus(order),
                    ),
                  ],
                ),

                const Divider(height: 36, color: Colors.white24),

                const Text(
                  'Subtotal Stand',

                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),

                const SizedBox(height: 8),

                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,

                  child: Text(
                    StandOrderData.money(order['subtotal']),

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Icon(
                      paid
                          ? Icons.verified_user_outlined
                          : Icons.info_outline_rounded,

                      color: Colors.white70,
                      size: 17,
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: Text(
                        paid
                            ? 'Pembayaran tercatat lunas'
                            : 'Periksa status pembayaran',

                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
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

  // =====================================
  // INFORMASI PEMESAN
  // =====================================

  Widget _customerInformation(Map<String, dynamic> order) {
    return CheckoutSection(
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
                    StandOrderData.text(order['customer_name']),

                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    'NBI: ${StandOrderData.text(order['nim'])}',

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

        const Divider(height: 32),

        PaymentInfoRow(
          label: 'Tanggal Pesanan',

          value: StandOrderData.text(order['created_at']),
        ),

        PaymentInfoRow(
          label: 'Metode Pembayaran',

          value: CustomerOrderView.methodLabel(order),
        ),

        const SizedBox(height: 18),

        // WAKTU PENGAMBILAN
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),

          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(16),
          ),

          child: Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                color: AppColors.primary,
                size: 32,
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Text(
                      'Waktu Pengambilan',

                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      StandOrderData.pickupTime(order['pickup_time']),

                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // CATATAN UMUM PESANAN
        if (StandOrderData.text(order['note'], '').isNotEmpty) ...[
          const SizedBox(height: 16),

          PaymentNotice(
            message:
                'Catatan Pesanan:\n'
                '${order['note']}',

            icon: Icons.edit_note_rounded,

            background: AppColors.warningLight,

            foreground: AppColors.warningDark,
          ),
        ],
      ],
    );
  }

  // =====================================
  // ITEM SUBTOTAL
  // =====================================

  String _itemSubtotal(Map<String, dynamic> item) {
    if (item['subtotal'] != null) {
      return StandOrderData.money(item['subtotal']);
    }

    final price = num.tryParse(item['price']?.toString() ?? '');

    final qty = num.tryParse(item['qty']?.toString() ?? '');

    if (price == null || qty == null) {
      return '-';
    }

    return StandOrderData.money(price * qty);
  }

  // =====================================
  // ITEM PESANAN
  // =====================================

  Widget _orderItem(Map<String, dynamic> item) {
    final note = StandOrderData.text(item['option_label'], '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),

              alignment: Alignment.center,

              padding: const EdgeInsets.all(10),

              decoration: BoxDecoration(
                color: AppColors.primarySoft,

                borderRadius: BorderRadius.circular(12),
              ),

              child: Text(
                '${StandOrderData.text(item['qty'])}×',

                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    StandOrderData.text(item['product_name'] ?? item['name']),

                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    '${StandOrderData.money(item['price'])} / pcs',

                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            Flexible(
              child: Text(
                _itemSubtotal(item),

                textAlign: TextAlign.end,

                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),

        // CATATAN PER PRODUK
        if (note.isNotEmpty) ...[
          const SizedBox(height: 12),

          PaymentNotice(
            message: 'Catatan: $note',

            icon: Icons.edit_note_rounded,

            background: AppColors.warningLight,

            foreground: AppColors.warningDark,
          ),
        ],
      ],
    );
  }

  // =====================================
  // DAFTAR PRODUK PESANAN
  // =====================================

  Widget _orderItems(Map<String, dynamic> order) {
    final items = StandOrderData.rows(order['items']);

    return CheckoutSection(
      title: 'Daftar Produk',

      icon: Icons.restaurant_menu_rounded,

      children: [
        if (items.isEmpty) const Text('Detail produk belum tersedia.'),

        for (int i = 0; i < items.length; i++) ...[
          _orderItem(items[i]),

          if (i < items.length - 1) const Divider(height: 28),
        ],

        const Divider(height: 32),

        PaymentInfoRow(
          label: 'Subtotal Stand',

          value: StandOrderData.money(order['subtotal']),

          emphasized: true,
        ),
      ],
    );
  }

  // =====================================
  // TRACKING STATUS
  // =====================================

  Widget _trackingSection(Map<String, dynamic> order) {
    final status = StandOrderData.status(order);

    final paid = StandOrderData.paid(order);

    final String message;

    switch (status) {
      case 'pending':
        message =
            'Periksa daftar produk dan catatan mahasiswa, '
            'kemudian mulai proses pesanan.';
        break;

      case 'processing':
        message =
            'Tandai siap diambil ketika seluruh '
            'produk sudah selesai disiapkan.';
        break;

      case 'ready':
        message =
            'Tunggu mahasiswa mengambil pesanan. '
            'Selesaikan setelah produk diserahkan.';
        break;

      case 'completed':
        message = 'Pesanan telah diselesaikan.';
        break;

      case 'cancelled':
        message = 'Pesanan ini telah dibatalkan.';
        break;

      default:
        message =
            'Perbarui status untuk memastikan '
            'informasi pesanan terbaru.';
    }

    return CheckoutSection(
      title: 'Status Pesanan',

      icon: Icons.timeline_rounded,

      children: [
        StandOrderBadge(status: status),

        const SizedBox(height: 24),

        StandTrackingTimeline(status: status, paid: paid),

        const SizedBox(height: 12),

        PaymentNotice(
          message: message,

          icon: StandOrderData.icon(status),

          background: StandOrderData.background(status),

          foreground: StandOrderData.color(status),
        ),
      ],
    );
  }

  // =====================================
  // DETAIL CONTENT
  // =====================================

  Widget _content(Map<String, dynamic> order) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 850;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            if (_busy) ...[
              const LinearProgressIndicator(),

              const SizedBox(height: 16),
            ],

            if (_error != null) ...[
              PaymentNotice(
                message: _error!,

                icon: Icons.error_outline_rounded,

                background: AppColors.errorLight,

                foreground: AppColors.error,
              ),

              const SizedBox(height: 16),
            ],

            if (!_verified) ...[
              const PaymentNotice(
                message:
                    'Status terbaru belum terverifikasi. '
                    'Perbarui pesanan sebelum melakukan '
                    'perubahan status.',

                background: AppColors.warningLight,

                foreground: AppColors.warningDark,
              ),

              const SizedBox(height: 16),
            ],

            _orderHero(order),

            const SizedBox(height: 20),

            if (desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _customerInformation(order),

                        const SizedBox(height: 18),

                        _orderItems(order),
                      ],
                    ),
                  ),

                  const SizedBox(width: 20),

                  Expanded(child: _trackingSection(order)),
                ],
              )
            else ...[
              _customerInformation(order),

              const SizedBox(height: 18),

              _orderItems(order),

              const SizedBox(height: 18),

              _trackingSection(order),
            ],

            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  // =====================================
  // BOTTOM ACTION
  // =====================================

  Widget? _bottomAction() {
    final order = _order;

    if (order == null) return null;

    final status = StandOrderData.status(order);

    final next = StandOrderData.nextStatus(status);

    final paid = StandOrderData.paid(order);

    final canUpdate = _verified && paid && next != null;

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
              constraints: const BoxConstraints(maxWidth: 1100),

              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  if (status == 'completed' && _verified) ...[
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,

                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          color: AppColors.successDark,
                          size: 20,
                        ),

                        SizedBox(width: 8),

                        Flexible(
                          child: Text(
                            'Pesanan telah selesai',

                            style: TextStyle(
                              color: AppColors.successDark,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),
                  ],

                  SizedBox(
                    height: 54,

                    child: ElevatedButton.icon(
                      onPressed: _busy
                          ? null
                          : !_verified || !paid && next != null
                          ? _refresh
                          : canUpdate
                          ? _updateStatus
                          : () => Navigator.pop(context),

                      icon: _busy
                          ? const SizedBox(
                              width: 21,
                              height: 21,

                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              !_verified || (!paid && next != null)
                                  ? Icons.refresh_rounded
                                  : canUpdate
                                  ? StandOrderData.icon(next)
                                  : Icons.arrow_back_rounded,
                            ),

                      label: Text(
                        _busy
                            ? 'Memproses...'
                            : !_verified || !paid && next != null
                            ? 'Perbarui Status'
                            : canUpdate
                            ? StandOrderData.actionLabel(status)
                            : 'Kembali ke Pesanan',
                      ),

                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,

                        foregroundColor: Colors.white,

                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // ERROR STATE
  // =====================================

  Widget _errorState() {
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
              'Gagal Memuat Detail',

              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 10),

            Text(
              _error ?? 'Detail pesanan belum tersedia.',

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
    final order = _order;

    return PopScope(
      canPop: !_busy,

      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          backgroundColor: AppColors.surface,

          foregroundColor: AppColors.textPrimary,

          automaticallyImplyLeading: !_busy,

          title: const Text('Detail Pesanan'),

          actions: [
            IconButton(
              tooltip: 'Refresh Status',

              onPressed: _busy ? null : _refresh,

              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),

        body: order == null
            ? _busy
                  ? const Center(child: CircularProgressIndicator())
                  : _errorState()
            : RefreshIndicator(
                onRefresh: _refresh,

                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),

                  padding: const EdgeInsets.all(16),

                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),

                        child: _content(order),
                      ),
                    ),
                  ],
                ),
              ),

        bottomNavigationBar: _bottomAction(),
      ),
    );
  }
}
