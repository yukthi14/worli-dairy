import 'package:bloc_test/bloc_test.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:worli_dairy/core/models/models.dart';
import 'package:worli_dairy/core/repositories/local_dairy_repository.dart';
import 'package:worli_dairy/core/services/ist_clock.dart';
import 'package:worli_dairy/core/services/offline_queue_service.dart';
import 'package:worli_dairy/features/auth/bloc/auth_bloc.dart';
import 'package:worli_dairy/features/rider/bloc/rider_bloc.dart';

class _MockConnectivity extends Mock implements Connectivity {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthBloc', () {
    blocTest<AuthBloc, AuthState>(
      'emits AuthAuthenticated on valid mock OTP 123456',
      build: () => AuthBloc(LocalDairyRepository()),
      act: (bloc) => bloc.add(
        const AuthPhoneOtpSubmitted(phone: '+919800000001', otp: '123456'),
      ),
      expect: () => [
        const AuthLoading(),
        isA<AuthAuthenticated>()
            .having((s) => s.user.uid, 'uid', 'cust_1')
            .having((s) => s.user.role, 'role', UserRole.consumer),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits AuthUnauthenticated with error on wrong OTP',
      build: () => AuthBloc(LocalDairyRepository()),
      act: (bloc) => bloc.add(
        const AuthPhoneOtpSubmitted(phone: '+919800000001', otp: '000000'),
      ),
      expect: () => [
        const AuthLoading(),
        isA<AuthUnauthenticated>()
            .having((s) => s.errorMessage, 'error', contains('Invalid OTP')),
      ],
    );
  });

  group('RiderBloc Offline Queue & Sync', () {
    test('queues delivery offline and syncs cleanly without duplicates', () async {
      final morningUtc = DateTime.utc(2026, 12, 10, 1, 5); // 6:35 AM IST
      final repo = LocalDairyRepository(initialNowUtc: morningUtc);
      final queue = OfflineQueueService();
      final mockConnectivity = _MockConnectivity();
      when(() => mockConnectivity.onConnectivityChanged)
          .thenAnswer((_) => const Stream.empty());
      final bloc = RiderBloc(repo, queue, mockConnectivity);

      bloc.add(const RiderStarted('rider_1'));
      await Future<void>.delayed(const Duration(milliseconds: 80));

      bloc.add(const RiderSimulatedOfflineToggled());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.state.isOffline, true);

      final today = IstClock.todayDateStr(morningUtc);
      final stop = DeliveryStop(
        id: 'cust_1_$today',
        userId: 'cust_1',
        customerName: 'Yukthi Achar',
        customerPhone: '+919800000001',
        address: '#128, JP Nagar',
        neighborhood: 'JP Nagar',
        lat: 12.90,
        lng: 77.58,
        riderId: 'rider_1',
        stopOrder: 1,
        deliveryDate: today,
        items: const [],
        totalAmount: 90,
        deliveryInstructions: 'Leave at door',
        status: DeliveryStatus.pending,
      );

      bloc.add(
        RiderStopMarkedDelivered(
          stop: stop,
          proofLat: 12.90,
          proofLng: 77.58,
          nowOverrideUtc: morningUtc,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(bloc.state.queuedActions.length, 1);

      // Go back online — auto-triggers sync of queued actions
      bloc.add(const RiderSimulatedOfflineToggled());
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(bloc.state.queuedActions, isEmpty);
      await bloc.close();
    });
  });
}
