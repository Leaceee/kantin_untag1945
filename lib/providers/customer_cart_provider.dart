import 'package:flutter/foundation.dart';

import 'dart:convert';
import 'dart:math';

// =====================================
// HELPER PRODUK
// =====================================

bool customerBool(dynamic value) {
  return value == true || value == 1 || value == '1';
}

bool customerProductAvailable(
  Map<String, dynamic> product, {
  bool standOpen = true,
}) {
  final active =
      product['is_active'] == null || customerBool(product['is_active']);

  final available =
      product['is_available'] == null || customerBool(product['is_available']);

  final stock = product['stock'];

  final inStock = stock == null || (num.tryParse(stock.toString()) ?? 0) > 0;

  return standOpen && active && available && inStock;
}

int customerProductLimit(Map<String, dynamic> product) {
  final stock = product['stock'];

  if (stock == null) return 99;

  final quantity = num.tryParse(stock.toString()) ?? 0;

  return quantity.toInt().clamp(0, 99).toInt();
}

// =====================================
// MODEL ITEM KERANJANG
// =====================================

class CustomerCartItem {
  final int productId;
  final int standId;

  final String productName;
  final String standName;
  final String imageUrl;
  final String note;

  final int price;
  final int quantity;
  final int? stock;

  const CustomerCartItem({
    required this.productId,
    required this.standId,
    required this.productName,
    required this.standName,
    required this.imageUrl,
    required this.note,
    required this.price,
    required this.quantity,
    required this.stock,
  });

  int get subtotal => price * quantity;

  CustomerCartItem copyWith({int? quantity}) {
    return CustomerCartItem(
      productId: productId,
      standId: standId,
      productName: productName,
      standName: standName,
      imageUrl: imageUrl,
      note: note,
      price: price,
      quantity: quantity ?? this.quantity,
      stock: stock,
    );
  }
}

// =====================================
// CUSTOMER CART PROVIDER
// =====================================

class CustomerCartProvider extends ChangeNotifier {
  final List<CustomerCartItem> _items = [];

  List<CustomerCartItem> get items => List.unmodifiable(_items);

  int get totalQuantity => _items.fold(0, (sum, item) => sum + item.quantity);

  int get totalPrice => _items.fold(0, (sum, item) => sum + item.subtotal);

  int get totalStands => _items.map((item) => item.standId).toSet().length;

  bool get isEmpty => _items.isEmpty;

  // Jumlah produk yang sama dalam keranjang,
  // termasuk produk dengan catatan berbeda.

  int quantityFor(int productId) {
    return _items
        .where((item) => item.productId == productId)
        .fold(0, (sum, item) => sum + item.quantity);
  }

  // =====================================
  // TAMBAH PRODUK
  // =====================================

  void addProduct({
    required Map<String, dynamic> product,
    required int quantity,
    String note = '',
    bool standOpen = true,
  }) {
    final productId = int.tryParse(product['id'].toString());

    final standId = int.tryParse(product['stand_id'].toString());

    final price = num.tryParse(product['price'].toString());

    if (productId == null ||
        productId < 1 ||
        standId == null ||
        standId < 1 ||
        price == null ||
        !price.isFinite ||
        price <= 0 ||
        price != price.round()) {
      throw Exception('Data produk tidak valid.');
    }

    if (!customerProductAvailable(product, standOpen: standOpen)) {
      throw Exception('Produk tidak tersedia.');
    }

    if (quantity < 1) {
      throw Exception('Jumlah produk tidak valid.');
    }

    final cleanNote = note.trim();

    if (cleanNote.runes.length > 50) {
      throw Exception('Catatan maksimal 50 karakter.');
    }

    final limit = customerProductLimit(product);
    final existingQuantity = quantityFor(productId);

    if (existingQuantity + quantity > limit) {
      throw Exception('Jumlah produk melebihi batas yang tersedia.');
    }

    final item = CustomerCartItem(
      productId: productId,
      standId: standId,
      productName: product['name'].toString(),
      standName:
          product['stand_name']?.toString() ??
          'Stand ${product['stand_number'] ?? standId}',
      imageUrl: product['image_url']?.toString() ?? '',
      note: cleanNote,
      price: price.round(),
      quantity: quantity,
      stock: product['stock'] == null
          ? null
          : int.tryParse(product['stock'].toString()),
    );

    // Produk dengan ID dan catatan sama digabung.
    // Catatan berbeda tetap menjadi item terpisah.

    final index = _items.indexWhere(
      (existing) =>
          existing.productId == productId && existing.note == cleanNote,
    );

    if (index >= 0) {
      _items[index] = item.copyWith(
        quantity: _items[index].quantity + quantity,
      );
    } else {
      _items.add(item);
    }

    notifyListeners();
  }

  // =====================================
  // KELOMPOKKAN BERDASARKAN STAND
  // =====================================

  Map<int, List<CustomerCartItem>> get groupedItems {
    final result = <int, List<CustomerCartItem>>{};

    for (final item in _items) {
      result.putIfAbsent(item.standId, () => []).add(item);
    }

    return result;
  }

  // =====================================
  // BATAS JUMLAH PRODUK
  // =====================================

  int maxQuantityForItem(CustomerCartItem item) {
    int limit = 99;

    for (final existing in _items) {
      if (existing.productId == item.productId &&
          existing.stock != null &&
          existing.stock! < limit) {
        limit = existing.stock!;
      }
    }

    final otherQuantity = quantityFor(item.productId) - item.quantity;

    return (limit - otherQuantity).clamp(0, 99).toInt();
  }

  // =====================================
  // UBAH JUMLAH PRODUK
  // =====================================

  void updateQuantity({
    required int productId,
    required String note,
    required int quantity,
  }) {
    final index = _items.indexWhere(
      (item) => item.productId == productId && item.note == note,
    );

    if (index == -1) {
      throw Exception('Produk tidak ditemukan.');
    }

    if (quantity < 1) {
      throw Exception('Jumlah minimal 1 produk.');
    }

    final item = _items[index];

    if (quantity > item.quantity && quantity > maxQuantityForItem(item)) {
      throw Exception('Jumlah melebihi stok yang tersedia.');
    }

    _items[index] = item.copyWith(quantity: quantity);

    notifyListeners();
  }

  // =====================================
  // SUBTOTAL SETIAP STAND
  // =====================================

  int subtotalForStand(int standId) {
    return _items
        .where((item) => item.standId == standId)
        .fold(0, (sum, item) => sum + item.subtotal);
  }

  // =====================================
  // HAPUS ITEM
  // =====================================

  void removeItem({required int productId, required String note}) {
    _items.removeWhere(
      (item) => item.productId == productId && item.note == note,
    );

    notifyListeners();
  }

  // =====================================
  // CHECKOUT KEY
  // =====================================

  final Map<String, String> _checkoutKeys = {};

  String checkoutKeyFor(Map<String, dynamic> payload) {
    void forgetCheckoutKey(Map<String, dynamic> payload) {
      final fingerprint = jsonEncode(payload);

      _checkoutKeys.remove(fingerprint);
    }

    final fingerprint = jsonEncode(payload);

    return _checkoutKeys.putIfAbsent(fingerprint, () {
      final random = Random.secure();

      return List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    });
  }

  // =====================================
  // CHECKOUT BERHASIL
  // =====================================

  void completeCheckout() {
    _checkoutKeys.clear();
    _items.clear();
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}
