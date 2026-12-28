import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../providers/customer_cart_provider.dart';

import '../../theme/app_colors.dart';

import '../../widgets/payment_components.dart';
import '../../widgets/checkout_components.dart';

import 'customer_cash_payment_page.dart';
import 'customer_online_payment_page.dart';
import 'customer_checkout_page.dart';

export '../../widgets/payment_components.dart' show CustomerOrderView;

// =====================================
// CUSTOMER ORDER DETAIL PAGE
// =====================================

class CustomerOrderDetailPage extends StatefulWidget {
  final ApiService api;
  final int orderId;

  const CustomerOrderDetailPage({
    super.key,
    required this.api,
    required this.orderId,
  });

  @override
  State<CustomerOrderDetailPage> createState() =>
      _CustomerOrderDetailPageState();
}

// =====================================
// MODEL PEMESANAN ULANG
// =====================================

class _RetryLine {
  final Map<String, dynamic> product;
  final int quantity;
  final String note;

  const _RetryLine(this.product, this.quantity, this.note);
}

// =====================================
// STATE
// =====================================

class _CustomerOrderDetailPageState extends State<CustomerOrderDetailPage> {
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
  // MESSAGE
  // =====================================

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // =====================================
  // REQUEST DETAIL PESANAN
  // =====================================

  Future<Map<String, dynamic>> _fetchDetail() async {
    final result = await widget.api.request(
      'customer_get_order_detail',

      data: {'order_id': widget.orderId},
    );

    final order = CustomerOrderView.map(result);

    if (CustomerOrderView.orderId(order) != widget.orderId ||
        order['payment'] is! Map) {
      throw const FormatException('Detail pesanan dari server tidak valid.');
    }

    return order;
  }

  // =====================================
  // REFRESH DETAIL DAN STATUS
  // =====================================

  Future<bool> _refresh({bool syncOnline = true}) async {
    if (!mounted || _busy) return false;

    setState(() {
      _busy = true;
      _verified = false;
      _error = null;
    });

    try {
      var order = await _fetchDetail();

      String? warning;

      final payment = CustomerOrderView.map(order['payment']);

      final status = CustomerOrderView.paymentStatus(order);

      final method = CustomerOrderView.paymentMethod(order);

      // Cek Midtrans hanya jika pembayaran pending
      // dan sebelumnya sudah memiliki Snap URL.

      if (syncOnline &&
          status == 'pending' &&
          method == 'midtrans' &&
          CustomerOrderView.text(payment['snap_redirect_url'], '').isNotEmpty) {
        try {
          await widget.api.request(
            'customer_check_payment',

            data: {'order_id': widget.orderId},
          );
        } catch (e) {
          warning =
              'Status Midtrans belum berhasil '
              'disinkronkan: $e';
        }

        order = await _fetchDetail();
      }

      if (!mounted) return false;

      setState(() {
        _order = order;
        _error = warning;
        _verified = warning == null;
      });

      return warning == null;
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }

      return false;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // =====================================
  // LANJUTKAN PEMBAYARAN
  // =====================================

  Future<void> _openPayment() async {
    if (_busy || !await _refresh() || !mounted) {
      return;
    }

    final order = _order!;

    final status = CustomerOrderView.paymentStatus(order);

    if (status != 'pending') {
      _message('Status pembayaran sudah diperbarui.');

      return;
    }

    final method = CustomerOrderView.paymentMethod(order);

    if (method != 'cash' && method != 'midtrans') {
      _message('Metode pembayaran tidak dikenali.');

      return;
    }

    setState(() {
      _busy = true;
    });

    String? retryMethod;

    try {
      // MIDTRANS

      if (method == 'midtrans') {
        retryMethod = await Navigator.of(context).push<String>(
          MaterialPageRoute<String>(
            builder: (_) =>
                CustomerOnlinePaymentPage(api: widget.api, order: order),
          ),
        );

        // CASH
      } else {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) =>
                CustomerCashPaymentPage(api: widget.api, order: order),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }

    if (!mounted || !await _refresh() || !mounted) {
      return;
    }

    // Return value navigasi bukan bukti pembayaran.
    // Status expired harus dipastikan dari server.

    if ((retryMethod == 'cash' || retryMethod == 'midtrans') &&
        CustomerOrderView.paymentStatus(_order!) == 'expired') {
      await _reorder(retryMethod!);
    }
  }

  // =====================================
  // PEMESANAN ULANG SETELAH EXPIRED
  // =====================================

  Future<void> _reorder(String method) async {
    if (_busy) return;

    final cart = context.read<CustomerCartProvider>();

    if (!cart.isEmpty) {
      _message(
        'Keranjang masih berisi produk lain. '
        'Selesaikan atau kosongkan terlebih dahulu.',
      );

      return;
    }

    if (!await _refresh() || !mounted) {
      return;
    }

    final order = _order!;

    if (CustomerOrderView.paymentStatus(order) != 'expired') {
      _message(
        'Hanya pembayaran yang sudah expired '
        'dapat dipesan ulang melalui fitur ini.',
      );

      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final staged = CustomerCartProvider();

    final lines = <_RetryLine>[];

    bool restored = false;

    try {
      // AMBIL DAFTAR STAND TERBARU

      final standResult = await widget.api.request('get_stands');

      final currentStands = CustomerOrderView.listFrom(standResult, [
        'stands',
        'items',
        'data',
      ]);

      final oldStands = CustomerOrderView.rows(order['stands']);

      if (oldStands.isEmpty) {
        throw Exception('Detail pesanan sebelumnya tidak tersedia.');
      }

      // PERIKSA SETIAP STAND

      for (final oldStand in oldStands) {
        final standId = CustomerOrderView.id(oldStand['stand_id']);

        final matches = currentStands.where(
          (stand) => CustomerOrderView.id(stand['id']) == standId,
        );

        if (standId == null ||
            matches.isEmpty ||
            !customerBool(matches.first['is_open'])) {
          throw Exception(
            '${oldStand['stand_name'] ?? 'Stand'} '
            'sedang tidak tersedia.',
          );
        }

        final currentStand = matches.first;

        // AMBIL MENU DAN HARGA TERBARU

        final menuResult = await widget.api.request(
          'get_stand_menu',

          data: {'stand_id': standId},
        );

        final menu = CustomerOrderView.listFrom(menuResult, [
          'products',
          'menu',
          'items',
          'menu_items',
          'data',
        ]);

        final oldItems = CustomerOrderView.rows(oldStand['items']);

        if (oldItems.isEmpty) {
          throw Exception('Daftar produk sebelumnya tidak lengkap.');
        }

        // PERIKSA SETIAP PRODUK

        for (final oldItem in oldItems) {
          final productId = CustomerOrderView.id(
            oldItem['product_id'] ?? oldItem['menu_item_id'],
          );

          final quantity = CustomerOrderView.id(oldItem['qty']);

          final products = menu.where(
            (product) => CustomerOrderView.id(product['id']) == productId,
          );

          if (productId == null ||
              quantity == null ||
              quantity < 1 ||
              products.isEmpty) {
            throw Exception(
              '${oldItem['product_name'] ?? oldItem['name'] ?? 'Produk'} sudah tidak tersedia.',
            );
          }

          final product = <String, dynamic>{
            ...products.first,

            'stand_id': standId,

            'stand_name': currentStand['name'],

            'stand_number': currentStand['stand_number'],
          };

          final note = CustomerOrderView.text(oldItem['option_label'], '');

          // VALIDASI SELURUH PRODUK
          // MENGGUNAKAN KERANJANG SEMENTARA

          final before = staged.totalQuantity;

          staged.addProduct(
            product: product,
            quantity: quantity,
            note: note,
            standOpen: true,
          );

          if (staged.totalQuantity - before != quantity) {
            throw Exception(
              'Jumlah stok ${product['name']} '
              'tidak mencukupi.',
            );
          }

          lines.add(_RetryLine(product, quantity, note));
        }
      }

      if (!mounted) return;

      if (lines.isEmpty || !cart.isEmpty) {
        throw Exception('Keranjang berubah. Silakan coba lagi.');
      }

      // MASUKKAN KE KERANJANG ASLI
      // SETELAH SEMUA PRODUK LOLOS VALIDASI

      try {
        for (final line in lines) {
          final before = cart.totalQuantity;

          cart.addProduct(
            product: line.product,
            quantity: line.quantity,
            note: line.note,
            standOpen: true,
          );

          if (cart.totalQuantity - before != line.quantity) {
            throw Exception('Produk gagal dikembalikan ke keranjang.');
          }
        }

        restored = true;
      } catch (_) {
        cart.clear();

        rethrow;
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      staged.dispose();

      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }

    if (!mounted || !restored) return;

    // BUKA CHECKOUT DENGAN DATA PESANAN LAMA

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CustomerCheckoutPage(
          api: widget.api,

          initialOrder: order,

          initialPaymentMethod: method,
        ),
      ),
    );

    if (mounted) {
      await _refresh(syncOnline: false);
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
  // INFORMASI PESANAN
  // =====================================

  Widget _orderInformation(Map<String, dynamic> order) {
    final code = CustomerOrderView.text(order['code']);

    return CheckoutSection(
      title: 'Informasi Pesanan',

      icon: Icons.receipt_long_outlined,

      children: [
        Container(
          padding: const EdgeInsets.all(16),

          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(14),
          ),

          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Text(
                      'Kode Pesanan',

                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 6),

                    SelectableText(
                      code,

                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Salin Kode',

                onPressed: () => _copyCode(code),

                icon: const Icon(Icons.copy_rounded, color: AppColors.primary),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        PaymentInfoRow(
          label: 'Status Pesanan',

          value: CustomerOrderView.text(order['status']),
        ),

        PaymentInfoRow(
          label: 'Nama Pemesan',

          value: CustomerOrderView.text(order['customer_name']),
        ),

        PaymentInfoRow(
          label: 'NBI / NIM',

          value: CustomerOrderView.text(order['nim']),
        ),

        PaymentInfoRow(
          label: 'Tanggal Pesanan',

          value: CustomerOrderView.text(order['created_at']),
        ),

        PaymentInfoRow(
          label: 'Waktu Pengambilan',

          value: CustomerOrderView.text(order['pickup_time']),
        ),

        PaymentInfoRow(
          label: 'Metode Pembayaran',

          value: CustomerOrderView.methodLabel(order),
        ),

        if (CustomerOrderView.text(order['note'], '').isNotEmpty)
          PaymentInfoRow(
            label: 'Catatan',

            value: CustomerOrderView.text(order['note']),
          ),

        const Divider(height: 28),

        PaymentInfoRow(
          label: 'Total Pembayaran',

          value: CustomerOrderView.money(CustomerOrderView.total(order)),

          emphasized: true,
        ),
      ],
    );
  }

  // =====================================
  // BOTTOM ACTION
  // =====================================

  Widget? _bottomAction(Map<String, dynamic>? order) {
    if (order == null) return null;

    final status = CustomerOrderView.paymentStatus(order);

    if (status != 'pending' && status != 'expired') {
      return null;
    }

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

              child: SizedBox(
                width: double.infinity,

                child: ElevatedButton.icon(
                  onPressed: _busy
                      ? null
                      : !_verified
                      ? () => _refresh()
                      : status == 'pending'
                      ? _openPayment
                      : () => _reorder('midtrans'),

                  icon: Icon(
                    !_verified
                        ? Icons.refresh
                        : status == 'pending'
                        ? Icons.payments_outlined
                        : Icons.replay_rounded,
                  ),

                  label: Text(
                    _busy
                        ? 'Memproses...'
                        : !_verified
                        ? 'Perbarui Status'
                        : status == 'pending'
                        ? 'Lanjutkan Pembayaran'
                        : 'Pesan Ulang',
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
  // ERROR STATE
  // =====================================

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 52,
              color: AppColors.primary,
            ),

            const SizedBox(height: 16),

            const Text(
              'Gagal Memuat Detail',

              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 10),

            Text(
              _error ?? 'Detail belum tersedia.',

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: () => _refresh(),

              icon: const Icon(Icons.refresh),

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

    final status = order == null ? '' : CustomerOrderView.paymentStatus(order);

    final paid = status == 'paid';

    final stands = order == null
        ? <Map<String, dynamic>>[]
        : CustomerOrderView.rows(order['stands']);

    return PopScope(
      canPop: !_busy,

      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          title: const Text('Detail Pesanan'),

          automaticallyImplyLeading: !_busy,

          actions: [
            IconButton(
              tooltip: 'Refresh Status',

              onPressed: _busy ? null : () => _refresh(),

              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),

        body: order == null
            ? (_busy
                  ? const Center(child: CircularProgressIndicator())
                  : _errorState())
            : RefreshIndicator(
                onRefresh: () async {
                  await _refresh();
                },

                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),

                  padding: const EdgeInsets.all(16),

                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 800),

                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,

                          children: [
                            if (_busy) ...[
                              const LinearProgressIndicator(),

                              const SizedBox(height: 16),
                            ],

                            if (_error != null) ...[
                              PaymentNotice(
                                message: _error!,

                                icon: Icons.error_outline,

                                background: AppColors.errorLight,

                                foreground: AppColors.error,
                              ),

                              const SizedBox(height: 16),
                            ],

                            if (!_verified) ...[
                              const PaymentNotice(
                                message:
                                    'Status terbaru sedang '
                                    'diperiksa atau belum berhasil '
                                    'diperbarui. Data yang tampil '
                                    'adalah informasi terakhir.',

                                background: AppColors.warningLight,

                                foreground: AppColors.warningDark,
                              ),

                              const SizedBox(height: 16),
                            ],

                            PaymentStatusCard(status: status),

                            const SizedBox(height: 16),

                            _orderInformation(order),

                            const SizedBox(height: 24),

                            const Text(
                              'Tracking Per Stand',

                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),

                            const SizedBox(height: 8),

                            const Text(
                              'Lihat perkembangan pesanan '
                              'dari masing-masing stand.',

                              style: TextStyle(
                                color: AppColors.textSecondary,

                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),

                            const SizedBox(height: 20),

                            for (final stand in stands) ...[
                              PaymentStandCard(
                                stand: stand,
                                paid: paid,
                                showTracking: true,
                              ),

                              const SizedBox(height: 16),
                            ],

                            if (stands.isEmpty)
                              const Text('Detail stand belum tersedia.'),

                            if (status == 'expired') ...[
                              const PaymentNotice(
                                message:
                                    'Pesan ulang akan menggunakan '
                                    'harga dan stok terbaru. '
                                    'Transaksi sebelumnya tetap '
                                    'berstatus kedaluwarsa.',

                                background: AppColors.warningLight,

                                foreground: AppColors.warningDark,
                              ),

                              const SizedBox(height: 16),
                            ],

                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

        bottomNavigationBar: _bottomAction(order),
      ),
    );
  }
}
