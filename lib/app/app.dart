import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/models/user_profile.dart';
import '../core/repositories/dairy_repository.dart';
import '../core/services/offline_queue_service.dart';
import '../features/admin/presentation/admin_shell_page.dart';
import '../features/auth/bloc/auth_bloc.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/consumer/presentation/consumer_shell_page.dart';
import '../features/rider/presentation/rider_home_page.dart';
import 'theme/app_theme.dart';

class DairyDelightApp extends StatelessWidget {
  const DairyDelightApp({
    super.key,
    required this.repository,
    OfflineQueueService? offlineQueueService,
  }) : _offlineQueueService = offlineQueueService;

  final DairyRepository repository;
  final OfflineQueueService? _offlineQueueService;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<DairyRepository>.value(value: repository),
        RepositoryProvider<OfflineQueueService>(
          create: (_) => _offlineQueueService ?? OfflineQueueService(),
        ),
      ],
      child: BlocProvider(
        create: (_) => AuthBloc(repository)..add(const AuthCheckRequested()),
        child: MaterialApp(
          title: 'DairyDelight',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              if (state is AuthAuthenticated) {
                switch (state.user.role) {
                  case UserRole.consumer:
                    return ConsumerShellPage(user: state.user);
                  case UserRole.rider:
                    return RiderHomePage(user: state.user);
                  case UserRole.admin:
                    return AdminShellPage(user: state.user);
                }
              }
              return const LoginPage();
            },
          ),
        ),
      ),
    );
  }
}
