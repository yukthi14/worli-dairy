class AppConfig {
  AppConfig._();

  /// Fixed mock OTP for test logins (documented in README).
  static const String mockOtp = '123456';

  /// Override via `--dart-define=API_BASE_URL=https://...`
  /// Supports either Firebase Cloud Functions HTTP URL or Express fallback URL.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  /// Public Razorpay Test Key ID (NEVER put Key Secret in the Flutter client).
  static const String razorpayTestKeyId = String.fromEnvironment(
    'RAZORPAY_KEY_ID',
    defaultValue: 'rzp_test_placeholder',
  );

  /// Set `--dart-define=USE_FIREBASE=true` once `firebase_options.dart` is populated.
  static const bool useFirebase = bool.fromEnvironment(
    'USE_FIREBASE',
    defaultValue: false,
  );
}
