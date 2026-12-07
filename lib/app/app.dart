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

class DairyDelightApp extends StatefulWidget {
  const DairyDelightApp({
    super.key,
    required this.repository,
    this.offlineQueueService,
  });

  final DairyRepository repository;
  final OfflineQueueService? offlineQueueService;

  @override
  State<DairyDelightApp> createState() => _DairyDelightAppState();
}

class _DairyDelightAppState extends State<DairyDelightApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<DairyRepository>.value(value: widget.repository),
        RepositoryProvider<OfflineQueueService>(
          create: (_) => widget.offlineQueueService ?? OfflineQueueService(),
        ),
      ],
      child: BlocProvider(
        create: (_) =>
            AuthBloc(widget.repository)..add(const AuthCheckRequested()),
        child: BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is AuthUnauthenticated) {
              _navigatorKey.currentState?.popUntil((route) => route.isFirst);
            }
          },
          child: MaterialApp(
            navigatorKey: _navigatorKey,
            title: 'Dairy Delivery App',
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
      ),
    );
  }
}
