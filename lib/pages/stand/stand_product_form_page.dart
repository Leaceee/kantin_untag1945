import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/api_service.dart';
import '../../utils/product_image_url.dart';
import '../../theme/app_colors.dart';
import '../../widgets/checkout_components.dart';

class StandProductFormPage extends StatefulWidget {
  final ApiService api;
  final Map<String, dynamic>? product;

  const StandProductFormPage({super.key, required this.api, this.product});

  @override
  State<StandProductFormPage> createState() => _StandProductFormPageState();
}

class _StandProductFormPageState extends State<StandProductFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _price = TextEditingController();
  final _cost = TextEditingController();
  final _stock = TextEditingController();
  final _category = TextEditingController();
  final _description = TextEditingController();
  final _image = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  Uint8List? _selectedImage;

  bool _picking = false;
  bool _loading = false;
  bool _available = true;

  String _type = 'food';
  String? _error;

  bool get _isEdit => widget.product != null;

  bool get _locked => _loading || _picking;

  bool get _stockLocked => _isEdit && widget.product!['stock'] == null;

  bool get _hasImage => _selectedImage != null || _image.text.isNotEmpty;

  // =====================================
  // HELPER DATA
  // =====================================

  String _integerText(dynamic value) {
    if (value == null) return '';

    return num.tryParse(value.toString())?.round().toString() ?? '';
  }

  bool _bool(dynamic value) {
    return value == true ||
        value == 1 ||
        value == '1' ||
        value.toString().toLowerCase() == 'true';
  }

  String _rupiah(num value) {
    return 'Rp${value.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
  }

  // =====================================
  // INITIAL DATA
  // =====================================

  @override
  void initState() {
    super.initState();

    final product = widget.product;

    if (product != null) {
      _name.text = product['name']?.toString() ?? '';

      _price.text = _integerText(product['price']);

      _cost.text = _integerText(product['cost_price']);

      _stock.text = _integerText(product['stock']);

      _category.text = product['category']?.toString() ?? '';

      _description.text = product['description']?.toString() ?? '';

      _image.text = product['image_url']?.toString() ?? '';

      _type = product['type'] == 'drink' ? 'drink' : 'food';

      _available = _bool(product['is_available']);
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _price,
      _cost,
      _stock,
      _category,
      _description,
      _image,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  // =====================================
  // MESSAGE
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
  // PILIH FOTO PRODUK
  // =====================================

  Future<void> _pickImage() async {
    if (_locked) return;

    setState(() {
      _picking = true;
    });

    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
        requestFullMetadata: false,
      );

      if (image == null) return;

      final size = await image.length();

      if (size > 5 * 1024 * 1024) {
        throw Exception('Ukuran gambar maksimal 5 MB.');
      }

      final bytes = await image.readAsBytes();

      if (bytes.isEmpty) {
        throw Exception('File gambar kosong.');
      }

      if (!mounted) return;

      setState(() {
        _selectedImage = bytes;
        _error = null;
      });
    } catch (e) {
      _message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _picking = false;
        });
      }
    }
  }

  // =====================================
  // HAPUS FOTO
  // =====================================

  void _removeImage() {
    if (_locked) return;

    setState(() {
      _selectedImage = null;
      _image.clear();
    });
  }

  // =====================================
  // UPLOAD FOTO KE BACKEND
  // =====================================

  Future<String> _uploadImage() async {
    final bytes = _selectedImage;

    // Gunakan foto sebelumnya jika tidak
    // memilih foto baru.

    if (bytes == null) {
      return _image.text.trim();
    }

    final result = await widget.api.request(
      'stand_upload_product_image',
      data: {'image_base64': base64Encode(bytes)},
    );

    final imageUrl = result['image_url']?.toString();

    if (imageUrl == null || imageUrl.trim().isEmpty) {
      throw Exception('Upload gambar gagal.');
    }

    return imageUrl;
  }

  // =====================================
  // SIMPAN PRODUK
  // =====================================

  Future<void> _save() async {
    if (_locked) return;

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Upload foto terlebih dahulu.

      final imageUrl = await _uploadImage();

      if (!mounted) return;

      // Simpan URL agar tidak upload ulang
      // apabila penyimpanan produk gagal.

      setState(() {
        _image.text = imageUrl;
        _selectedImage = null;
      });

      final data = <String, dynamic>{
        'name': _name.text.trim(),
        'price': int.parse(_price.text.trim()),
        'cost_price': int.tryParse(_cost.text.trim()),
        'category': _category.text.trim(),
        'type': _type,
        'description': _description.text.trim(),
        'image_url': imageUrl,
        'is_available': _available,
        'stock': int.tryParse(_stock.text.trim()),
      };

      if (_isEdit) {
        data['product_id'] = int.parse(widget.product!['id'].toString());
      }

      await widget.api.request(
        _isEdit ? 'stand_update_product' : 'stand_create_product',

        data: data,
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });

      _message(_error!);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =====================================
  // INPUT LABEL
  // =====================================

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),

      child: Text(
        label,

        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // =====================================
  // TEXT FIELD COMPONENT
  // =====================================

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool required = false,
    bool numeric = false,
    bool enabled = true,
    int maxLines = 1,
    int? maxLength,
    String? helper,
    String? prefix,
    int min = 0,
    int max = 9999999999,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _fieldLabel(label),

          TextFormField(
            controller: controller,

            enabled: !_locked && enabled,

            maxLines: maxLines,

            maxLength: maxLength,

            keyboardType: numeric
                ? TextInputType.number
                : maxLines > 1
                ? TextInputType.multiline
                : TextInputType.text,

            textInputAction: maxLines > 1
                ? TextInputAction.newline
                : TextInputAction.next,

            inputFormatters: numeric
                ? [
                    FilteringTextInputFormatter.digitsOnly,

                    LengthLimitingTextInputFormatter(10),
                  ]
                : [],

            decoration: InputDecoration(
              hintText: hint ?? label,

              helperText: helper,

              helperMaxLines: 3,

              prefixText: prefix,

              prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 21),
            ),

            validator: (value) {
              final text = value?.trim() ?? '';

              if (required && text.isEmpty) {
                return 'Wajib diisi.';
              }

              if (numeric && text.isNotEmpty) {
                final number = int.tryParse(text);

                if (number == null || number < min || number > max) {
                  return 'Nominal atau jumlah tidak valid.';
                }
              }

              return null;
            },
          ),
        ],
      ),
    );
  }

  // =====================================
  // HEADER
  // =====================================

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          _isEdit ? 'Perbarui Menu' : 'Buat Menu Baru',

          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          _isEdit
              ? 'Perbarui informasi, harga, dan stok produkmu.'
              : 'Lengkapi informasi menu yang ingin kamu jual.',

          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  // =====================================
  // IMAGE ERROR
  // =====================================

  Widget _imageError() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 50,
            color: AppColors.textSecondary,
          ),

          SizedBox(height: 10),

          Text(
            'Foto gagal dimuat',

            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // =====================================
  // EMPTY IMAGE
  // =====================================

  Widget _emptyImage() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,

      children: [
        Icon(
          Icons.add_photo_alternate_outlined,
          color: AppColors.primary,
          size: 58,
        ),

        SizedBox(height: 14),

        Text(
          'Tambahkan Foto Produk',

          textAlign: TextAlign.center,

          style: TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Pilih foto dari galeri atau file',

          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),

        SizedBox(height: 5),

        Text(
          'JPG, PNG, WEBP • Maksimal 5 MB',

          style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      ],
    );
  }

  // =====================================
  // IMAGE PREVIEW
  // =====================================

  Widget _imagePreview() {
    return GestureDetector(
      onTap: _locked ? null : _pickImage,

      child: Container(
        width: double.infinity,
        height: 235,

        clipBehavior: Clip.antiAlias,

        decoration: BoxDecoration(
          color: AppColors.primarySoft,

          borderRadius: BorderRadius.circular(18),

          border: Border.all(color: AppColors.border),
        ),

        child: Stack(
          fit: StackFit.expand,

          children: [
            if (_selectedImage != null)
              Image.memory(
                _selectedImage!,

                fit: BoxFit.cover,

                errorBuilder: (context, error, stackTrace) {
                  return _imageError();
                },
              )
            else if (_image.text.isNotEmpty)
              Image.network(
                resolveProductImage(_image.text),

                fit: BoxFit.cover,

                loadingBuilder: (context, child, progress) {
                  if (progress == null) {
                    return child;
                  }

                  return const Center(child: CircularProgressIndicator());
                },

                errorBuilder: (context, error, stackTrace) {
                  return _imageError();
                },
              )
            else
              _emptyImage(),

            if (_hasImage) ...[
              Positioned(
                top: 12,
                right: 12,

                child: IconButton(
                  tooltip: 'Hapus Foto',

                  onPressed: _locked ? null : _removeImage,

                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                  ),

                  icon: const Icon(Icons.close_rounded),
                ),
              ),

              Positioned(
                left: 12,
                bottom: 12,

                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),

                  decoration: BoxDecoration(
                    color: Colors.black54,

                    borderRadius: BorderRadius.circular(10),
                  ),

                  child: const Text(
                    'Preview Foto',

                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ],

            if (_picking)
              Container(
                color: Colors.black26,

                child: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // FOTO PRODUK SECTION
  // =====================================

  Widget _photoSection() {
    return CheckoutSection(
      title: 'Foto Produk',

      icon: Icons.image_outlined,

      children: [
        _imagePreview(),

        const SizedBox(height: 14),

        SizedBox(
          width: double.infinity,

          child: OutlinedButton.icon(
            onPressed: _locked ? null : _pickImage,

            icon: const Icon(Icons.photo_library_outlined),

            label: Text(
              _picking
                  ? 'Membuka Galeri...'
                  : _hasImage
                  ? 'Ganti Foto Produk'
                  : 'Pilih dari Galeri',
            ),
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'Gunakan foto yang jelas agar mahasiswa '
          'lebih mudah mengenali produkmu.',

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
  // PRODUCT TYPE OPTION
  // =====================================

  Widget _typeOption({
    required String value,
    required String title,
    required IconData icon,
  }) {
    final selected = _type == value;

    return Material(
      color: selected ? AppColors.primarySoft : AppColors.surface,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),

        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,

          width: selected ? 1.5 : 1,
        ),
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(16),

        onTap: _locked
            ? null
            : () {
                setState(() {
                  _type = value;
                });
              },

        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),

          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,

                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.background,

                  borderRadius: BorderRadius.circular(14),
                ),

                child: Icon(
                  icon,

                  color: selected ? Colors.white : AppColors.textSecondary,

                  size: 25,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                title,

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: selected ? AppColors.primary : AppColors.textSecondary,

                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 8),

              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,

                color: selected ? AppColors.primary : AppColors.textDisabled,

                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // PRODUCT TYPE SELECTOR
  // =====================================

  Widget _typeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        _fieldLabel('Tipe Produk'),

        Row(
          children: [
            Expanded(
              child: _typeOption(
                value: 'food',

                title: 'Makanan',

                icon: Icons.restaurant_rounded,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _typeOption(
                value: 'drink',

                title: 'Minuman',

                icon: Icons.local_drink_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // =====================================
  // INFORMASI PRODUK
  // =====================================

  Widget _informationSection() {
    return CheckoutSection(
      title: 'Informasi Produk',

      icon: Icons.restaurant_menu_rounded,

      children: [
        _field(
          _name,
          'Nama Produk',
          Icons.fastfood_outlined,
          required: true,
          maxLength: 100,
          hint: 'Contoh: Mie Ayam',
        ),

        _typeSelector(),

        const SizedBox(height: 20),

        _field(
          _category,
          'Kategori Produk',
          Icons.category_outlined,
          required: true,
          maxLength: 50,
          hint: 'Contoh: Mie dan Bakso',
        ),

        _field(
          _description,
          'Deskripsi Produk',
          Icons.description_outlined,
          maxLines: 4,
          maxLength: 1000,
          hint: 'Jelaskan isi atau keunggulan produk...',
        ),
      ],
    );
  }

  // =====================================
  // ESTIMASI LABA KOTOR
  // =====================================

  Widget _profitCard() {
    return AnimatedBuilder(
      animation: Listenable.merge([_price, _cost]),

      builder: (context, child) {
        final price = int.tryParse(_price.text);

        final cost = int.tryParse(_cost.text);

        final valid = price != null && price > 0 && cost != null && cost >= 0;

        final profit = (price ?? 0) - (cost ?? 0);

        final margin = valid ? profit / price * 100 : 0.0;

        final color = !valid
            ? AppColors.textSecondary
            : profit < 0
            ? AppColors.error
            : AppColors.successDark;

        final background = !valid
            ? AppColors.background
            : profit < 0
            ? AppColors.errorLight
            : AppColors.successLight;

        return Container(
          width: double.infinity,

          padding: const EdgeInsets.all(18),

          decoration: BoxDecoration(
            color: background,

            borderRadius: BorderRadius.circular(16),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Row(
                children: [
                  Icon(Icons.analytics_outlined, color: color, size: 22),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      'Estimasi Laba Kotor',

                      style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              if (!valid)
                Text(
                  'Isi harga jual dan harga modal '
                  'untuk menghitung keuntungan.',

                  style: TextStyle(color: color, fontSize: 13, height: 1.5),
                )
              else ...[
                FittedBox(
                  fit: BoxFit.scaleDown,

                  alignment: Alignment.centerLeft,

                  child: Text(
                    _rupiah(profit),

                    style: TextStyle(
                      color: color,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  'Margin laba kotor: '
                  '${margin.toStringAsFixed(2).replaceAll('.', ',')}%',

                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                if (profit >= 0 && price > 0) ...[
                  const SizedBox(height: 18),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),

                    child: LinearProgressIndicator(
                      value: (profit / price).clamp(0.0, 1.0).toDouble(),

                      minHeight: 10,

                      color: AppColors.success,

                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.22,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 16,
                    runSpacing: 8,

                    children: [
                      _legend(
                        'Modal',
                        AppColors.primary.withValues(alpha: 0.22),
                      ),

                      _legend('Laba Kotor', AppColors.success),
                    ],
                  ),
                ],

                const SizedBox(height: 14),

                Text(
                  profit < 0
                      ? 'Harga jual lebih rendah '
                            'daripada harga modal.'
                      : 'Belum termasuk biaya operasional '
                            'dan biaya transaksi.',

                  style: TextStyle(color: color, fontSize: 11, height: 1.5),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _legend(String title, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Container(
          width: 10,
          height: 10,

          decoration: BoxDecoration(
            color: color,

            borderRadius: BorderRadius.circular(3),
          ),
        ),

        const SizedBox(width: 6),

        Text(
          title,

          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      ],
    );
  }

  // =====================================
  // HARGA PRODUK
  // =====================================

  Widget _priceSection() {
    return CheckoutSection(
      title: 'Harga & Keuntungan',

      icon: Icons.account_balance_wallet_outlined,

      children: [
        _field(
          _price,
          'Harga Jual',
          Icons.sell_outlined,
          required: true,
          numeric: true,
          min: 1,
          prefix: 'Rp ',
          hint: '13000',
        ),

        _field(
          _cost,
          'Harga Modal (opsional)',
          Icons.calculate_outlined,
          numeric: true,
          prefix: 'Rp ',
          hint: '8000',
        ),

        _profitCard(),
      ],
    );
  }

  // =====================================
  // STOCK NOTICE
  // =====================================

  Widget _stockNotice() {
    return AnimatedBuilder(
      animation: _stock,

      builder: (context, child) {
        final stock = int.tryParse(_stock.text);

        final String message;
        final Color color;
        final Color background;
        final IconData icon;

        if (_stockLocked) {
          message =
              'Produk ini menggunakan stok yang '
              'tidak dilacak. Pengaturan tersebut '
              'tidak dapat diubah melalui form edit.';

          color = AppColors.infoDark;
          background = AppColors.infoLight;
          icon = Icons.info_outline_rounded;
        } else if (_stock.text.isEmpty) {
          message =
              'Stok tidak dilacak. Produk dapat '
              'dipesan selama tersedia.';

          color = AppColors.infoDark;
          background = AppColors.infoLight;
          icon = Icons.all_inclusive_rounded;
        } else if (stock == 0) {
          message =
              'Stok habis. Produk tidak dapat '
              'dipesan sampai stok ditambahkan.';

          color = AppColors.error;
          background = AppColors.errorLight;
          icon = Icons.warning_amber_rounded;
        } else if (stock != null && stock > 0) {
          message = 'Stok tersedia: $stock pcs.';

          color = AppColors.successDark;
          background = AppColors.successLight;
          icon = Icons.inventory_2_outlined;
        } else {
          message = 'Jumlah stok belum valid.';

          color = AppColors.error;
          background = AppColors.errorLight;
          icon = Icons.error_outline_rounded;
        }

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
              Icon(icon, color: color, size: 21),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  message,

                  style: TextStyle(color: color, fontSize: 12, height: 1.5),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =====================================
  // AVAILABILITY SWITCH
  // =====================================

  Widget _availabilitySwitch() {
    return Container(
      decoration: BoxDecoration(
        color: _available ? AppColors.primarySoft : AppColors.background,

        borderRadius: BorderRadius.circular(16),
      ),

      child: SwitchListTile(
        contentPadding: const EdgeInsets.all(14),

        title: const Text(
          'Tersedia untuk dijual',

          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),

          child: Text(
            _available
                ? 'Produk diizinkan untuk dijual '
                      'jika stok tersedia dan stand buka.'
                : 'Produk sementara tidak dapat dipesan.',

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ),

        value: _available,

        activeThumbColor: AppColors.primary,

        onChanged: _locked
            ? null
            : (value) {
                setState(() {
                  _available = value;
                });
              },
      ),
    );
  }

  // =====================================
  // STOK DAN KETERSEDIAAN
  // =====================================

  Widget _stockSection() {
    return CheckoutSection(
      title: 'Stok & Ketersediaan',

      icon: Icons.inventory_2_outlined,

      children: [
        _field(
          _stock,
          'Jumlah Stok',
          Icons.numbers_rounded,

          numeric: true,

          max: 4294967295,

          required: _isEdit && widget.product!['stock'] != null,

          enabled: !_stockLocked,

          hint: 'Contoh: 20',

          helper:
              'Kosong = stok tidak dilacak. '
              '0 = stok habis.',
        ),

        _stockNotice(),

        const SizedBox(height: 20),

        _availabilitySwitch(),
      ],
    );
  }

  // =====================================
  // ERROR MESSAGE
  // =====================================

  Widget _errorMessage() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.errorLight,

        borderRadius: BorderRadius.circular(14),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.error),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              _error ?? '',

              style: const TextStyle(
                color: AppColors.error,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // BOTTOM SAVE BUTTON
  // =====================================

  Widget _bottomSaveButton() {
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

              child: SizedBox(
                width: double.infinity,
                height: 54,

                child: ElevatedButton.icon(
                  onPressed: _locked ? null : _save,

                  icon: _loading
                      ? const SizedBox(
                          width: 21,
                          height: 21,

                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(_isEdit ? Icons.save_outlined : Icons.add_rounded),

                  label: Text(
                    _loading
                        ? 'Menyimpan Produk...'
                        : _isEdit
                        ? 'Simpan Perubahan'
                        : 'Tambah Produk',

                    style: const TextStyle(fontWeight: FontWeight.w700),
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
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // RESPONSIVE FORM CONTENT
  // =====================================

  Widget _formContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 850;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _header(),

            const SizedBox(height: 24),

            if (isDesktop)
              // DESKTOP / WEB
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _photoSection(),

                        const SizedBox(height: 18),

                        _stockSection(),
                      ],
                    ),
                  ),

                  const SizedBox(width: 20),

                  Expanded(
                    child: Column(
                      children: [
                        _informationSection(),

                        const SizedBox(height: 18),

                        _priceSection(),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              // MOBILE

              _photoSection(),

              const SizedBox(height: 18),

              _informationSection(),

              const SizedBox(height: 18),

              _priceSection(),

              const SizedBox(height: 18),

              _stockSection(),
            ],

            if (_error != null) ...[
              const SizedBox(height: 20),

              _errorMessage(),
            ],

            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_locked,

      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          backgroundColor: AppColors.surface,

          foregroundColor: AppColors.textPrimary,

          automaticallyImplyLeading: !_locked,

          title: Text(_isEdit ? 'Edit Produk' : 'Tambah Produk'),
        ),

        body: Form(
          key: _formKey,

          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

            padding: const EdgeInsets.all(16),

            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),

                  child: _formContent(),
                ),
              ),
            ],
          ),
        ),

        bottomNavigationBar: _bottomSaveButton(),
      ),
    );
  }
}
