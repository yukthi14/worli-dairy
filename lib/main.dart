import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/config/firebase_options.dart';
import 'core/repositories/dairy_repository.dart';
import 'core/repositories/firebase_dairy_repository.dart';
import 'core/repositories/local_dairy_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  DairyRepository repository;
  if (AppConfig.useFirebase && DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      repository = FirebaseDairyRepository();
    } catch (_) {
      repository = LocalDairyRepository(persistToPrefs: true);
    }
  } else {
    repository = LocalDairyRepository(persistToPrefs: true);
  }

  await repository.init();
  final initialUser = await repository.getCachedCurrentUser();

  runApp(
    DairyDelightApp(
      repository: repository,
      initialUser: initialUser,
    ),
  );
}
