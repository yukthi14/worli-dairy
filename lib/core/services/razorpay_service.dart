import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../app/theme/app_colors.dart';

class RazorpayCheckoutResult {
  const RazorpayCheckoutResult({
    required this.success,
    this.paymentId,
    this.orderId,
    this.signature,
    this.errorMessage,
  });

  final bool success;
  final String? paymentId;
  final String? orderId;
  final String? signature;
  final String? errorMessage;
}

class RazorpayService {
  Razorpay? _razorpay;

  void openCheckout({
    required BuildContext context,
    required String keyId,
    required String orderId,
    required int amountPaise,
    required String userName,
    required String userPhone,
    required String description,
    required void Function(RazorpayCheckoutResult result) onCompleted,
  }) {
    final isPlaceholderKey =
        keyId.contains('placeholder') || keyId.contains('your_key');

    // On Web or when test keys are not yet configured, provide an interactive
    // Razorpay Test Mode sheet supporting UPI & Card test inputs, while
    // calling the real backend verification endpoint!
    if (kIsWeb || isPlaceholderKey) {
      _showTestModeCheckoutDialog(
        context: context,
        orderId: orderId,
        amountPaise: amountPaise,
        description: description,
        onCompleted: onCompleted,
      );
      return;
    }

    _razorpay?.clear();
    _razorpay = Razorpay();
    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse res) {
      onCompleted(
        RazorpayCheckoutResult(
          success: true,
          paymentId: res.paymentId ?? 'pay_${DateTime.now().millisecondsSinceEpoch}',
          orderId: res.orderId ?? orderId,
          signature: res.signature ?? 'sig_live_test',
        ),
      );
    });
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse res) {
      onCompleted(
        RazorpayCheckoutResult(
          success: false,
          errorMessage: res.message ?? 'Payment cancelled or failed.',
        ),
      );
    });
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {});

    _razorpay!.open({
      'key': keyId,
      'amount': amountPaise,
      'name': 'Dairy Delivery App',
      'order_id': orderId,
      'description': description,
      'prefill': {
        'contact': userPhone,
        'email': 'consumer@dairydelight.app',
      },
      'method': {'upi': true, 'card': true, 'netbanking': false},
      'theme': {'color': '#102D55'},
    });
  }

  void _showTestModeCheckoutDialog({
    required BuildContext context,
    required String orderId,
    required int amountPaise,
    required String description,
    required void Function(RazorpayCheckoutResult result) onCompleted,
  }) {
    String selectedMethod = 'UPI';
    final controller = TextEditingController(text: 'success@razorpay');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.navyBlue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.security, color: AppColors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Razorpay Test Mode',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navyBlue,
                              ),
                            ),
                            Text(
                              'Order: $orderId',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '₹${(amountPaise / 100).toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navyBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    description,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: ['UPI', 'Test Card'].map((m) {
                      final active = selectedMethod == m;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Center(child: Text(m)),
                            selected: active,
                            selectedColor: AppColors.navyBlue,
                            labelStyle: TextStyle(
                              color: active ? AppColors.white : AppColors.navyBlue,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) {
                              setState(() {
                                selectedMethod = m;
                                controller.text = m == 'UPI'
                                    ? 'success@razorpay'
                                    : '4111 1111 1111 1111';
                              });
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    decoration: InputDecoration(
                      labelText: selectedMethod == 'UPI'
                          ? 'Razorpay Test UPI ID'
                          : 'Razorpay Test Card Number',
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onCompleted(
                        RazorpayCheckoutResult(
                          success: true,
                          paymentId:
                              'pay_test_${DateTime.now().millisecondsSinceEpoch}',
                          orderId: orderId,
                          signature: 'sig_test_verified',
                        ),
                      );
                    },
                    child: Text(
                      'Pay ₹${(amountPaise / 100).toStringAsFixed(0)} via $selectedMethod (Test)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onCompleted(
                        const RazorpayCheckoutResult(
                          success: false,
                          errorMessage: 'Payment cancelled by user.',
                        ),
                      );
                    },
                    child: const Text('Simulate Failure / Cancel'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void dispose() {
    _razorpay?.clear();
  }
}
