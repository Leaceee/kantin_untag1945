import '../services/api_service.dart';

String resolveProductImage(dynamic value) {
  final url = value?.toString().trim() ?? '';

  if (url.isEmpty) return '';

  const prefix =
      'http://localhost/kantin_online/uploads/products/';

  if (url.startsWith(prefix)) {
    final filename = url.substring(prefix.length);

    return Uri.parse(ApiService.baseUrl)
        .resolve('uploads/products/$filename')
        .toString();
  }

  return url;
}