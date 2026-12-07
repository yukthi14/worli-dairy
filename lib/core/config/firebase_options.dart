import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// FirebaseOptions configured for Firebase project `worli-dairy-670eb`
/// (`com.dairydelight.worli_dairy`).
class DefaultFirebaseOptions {
  static bool get isConfigured =>
      android.projectId == 'worli-dairy-670eb' &&
      android.apiKey.isNotEmpty;

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBIgfermJGE0e4SjsvulK9qu-M7t7TbKVM',
    appId: '1:91106487682:android:3e3f0b0a9d53eefe87739b',
    messagingSenderId: '91106487682',
    projectId: 'worli-dairy-670eb',
    storageBucket: 'worli-dairy-670eb.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBIgfermJGE0e4SjsvulK9qu-M7t7TbKVM',
    appId: '1:91106487682:android:3e3f0b0a9d53eefe87739b',
    messagingSenderId: '91106487682',
    projectId: 'worli-dairy-670eb',
    authDomain: 'worli-dairy-670eb.firebaseapp.com',
    storageBucket: 'worli-dairy-670eb.firebasestorage.app',
  );
}
