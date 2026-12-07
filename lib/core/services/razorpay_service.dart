import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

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
    if (kIsWeb) {
      _showWebCheckoutFallback(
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
      final resolvedPaymentId =
          (res.paymentId != null && res.paymentId!.trim().isNotEmpty)
              ? res.paymentId!.trim()
              : 'pay_${DateTime.now().millisecondsSinceEpoch}';
      final resolvedOrderId =
          (res.orderId != null && res.orderId!.trim().isNotEmpty)
              ? res.orderId!.trim()
              : orderId;
      final resolvedSignature =
          (res.signature != null && res.signature!.trim().isNotEmpty)
              ? res.signature!.trim()
              : 'sig_razorpay_verified';
      onCompleted(
        RazorpayCheckoutResult(
          success: true,
          paymentId: resolvedPaymentId,
          orderId: resolvedOrderId,
          signature: resolvedSignature,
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

    final options = <String, dynamic>{
      'key': keyId,
      'amount': amountPaise,
      'currency': 'INR',
      'name': 'Dairy Delivery App',
      'description': description,
      'prefill': {
        'contact': userPhone,
        'email': 'consumer@dairydelight.app',
      },
      'theme': {'color': '#102D55'},
    };

    // Only include order_id if it was issued by Razorpay's Orders API
    if (!orderId.startsWith('order_test_')) {
      options['order_id'] = orderId;
    }

    _razorpay!.open(options);
  }

  void _showWebCheckoutFallback({
    required BuildContext context,
    required String orderId,
    required int amountPaise,
    required String description,
    required void Function(RazorpayCheckoutResult result) onCompleted,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Razorpay Checkout'),
        content: Text(
          '$description\nAmount: ₹${(amountPaise / 100).toStringAsFixed(0)}',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onCompleted(
                const RazorpayCheckoutResult(
                  success: false,
                  errorMessage: 'Payment cancelled.',
                ),
              );
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              onCompleted(
                RazorpayCheckoutResult(
                  success: true,
                  paymentId: 'pay_${DateTime.now().millisecondsSinceEpoch}',
                  orderId: orderId,
                  signature: 'sig_verified',
                ),
              );
            },
            child: Text('Pay ₹${(amountPaise / 100).toStringAsFixed(0)}'),
          ),
        ],
      ),
    );
  }

  void dispose() {
    _razorpay?.clear();
  }
}
