import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/repositories/dairy_repository.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

class AuthPhoneOtpSubmitted extends AuthEvent {
  const AuthPhoneOtpSubmitted({
    required this.phone,
    required this.otp,
    this.name,
  });

  final String phone;
  final String otp;
  final String? name;

  @override
  List<Object?> get props => [phone, otp, name];
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthCheckingSession extends AuthState {
  const AuthCheckingSession();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);
  final UserProfile user;

  @override
  List<Object?> get props => [user];
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated([this.errorMessage]);
  final String? errorMessage;

  @override
  List<Object?> get props => [errorMessage];
}

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._repository, {UserProfile? initialUser})
      : super(initialUser != null
            ? AuthAuthenticated(initialUser)
            : const AuthInitial()) {
    on<AuthCheckRequested>(_onCheck);
    on<AuthPhoneOtpSubmitted>(_onPhoneOtp);
    on<AuthLogoutRequested>(_onLogout);
  }

  final DairyRepository _repository;

  Future<void> _onCheck(
      AuthCheckRequested event, Emitter<AuthState> emit) async {
    if (state is AuthAuthenticated) {
      // Silently refresh profile in background without interrupting active screen
      try {
        final fresh = await _repository.getCurrentUser();
        if (fresh != null) {
          emit(AuthAuthenticated(fresh));
        }
      } catch (_) {}
      return;
    }

    emit(const AuthCheckingSession());
    try {
      final cached = await _repository.getCachedCurrentUser();
      if (cached != null) {
        emit(AuthAuthenticated(cached));
        final fresh = await _repository.getCurrentUser();
        if (fresh != null) {
          emit(AuthAuthenticated(fresh));
        }
        return;
      }
      final user = await _repository.getCurrentUser();
      if (user != null) {
        emit(AuthAuthenticated(user));
      } else {
        emit(const AuthUnauthenticated());
      }
    } catch (_) {
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onPhoneOtp(
      AuthPhoneOtpSubmitted event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    try {
      final user = await _repository.loginWithPhoneOtp(
        phone: event.phone.trim(),
        otp: event.otp.trim(),
        name: event.name,
      );
      emit(AuthAuthenticated(user));
    } catch (e) {
      emit(AuthUnauthenticated(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  Future<void> _onLogout(
      AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _repository.logout();
    emit(const AuthUnauthenticated());
  }
}
