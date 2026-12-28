import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../providers/customer_cart_provider.dart';

import 'customer_cash_payment_page.dart';
import 'customer_online_payment_page.dart';
import '../../theme/app_colors.dart';

import '../../widgets/catalog_card.dart';
import '../../widgets/checkout_components.dart';

class CustomerCheckoutPage extends StatefulWidget {
  final ApiService api;

  final Map<String, dynamic>? initialOrder;
  final String? initialPaymentMethod;

  const CustomerCheckoutPage({
    super.key,
    required this.api,
    this.initialOrder,
    this.initialPaymentMethod,
  });

  @override
  State<CustomerCheckoutPage> createState() => _CustomerCheckoutPageState();
}

class _CustomerCheckoutPageState extends State<CustomerCheckoutPage> {

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;

  final _nimController = TextEditingController();
  final _noteController = TextEditingController();

  TimeOfDay? _pickupTime;

  String _selectedPaymentMethod = 'cash';

  bool _loading = false;
  String? _error;
  String? _retryNotice;

  // Pesanan online yang sudah dibuat, tetapi belum berakhir.
  Map<String, dynamic>? _activeOnlineOrder;
  int? _activeEstimatedTotal;
  int? _retryOfOrderId;

  bool get _hasActiveOnlineOrder => _activeOnlineOrder != null;
  bool get _formLocked => _loading || _hasActiveOnlineOrder;

  @override
  void initState() {
    super.initState();

    final previous = widget.initialOrder;

    _nameController = TextEditingController(
      text: previous?['customer_name']?.toString() ?? widget.api.name,
    );

    if (previous != null) {
      // Pulihkan NBI dan catatan pesanan lama.

      _nimController.text = previous['nim']?.toString() ?? '';

      _noteController.text = previous['note']?.toString() ?? '';

      // Pulihkan waktu pengambilan.

      final match = RegExp(r'^(\d{1,2}):(\d{2})')
          .firstMatch(previous['pickup_time']?.toString() ?? '');

      if (match != null) {
        final hour = int.parse(match.group(1)!);

        final minute = int.parse(match.group(2)!);

        if (hour >= 0 && hour < 24 && minute >= 0 && minute < 60) {
          _pickupTime = TimeOfDay(hour: hour, minute: minute);
        }
      }

      // Identitas transaksi expired sebelumnya.

      _retryOfOrderId = int.tryParse(previous['id'].toString());

      // Pilihan metode pembayaran.

      _selectedPaymentMethod = widget.initialPaymentMethod == 'cash'
          ? 'cash'
          : 'midtrans';

      // Informasi kepada mahasiswa.

      _retryNotice =
          'Pesanan sebelumnya kedaluwarsa. '
          'Periksa harga, stok dan waktu pengambilan '
          'sebelum checkout ulang.';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _noteController.dispose();

    super.dispose();
  }

  // =====================================
  // FORMAT RUPIAH
  // =====================================

  String _rupiah(int value) {
    return 'Rp${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  }

  // =====================================
  // WAKTU PENGAMBILAN
  // =====================================

  String get _pickupLabel {
    final time = _pickupTime;

    if (time == null) return '';

    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  Future<void> _selectTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _pickupTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    if (!mounted || selected == null) return;

    setState(() {
      _pickupTime = selected;
    });
  }

  // =====================================
  // CHECKOUT PESANAN
  // =====================================

  Future<void> _checkout() async {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    if (_hasActiveOnlineOrder) {
      await _resumeOnlinePayment();
      return;
    }

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    if (_pickupTime == null) {
      setState(() {
        _error = 'Pilih waktu pengambilan terlebih dahulu.';
      });

      return;
    }

    final cart = context.read<CustomerCartProvider>();

    if (cart.isEmpty) {
      setState(() {
        _error = 'Keranjang masih kosong.';
      });

      return;
    }

    if (cart.items.length > 50) {
      setState(() {
        _error = 'Maksimal 50 baris produk per pesanan.';
      });

      return;
    }

    final estimatedTotal = cart.totalPrice;

    final paymentMethod = _selectedPaymentMethod;

    final payload = <String, dynamic>{
      'order': {
        'customer_name': _nameController.text.trim(),
        'nim': _nimController.text.trim(),
        'pickup_time': _pickupLabel,
        'payment_method': paymentMethod,
        'note': _noteController.text.trim(),
      },

      'items': cart.items.map((item) {
        return {
          'product_id': item.productId,
          'qty': item.quantity,
          'option_label': item.note,
        };
      }).toList(),
    };

    // ID transaksi expired membedakan percobaan baru dari yang lama.
    // Penanda ini hanya digunakan untuk fingerprint lokal, bukan payload API.
    final checkoutKey = cart.checkoutKeyFor({
      ...payload,
      if (_retryOfOrderId != null) '_retry_of_order': _retryOfOrderId,
    });

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Konfirmasi Pesanan'),
          content: Text(
            'Buat pesanan dengan estimasi total '
            '${_rupiah(estimatedTotal)}?\n\n'
            '${paymentMethod == 'cash' ? 'Pembayaran dilakukan melalui kasir kantin.' : 'Pembayaran dilakukan melalui Midtrans.'}'
            '\n\nHarga akhir mengikuti validasi server.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Buat Pesanan'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true || _loading) {
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await widget.api.request(
        'checkout_order',
        data: {'checkout_key': checkoutKey, ...payload},
      );

      if (result is! Map) {
        throw Exception('Respons pesanan tidak valid.');
      }

      final order = Map<String, dynamic>.from(result);

      final orderId = int.tryParse(order['id'].toString());

      final code = order['code']?.toString() ?? '';

      if (orderId == null ||
          orderId <= 0 ||
          code.isEmpty ||
          order['payment'] is! Map) {
        throw Exception('Konfirmasi pesanan belum dapat dibaca.');
      }

      if (!mounted) return;

      if (paymentMethod == 'midtrans') {
        setState(() {
          _activeOnlineOrder = order;
          _activeEstimatedTotal = estimatedTotal;
          _retryNotice =
              'Pesanan ${order['code']} sudah dibuat. '
              'Selesaikan pembayaran atau periksa statusnya.';
        });

        await _openActiveOnlinePayment(cart);
        return;
      }

      // =====================================
      // PEMBAYARAN CASH
      // =====================================

      cart.completeCheckout();

      setState(() {
        _loading = false;
      });

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => CustomerCashPaymentPage(
            api: widget.api,
            order: order,
            estimatedTotal: estimatedTotal,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && _loading) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =====================================
  // LANJUTKAN PEMBAYARAN ONLINE
  // =====================================

  Future<void> _resumeOnlinePayment() async {
    if (_loading || !_hasActiveOnlineOrder) return;
    final cart = context.read<CustomerCartProvider>();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _openActiveOnlinePayment(cart);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && _loading) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openActiveOnlinePayment(CustomerCartProvider cart) async {
    final order = _activeOnlineOrder!;
    final orderId = int.parse(order['id'].toString());

    final retryMethod = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => CustomerOnlinePaymentPage(
          api: widget.api,
          order: order,
          estimatedTotal: _activeEstimatedTotal,
        ),
      ),
    );

    if (!mounted) return;

    // Jangan mengandalkan hasil Navigator saja. Verifikasi status database.
    final latest = await widget.api.request(
      'customer_get_order_detail',
      data: {'order_id': orderId},
    );

    if (!mounted) return;

    if (latest is! Map ||
        latest['payment'] is! Map ||
        int.tryParse(latest['id'].toString()) != orderId) {
      throw Exception('Status pesanan belum dapat dipastikan.');
    }

    final updatedOrder = Map<String, dynamic>.from(latest);
    final payment = latest['payment'] as Map;
    final status = payment['status']?.toString();

    if (status == 'expired') {
      // Backend sudah membatalkan pesanan lama dan mengembalikan stok.
      // Form serta isi keranjang tetap dipertahankan.
      setState(() {
        _activeOnlineOrder = null;
        _activeEstimatedTotal = null;
        _retryOfOrderId = orderId;
        _selectedPaymentMethod = retryMethod == 'cash' ? 'cash' : 'midtrans';
        _loading = false;
        _error = null;
        _retryNotice =
            'Pembayaran sebelumnya kedaluwarsa. '
            'Silakan pilih metode pembayaran dan buat pesanan kembali.';
      });
      return;
    }

    if (status == 'paid') {
      cart.completeCheckout();
      setState(() {
        _activeOnlineOrder = null;
        _activeEstimatedTotal = null;
        _loading = false;
      });
      Navigator.of(context).pop();
      return;
    }

    // Pending atau status lain: jangan membuat order baru.
    // Checkout tetap tersedia untuk membuka pembayaran yang sama.
    setState(() {
      _activeOnlineOrder = updatedOrder;
      _loading = false;
      _retryNotice =
          'Pesanan ${updatedOrder['code']} sudah dibuat. '
          'Lanjutkan pembayaran atau periksa statusnya terlebih dahulu.';
    });
  }

  Future<void> _leaveActiveOrder(CustomerCartProvider cart) async {
    if (_loading || !_hasActiveOnlineOrder) return;
    final code = _activeOnlineOrder!['code'];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tinggalkan Checkout?'),
        content: Text(
          'Pesanan $code tetap tercatat dan belum dibatalkan. '
          'Kamu bisa melanjutkan pembayaran melalui menu Pesanan. '
          'Keranjang lokal akan dikosongkan. '
          'Jangan membuat pesanan pengganti sebelum statusnya jelas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kembali'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    cart.completeCheckout();
    setState(() {
      _activeOnlineOrder = null;
      _activeEstimatedTotal = null;
    });
    Navigator.of(context).pop();
  }

  
// =====================================
// SECTION CARD
// =====================================

Widget _section(
  String title,
  List<Widget> children,
) {
  const icons = <String, IconData>{
    'Informasi Pemesan':
        Icons.person_outline_rounded,

    'Ringkasan Pesanan':
        Icons.receipt_long_outlined,

    'Metode Pembayaran':
        Icons.account_balance_wallet_outlined,

    'Catatan Tambahan':
        Icons.edit_note_rounded,
  };

  return Padding(
    padding: const EdgeInsets.only(
      bottom: 16,
    ),

    child: CheckoutSection(
      title: title,

      icon: icons[title] ??
          Icons.info_outline_rounded,

      children: children,
    ),
  );
}

// =====================================
// INPUT DECORATION
// =====================================

InputDecoration _decoration(
  String label,
  IconData icon,
) {
  return InputDecoration(
    labelText: label,

    prefixIcon: Icon(
      icon,
      size: 22,
    ),
  );
}

// =====================================
// LABEL FORM
// =====================================

Widget _fieldLabel(String title) {
  return Padding(
    padding: const EdgeInsets.only(
      bottom: 8,
    ),

    child: Text(
      title,

      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

// =====================================
// INFORMASI PEMESAN
// =====================================

Widget _customerInformation() {
  return _section(
    'Informasi Pemesan',
    [
      // NAMA LENGKAP

      _fieldLabel('Nama Lengkap'),

      TextFormField(
        controller: _nameController,

        enabled: !_formLocked,

        maxLength: 100,

        textInputAction: TextInputAction.next,

        decoration: _decoration(
          'Nama mahasiswa',
          Icons.person_outline_rounded,
        ),

        validator: (value) {
          if (value == null ||
              value.trim().isEmpty) {
            return 'Nama wajib diisi.';
          }

          return null;
        },
      ),

      const SizedBox(height: 12),

      // NBI

      _fieldLabel('NBI / NIM'),

      TextFormField(
        controller: _nimController,

        enabled: !_formLocked,

        maxLength: 30,

        keyboardType: TextInputType.number,

        decoration: _decoration(
          'Masukkan NBI',
          Icons.badge_outlined,
        ),

        validator: (value) {
          if (value == null ||
              value.trim().isEmpty) {
            return 'NBI wajib diisi.';
          }

          if (!RegExp(r'^[0-9]+$')
              .hasMatch(value.trim())) {
            return 'NBI harus berupa angka.';
          }

          return null;
        },
      ),

      const SizedBox(height: 12),

      // WAKTU PENGAMBILAN

      _fieldLabel('Waktu Pengambilan'),

      Material(
        color: AppColors.surface,

        borderRadius:
            BorderRadius.circular(12),

        child: InkWell(
          onTap: _formLocked
              ? null
              : _selectTime,

          borderRadius:
              BorderRadius.circular(12),

          child: Container(
            padding: const EdgeInsets.all(16),

            decoration: BoxDecoration(
              borderRadius:
                  BorderRadius.circular(12),

              border: Border.all(
                color: _pickupTime == null
                    ? AppColors.border
                    : AppColors.primary,
              ),
            ),

            child: Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,

                  color: AppColors.primary,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    _pickupTime == null
                        ? 'Pilih waktu pengambilan'
                        : '$_pickupLabel WIB',

                    style: TextStyle(
                      color: _pickupTime == null
                          ? AppColors.textSecondary
                          : AppColors.primary,

                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                ),

                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),

      const SizedBox(height: 10),

      const Text(
        'Tentukan waktu pengambilan '
        'makanan hari ini.',

        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
          height: 1.5,
        ),
      ),
    ],
  );
}

// =====================================
// BARIS INFORMASI HARGA
// =====================================

Widget _priceRow(
  String label,
  String value, {
  bool bold = false,
  bool primary = false,
}) {
  return Row(
    crossAxisAlignment:
        CrossAxisAlignment.start,

    children: [
      Expanded(
        child: Text(
          label,

          style: TextStyle(
            color: bold
                ? AppColors.textPrimary
                : AppColors.textSecondary,

            fontSize: 13,

            fontWeight: bold
                ? FontWeight.w700
                : FontWeight.normal,
          ),
        ),
      ),

      const SizedBox(width: 12),

      Flexible(
        child: Text(
          value,

          textAlign: TextAlign.end,

          style: TextStyle(
            color: primary
                ? AppColors.primary
                : AppColors.textPrimary,

            fontSize: primary ? 20 : 14,

            fontWeight: bold
                ? FontWeight.w800
                : FontWeight.w500,
          ),
        ),
      ),
    ],
  );
}

// =====================================
// RINGKASAN PRODUK
// =====================================

Widget _summaryItem(
  CustomerCartItem item,
) {
  return Padding(
    padding: const EdgeInsets.symmetric(
      vertical: 8,
    ),

    child: Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        ClipRRect(
          borderRadius:
              BorderRadius.circular(12),

          child: CatalogImage(
            imageUrl: item.imageUrl,
            width: 54,
            height: 54,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                item.productName,

                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                '${item.quantity} × '
                '${_rupiah(item.price)}',

                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),

              if (item.note.isNotEmpty) ...[
                const SizedBox(height: 4),

                Text(
                  'Catatan: ${item.note}',

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(width: 8),

        Text(
          _rupiah(item.subtotal),

          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

// =====================================
// RINGKASAN PESANAN MULTI-STAND
// =====================================

Widget _orderSummary(
  CustomerCartProvider cart,
) {
  final groups = cart.groupedItems;

  return _section(
    'Ringkasan Pesanan',
    [
      Text(
        '${cart.totalQuantity} produk '
        'dari ${cart.totalStands} stand',

        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
        ),
      ),

      const SizedBox(height: 18),

      for (final entry in groups.entries) ...[
        if (entry.value.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),

            decoration: BoxDecoration(
              color: AppColors.background,

              borderRadius:
                  BorderRadius.circular(14),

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
                    const Icon(
                      Icons.storefront_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: Text(
                        entry.value.first.standName,

                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),

                const Divider(height: 24),

                for (final item in entry.value)
                  _summaryItem(item),

                const Divider(height: 24),

                _priceRow(
                  'Subtotal Stand',

                  _rupiah(
                    cart.subtotalForStand(
                      entry.key,
                    ),
                  ),

                  bold: true,
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
        ],
      ],

      const Divider(height: 20),

      _priceRow(
        'Total Pesanan',
        _rupiah(cart.totalPrice),
        bold: true,
        primary: true,
      ),
    ],
  );
}

// =====================================
// PAYMENT OPTION
// =====================================

Widget _paymentOption({
  required String value,
  required String title,
  required String description,
  required IconData icon,
}) {
  final selected =
      _selectedPaymentMethod == value;

  return Material(
    color: selected
        ? AppColors.primarySoft
        : AppColors.surface,

    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.circular(16),

      side: BorderSide(
        color: selected
            ? AppColors.primary
            : AppColors.border,

        width: selected ? 1.5 : 1,
      ),
    ),

    child: InkWell(
      borderRadius:
          BorderRadius.circular(16),

      onTap: _formLocked
          ? null
          : () {
              setState(() {
                _selectedPaymentMethod = value;
              });
            },

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,

              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primary
                    : AppColors.background,

                borderRadius:
                    BorderRadius.circular(14),
              ),

              child: Icon(
                icon,

                color: selected
                    ? Colors.white
                    : AppColors.primary,

                size: 25,
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Text(
                    title,

                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    description,

                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 10),

            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,

              color: selected
                  ? AppColors.primary
                  : AppColors.textDisabled,
            ),
          ],
        ),
      ),
    ),
  );
}

// =====================================
// INFORMATION NOTICE
// =====================================

Widget _notice({
  required String message,
  required IconData icon,
  required Color background,
  required Color foreground,
}) {
  return Container(
    width: double.infinity,

    padding: const EdgeInsets.all(14),

    decoration: BoxDecoration(
      color: background,

      borderRadius:
          BorderRadius.circular(14),
    ),

    child: Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        Icon(
          icon,
          color: foreground,
          size: 22,
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            message,

            style: TextStyle(
              color: foreground,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );
}

// =====================================
// METODE PEMBAYARAN
// =====================================

Widget _paymentMethod() {
  return _section(
    'Metode Pembayaran',
    [
      const Text(
        'Pilih metode pembayaran '
        'yang ingin kamu gunakan.',

        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
          height: 1.5,
        ),
      ),

      const SizedBox(height: 16),

      _paymentOption(
        value: 'cash',
        title: 'Bayar Tunai',
        description:
            'Lakukan pembayaran langsung '
            'di kasir kantin.',

        icon: Icons.payments_outlined,
      ),

      const SizedBox(height: 12),

      _paymentOption(
        value: 'midtrans',
        title: 'Pembayaran Online',
        description:
            'Pilih metode yang tersedia '
            'melalui Midtrans.',

        icon: Icons.qr_code_rounded,
      ),

      const SizedBox(height: 16),

      if (_selectedPaymentMethod == 'midtrans')
        _notice(
          message:
              'Kamu akan diarahkan ke halaman '
              'Midtrans untuk memilih metode '
              'dan menyelesaikan pembayaran. '
              'Saat ini menggunakan mode Sandbox.',

          icon: Icons.shield_outlined,

          background: AppColors.infoLight,

          foreground: AppColors.infoDark,
        )
      else
        _notice(
          message:
              'Tunjukkan kode pesanan kepada kasir '
              'untuk melakukan pembayaran. '
              'Pesanan diproses setelah pembayaran '
              'dikonfirmasi.',

          icon: Icons.info_outline_rounded,

          background: AppColors.primarySoft,

          foreground: AppColors.primaryDark,
        ),
    ],
  );
}

// =====================================
// CATATAN TAMBAHAN
// =====================================

Widget _additionalNote() {
  return _section(
    'Catatan Tambahan',
    [
      const Text(
        'Tambahkan informasi khusus '
        'untuk keseluruhan pesanan (opsional).',

        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
          height: 1.5,
        ),
      ),

      const SizedBox(height: 14),

      TextFormField(
        controller: _noteController,

        enabled: !_formLocked,

        maxLines: 3,

        maxLength: 1000,

        decoration: const InputDecoration(
          hintText:
              'Tulis catatan tambahan di sini...',
        ),
      ),
    ],
  );
}

// =====================================
// PESANAN ONLINE YANG MASIH AKTIF
// =====================================

Widget _activeOrderCard() {
  final order = _activeOnlineOrder!;

  final code =
      order['code']?.toString() ?? '-';

  return _section(
    'Pembayaran Pesanan',
    [
      Center(
        child: Container(
          width: 78,
          height: 78,

          decoration: const BoxDecoration(
            color: AppColors.warningLight,
            shape: BoxShape.circle,
          ),

          child: const Icon(
            Icons.pending_actions_rounded,
            color: AppColors.warningDark,
            size: 38,
          ),
        ),
      ),

      const SizedBox(height: 18),

      const Center(
        child: Text(
          'Pesanan sudah dibuat',

          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),

      const SizedBox(height: 8),

      Center(
        child: SelectableText(
          code,

          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      const SizedBox(height: 16),

      const Text(
        'Selesaikan pembayaran atau periksa '
        'status transaksi sebelumnya. '
        'Kamu tidak perlu membuat pesanan baru.',

        textAlign: TextAlign.center,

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
// TOTAL PEMBAYARAN DARI SERVER
// =====================================

int? _activeServerTotal() {
  final order = _activeOnlineOrder;

  if (order == null) return null;

  final payment = order['payment'];

  final value = payment is Map
      ? payment['amount'] ?? order['total']
      : order['total'];

  final amount = num.tryParse(
    value.toString(),
  );

  if (amount == null ||
      !amount.isFinite ||
      amount < 0) {
    return null;
  }

  return amount.round();
}

// =====================================
// BOTTOM CHECKOUT
// =====================================

Widget _bottomSummary(
  CustomerCartProvider cart,
) {
  final actualTotal = _activeServerTotal();

  final total = actualTotal ??
      (_hasActiveOnlineOrder
          ? _activeEstimatedTotal ??
              cart.totalPrice
          : cart.totalPrice);

  return CheckoutTotalBar(
    total: _rupiah(total),

    title: actualTotal != null
        ? 'Total Pembayaran'
        : 'Estimasi Total',

    description: _hasActiveOnlineOrder
        ? 'Transaksi sebelumnya'
        : 'Harga akhir mengikuti server',

    buttonText: _hasActiveOnlineOrder
        ? 'Lanjutkan Pembayaran'
        : 'Buat Pesanan',

    icon: _hasActiveOnlineOrder
        ? Icons.payments_outlined
        : Icons.receipt_long_outlined,

    loading: _loading,

    onPressed: _loading ||
            (cart.isEmpty &&
                !_hasActiveOnlineOrder)
        ? null
        : _checkout,
  );
}

// =====================================
// ERROR CHECKOUT
// =====================================

Widget _errorMessage() {
  return _notice(
    message:
        '${_error ?? ''}\n\n'
        'Jika koneksi terputus saat checkout, '
        'coba kembali menggunakan data yang sama. '
        'Periksa pesanan sebelumnya sebelum '
        'membuat transaksi baru.',

    icon: Icons.error_outline_rounded,

    background: AppColors.errorLight,

    foreground: AppColors.error,
  );
}

// =====================================
// BUILD PAGE
// =====================================

@override
Widget build(BuildContext context) {
  final cart =
      context.watch<CustomerCartProvider>();

  final isEmpty =
      cart.isEmpty && !_hasActiveOnlineOrder;

  return PopScope(
    canPop: !_formLocked,

    child: Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        automaticallyImplyLeading:
            !_formLocked,

        title: const Text('Checkout'),

        actions: [
          if (_hasActiveOnlineOrder &&
              !_loading)
            TextButton.icon(
              onPressed: () =>
                  _leaveActiveOrder(cart),

              icon: const Icon(
                Icons.logout_rounded,
                size: 18,
              ),

              label: const Text('Keluar'),
            ),

          const SizedBox(width: 8),
        ],
      ),

      body: isEmpty

          ? const Center(
              child: Text(
                'Keranjang masih kosong.',
              ),
            )

          : ListView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior
                      .onDrag,

              padding: const EdgeInsets.all(16),

              children: [
                Center(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(
                      maxWidth: 900,
                    ),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        CheckoutSteps(
                          activeStep:
                              _hasActiveOnlineOrder
                                  ? 2
                                  : 1,
                        ),

                        const SizedBox(height: 24),

                        Text(
                          _hasActiveOnlineOrder
                              ? 'Selesaikan Pembayaran'
                              : 'Lengkapi Pesanan',

                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          _hasActiveOnlineOrder
                              ? 'Lanjutkan transaksi '
                                  'yang sudah dibuat.'
                              : 'Periksa kembali informasi '
                                  'dan pesanan sebelum '
                                  'melakukan pembayaran.',

                          style: const TextStyle(
                            color:
                                AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 24),

                        // PAYMENT RETRY NOTICE

                        if (_retryNotice != null) ...[
                          _notice(
                            message: _retryNotice!,

                            icon:
                                Icons.info_outline_rounded,

                            background:
                                AppColors.warningLight,

                            foreground:
                                AppColors.warningDark,
                          ),

                          const SizedBox(height: 16),
                        ],

                        // TRANSAKSI SUDAH DIBUAT

                        if (_hasActiveOnlineOrder)
                          _activeOrderCard()

                        // FORM CHECKOUT

                        else
                          Form(
                            key: _formKey,

                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,

                              children: [
                                _customerInformation(),

                                _orderSummary(cart),

                                _paymentMethod(),

                                _additionalNote(),
                              ],
                            ),
                          ),

                        // ERROR MESSAGE

                        if (_error != null) ...[
                          _errorMessage(),

                          const SizedBox(height: 16),
                        ],

                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
              ],
            ),

      bottomNavigationBar: isEmpty
          ? null
          : _bottomSummary(cart),
    ),
  );
}
}

