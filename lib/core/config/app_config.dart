class AppConfig {
  AppConfig._();

  /// Fixed mock OTP for test logins (documented in README).
  static const String mockOtp = '123456';

  /// Public Razorpay Test Key ID (safe to pass via --dart-define=RAZORPAY_KEY_ID=rzp_test_...).
  static const String razorpayTestKeyId = String.fromEnvironment(
    'RAZORPAY_KEY_ID',
    defaultValue: 'rzp_test_nzu6iCwHCLKYTx',
  );

  /// Connects directly to Firebase (`worli-dairy-670eb`) by default.
  static const bool useFirebase = bool.fromEnvironment(
    'USE_FIREBASE',
    defaultValue: true,
  );
}
