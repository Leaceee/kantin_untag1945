import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../widgets/payment_components.dart';

class CustomerOnlinePaymentPage extends StatelessWidget {
  final ApiService api;
  final Map<String, dynamic> order;
  final int? estimatedTotal;

  const CustomerOnlinePaymentPage({
    super.key,
    required this.api,
    required this.order,
    this.estimatedTotal,
  });

  @override
  Widget build(BuildContext context) {
    return CustomerPaymentScreen(
      api: api,
      order: order,
      estimatedTotal: estimatedTotal,
      online: true,
    );
  }
}
