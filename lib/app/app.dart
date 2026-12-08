import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/models/user_profile.dart';
import '../core/repositories/dairy_repository.dart';
import '../core/services/offline_queue_service.dart';
import '../features/admin/presentation/admin_shell_page.dart';
import '../features/auth/bloc/auth_bloc.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/splash_page.dart';
import '../features/consumer/presentation/consumer_shell_page.dart';
import '../features/rider/presentation/rider_home_page.dart';
import 'theme/app_theme.dart';

class DairyDelightApp extends StatefulWidget {
  const DairyDelightApp({
    super.key,
    required this.repository,
    this.offlineQueueService,
    this.initialUser,
    this.splashDuration = const Duration(milliseconds: 1400),
  });

  final DairyRepository repository;
  final OfflineQueueService? offlineQueueService;
  final UserProfile? initialUser;
  final Duration splashDuration;

  @override
  State<DairyDelightApp> createState() => _DairyDelightAppState();
}

class _DairyDelightAppState extends State<DairyDelightApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  bool _splashDone = false;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    if (widget.splashDuration <= Duration.zero) {
      _splashDone = true;
    } else {
      _splashTimer = Timer(widget.splashDuration, () {
        if (mounted) {
          setState(() => _splashDone = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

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
        create: (_) => AuthBloc(
          widget.repository,
          initialUser: widget.initialUser,
        )..add(const AuthCheckRequested()),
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
                Widget child;
                if (!_splashDone ||
                    state is AuthInitial ||
                    state is AuthCheckingSession) {
                  child = const SplashPage(key: ValueKey('splash'));
                } else if (state is AuthAuthenticated) {
                  switch (state.user.role) {
                    case UserRole.consumer:
                      child = ConsumerShellPage(
                        key: ValueKey('consumer_${state.user.uid}'),
                        user: state.user,
                      );
                      break;
                    case UserRole.rider:
                      child = RiderHomePage(
                        key: ValueKey('rider_${state.user.uid}'),
                        user: state.user,
                      );
                      break;
                    case UserRole.admin:
                      child = AdminShellPage(
                        key: ValueKey('admin_${state.user.uid}'),
                        user: state.user,
                      );
                      break;
                  }
                } else {
                  child = const LoginPage(key: ValueKey('login'));
                }

                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: child,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
