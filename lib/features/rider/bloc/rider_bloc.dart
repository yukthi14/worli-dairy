import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/models/models.dart';
import '../../../core/repositories/dairy_repository.dart';
import '../../../core/services/ist_clock.dart';
import '../../../core/services/offline_queue_service.dart';

abstract class RiderEvent extends Equatable {
  const RiderEvent();
  @override
  List<Object?> get props => [];
}

class RiderStarted extends RiderEvent {
  const RiderStarted(this.riderId, {this.initialRider});
  final String riderId;
  final UserProfile? initialRider;
  @override
  List<Object?> get props => [riderId, initialRider];
}

class _RiderStreamUpdated extends RiderEvent {
  const _RiderStreamUpdated({
    this.stops,
    this.settings,
    this.rider,
  });

  final List<DeliveryStop>? stops;
  final AppSettings? settings;
  final UserProfile? rider;
}

class RiderConnectivityChanged extends RiderEvent {
  const RiderConnectivityChanged(this.isOffline);
  final bool isOffline;
}

class RiderSimulatedOfflineToggled extends RiderEvent {
  const RiderSimulatedOfflineToggled();
}

class RiderStopMarkedDelivered extends RiderEvent {
  const RiderStopMarkedDelivered({
    required this.stop,
    this.proofPhotoUrl,
    required this.proofLat,
    required this.proofLng,
    this.bottlesCollected = 0,
    this.codCollected = 0,
    this.nowOverrideUtc,
  });

  final DeliveryStop stop;
  final String? proofPhotoUrl;
  final double proofLat;
  final double proofLng;
  final int bottlesCollected;
  final double codCollected;
  final DateTime? nowOverrideUtc;
}

class RiderStopMarkedNotDelivered extends RiderEvent {
  const RiderStopMarkedNotDelivered({
    required this.stop,
    required this.reason,
    this.nowOverrideUtc,
  });

  final DeliveryStop stop;
  final NotDeliveredReason reason;
  final DateTime? nowOverrideUtc;
}

class RiderSyncQueuedRequested extends RiderEvent {
  const RiderSyncQueuedRequested([this.nowOverrideUtc]);
  final DateTime? nowOverrideUtc;
}

class RiderStopsReordered extends RiderEvent {
  const RiderStopsReordered(this.orderedStopIds);
  final List<String> orderedStopIds;
}

class RiderClearFeedback extends RiderEvent {
  const RiderClearFeedback();
}

class RiderState extends Equatable {
  const RiderState({
    this.isLoading = true,
    this.isBusy = false,
    this.rider,
    this.stops = const [],
    this.settings = const AppSettings(),
    this.settingsLoaded = false,
    this.queuedActions = const [],
    this.deviceOffline = false,
    this.simulatedOffline = false,
    this.feedbackMessage,
    this.isError = false,
    this.lastProofStop,
  });

  final bool isLoading;
  final bool isBusy;
  final UserProfile? rider;
  final List<DeliveryStop> stops;
  final AppSettings settings;
  final bool settingsLoaded;
  final List<OfflineDeliveryAction> queuedActions;
  final bool deviceOffline;
  final bool simulatedOffline;
  final String? feedbackMessage;
  final bool isError;
  final DeliveryStop? lastProofStop;

  bool get isOffline => deviceOffline || simulatedOffline;

  /// Merges server stops with locally queued offline actions so the rider sees
  /// optimistic completion immediately while offline.
  List<DeliveryStop> get effectiveStops {
    final queueByDelivery = {
      for (final q in queuedActions) q.deliveryId: q,
    };
    return stops.map((s) {
      final q = queueByDelivery[s.id];
      if (q == null || s.status != DeliveryStatus.pending) return s;
      return s.copyWith(
        status: q.status,
        notDeliveredReason: q.notDeliveredReason,
        proofLat: q.proofLat,
        proofLng: q.proofLng,
        proofTimestampIst: 'Queued offline (${q.capturedAtIso.substring(11, 16)} UTC)',
      );
    }).toList();
  }

  Map<String, int> get loadSummary {
    final map = <String, int>{};
    for (final stop in stops) {
      for (final item in stop.items) {
        final key = '${item.productName} (${item.productUnit})';
        map[key] = (map[key] ?? 0) + item.quantity;
      }
    }
    return map;
  }

  int get totalUnits => stops.fold(0, (s, e) => s + e.totalUnits);

  RiderState copyWith({
    bool? isLoading,
    bool? isBusy,
    UserProfile? rider,
    List<DeliveryStop>? stops,
    AppSettings? settings,
    bool? settingsLoaded,
    List<OfflineDeliveryAction>? queuedActions,
    bool? deviceOffline,
    bool? simulatedOffline,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? isError,
    DeliveryStop? lastProofStop,
    bool clearProof = false,
  }) {
    return RiderState(
      isLoading: isLoading ?? this.isLoading,
      isBusy: isBusy ?? this.isBusy,
      rider: rider ?? this.rider,
      stops: stops ?? this.stops,
      settings: settings ?? this.settings,
      settingsLoaded: settingsLoaded ?? this.settingsLoaded,
      queuedActions: queuedActions ?? this.queuedActions,
      deviceOffline: deviceOffline ?? this.deviceOffline,
      simulatedOffline: simulatedOffline ?? this.simulatedOffline,
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      isError: isError ?? this.isError,
      lastProofStop: clearProof ? null : (lastProofStop ?? this.lastProofStop),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isBusy,
        rider,
        stops,
        settings,
        settingsLoaded,
        queuedActions,
        deviceOffline,
        simulatedOffline,
        feedbackMessage,
        isError,
        lastProofStop,
      ];
}

class RiderBloc extends Bloc<RiderEvent, RiderState> {
  RiderBloc(this._repository, this._offlineQueue, [Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity(),
        super(const RiderState()) {
    on<RiderStarted>(_onStarted);
    on<_RiderStreamUpdated>(_onStreamUpdated);
    on<RiderConnectivityChanged>(_onConnectivityChanged);
    on<RiderSimulatedOfflineToggled>(_onSimulatedOfflineToggled);
    on<RiderStopMarkedDelivered>(_onMarkDelivered);
    on<RiderStopMarkedNotDelivered>(_onMarkNotDelivered);
    on<RiderSyncQueuedRequested>(_onSyncQueued);
    on<RiderStopsReordered>(_onReordered);
    on<RiderClearFeedback>(_onClearFeedback);
  }

  final DairyRepository _repository;
  final OfflineQueueService _offlineQueue;
  final Connectivity _connectivity;
  final List<StreamSubscription<dynamic>> _subs = [];
  String? _riderId;
  bool _lockoutSweepTriggered = false;

  Future<void> _onStarted(RiderStarted event, Emitter<RiderState> emit) async {
    _riderId = event.riderId;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();

    final todayIst = IstClock.todayDateStr();
    final queued = await _offlineQueue.getQueuedActions();
    emit(state.copyWith(
      isLoading: event.initialRider == null ? state.isLoading : false,
      rider: event.initialRider,
      queuedActions: queued,
    ));

    _subs.add(_repository.watchUser(event.riderId).listen(
      (u) => add(_RiderStreamUpdated(rider: u)),
      onError: (_) => add(const _RiderStreamUpdated()),
    ));
    _subs.add(_repository.watchRiderRoute(event.riderId, todayIst).listen(
      (stops) => add(_RiderStreamUpdated(stops: stops)),
      onError: (_) => add(const _RiderStreamUpdated()),
    ));
    _subs.add(_repository.watchSettings().listen(
      (st) => add(_RiderStreamUpdated(settings: st)),
      onError: (_) => add(const _RiderStreamUpdated()),
    ));
    _subs.add(_connectivity.onConnectivityChanged.listen(
      (results) {
        final offline = results.every((r) => r == ConnectivityResult.none);
        add(RiderConnectivityChanged(offline));
      },
      onError: (_) {},
    ));
  }

  void _onStreamUpdated(_RiderStreamUpdated event, Emitter<RiderState> emit) {
    final nextSettings = event.settings ?? state.settings;
    final nextSettingsLoaded = state.settingsLoaded || event.settings != null;
    emit(
      state.copyWith(
        isLoading: false,
        rider: event.rider,
        stops: event.stops,
        settings: event.settings,
        settingsLoaded: nextSettingsLoaded,
      ),
    );
    if (nextSettingsLoaded &&
        !_lockoutSweepTriggered &&
        !state.isOffline &&
        IstClock.isAfterLockout(nextSettings) &&
        (event.stops ?? state.stops)
            .any((s) => s.status == DeliveryStatus.pending)) {
      _lockoutSweepTriggered = true;
      _repository.runLockoutSweep(IstClock.todayDateStr());
    }
  }

  Future<void> _onConnectivityChanged(
      RiderConnectivityChanged event, Emitter<RiderState> emit) async {
    final wasOffline = state.isOffline;
    emit(state.copyWith(deviceOffline: event.isOffline));
    if (wasOffline && !state.isOffline && state.queuedActions.isNotEmpty) {
      add(const RiderSyncQueuedRequested());
    }
  }

  Future<void> _onSimulatedOfflineToggled(
      RiderSimulatedOfflineToggled event, Emitter<RiderState> emit) async {
    final nextSim = !state.simulatedOffline;
    emit(
      state.copyWith(
        simulatedOffline: nextSim,
        feedbackMessage: nextSim
            ? 'Offline simulation ON. Actions will queue locally.'
            : 'Back online! Syncing queued actions...',
        isError: false,
      ),
    );
    if (!nextSim && state.queuedActions.isNotEmpty) {
      add(const RiderSyncQueuedRequested());
    }
  }

  Future<void> _onMarkDelivered(
      RiderStopMarkedDelivered event, Emitter<RiderState> emit) async {
    if (_riderId == null) return;
    final nowUtc = event.nowOverrideUtc ?? DateTime.now().toUtc();
    final actionId =
        'act_${event.stop.id}_${nowUtc.millisecondsSinceEpoch}';

    if (state.isOffline) {
      final action = OfflineDeliveryAction(
        actionId: actionId,
        riderId: _riderId!,
        deliveryId: event.stop.id,
        customerName: event.stop.customerName,
        address: event.stop.address,
        status: DeliveryStatus.delivered,
        proofPhotoUrl: event.proofPhotoUrl,
        proofLat: event.proofLat,
        proofLng: event.proofLng,
        bottlesCollected: event.bottlesCollected,
        codCollected: event.codCollected,
        capturedAtIso: nowUtc.toIso8601String(),
      );
      await _offlineQueue.enqueue(action);
      final updatedQueue = await _offlineQueue.getQueuedActions();
      final ist = IstClock.nowIst(nowUtc);
      emit(
        state.copyWith(
          queuedActions: updatedQueue,
          lastProofStop: event.stop.copyWith(
            status: DeliveryStatus.delivered,
            proofLat: event.proofLat,
            proofLng: event.proofLng,
            proofPhotoUrl: event.proofPhotoUrl,
            proofTimestampIst:
                '${ist.hour.toString().padLeft(2, '0')}:${ist.minute.toString().padLeft(2, '0')} IST (Offline Queued)',
          ),
          feedbackMessage:
              'Saved offline! Queued for sync (${updatedQueue.length} pending).',
          isError: false,
        ),
      );
      return;
    }

    emit(state.copyWith(isBusy: true, clearFeedback: true, clearProof: true));
    final res = await _repository.markDeliveryStop(
      riderId: _riderId!,
      deliveryId: event.stop.id,
      status: DeliveryStatus.delivered,
      proofPhotoUrl: event.proofPhotoUrl,
      proofLat: event.proofLat,
      proofLng: event.proofLng,
      bottlesCollected: event.bottlesCollected,
      codCollected: event.codCollected,
      actionId: actionId,
      nowOverrideUtc: nowUtc,
    );

    if (res.status == 'rejected') {
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: res.reason ?? 'Delivery rejected by server.',
        isError: true,
      ));
      return;
    }

    final ist = IstClock.nowIst(nowUtc);
    emit(
      state.copyWith(
        isBusy: false,
        lastProofStop: event.stop.copyWith(
          status: DeliveryStatus.delivered,
          proofLat: event.proofLat,
          proofLng: event.proofLng,
          proofPhotoUrl: event.proofPhotoUrl,
          proofTimestampIst:
              '${ist.hour.toString().padLeft(2, '0')}:${ist.minute.toString().padLeft(2, '0')} IST',
        ),
        feedbackMessage: res.status == 'duplicate'
            ? 'Already marked delivered (no duplicate charge).'
            : 'Delivered & wallet updated!',
        isError: false,
      ),
    );
  }

  Future<void> _onMarkNotDelivered(
      RiderStopMarkedNotDelivered event, Emitter<RiderState> emit) async {
    if (_riderId == null) return;
    final nowUtc = event.nowOverrideUtc ?? DateTime.now().toUtc();
    final actionId =
        'act_${event.stop.id}_${nowUtc.millisecondsSinceEpoch}';

    if (state.isOffline) {
      final action = OfflineDeliveryAction(
        actionId: actionId,
        riderId: _riderId!,
        deliveryId: event.stop.id,
        customerName: event.stop.customerName,
        address: event.stop.address,
        status: DeliveryStatus.notDelivered,
        notDeliveredReason: event.reason,
        capturedAtIso: nowUtc.toIso8601String(),
      );
      await _offlineQueue.enqueue(action);
      final updatedQueue = await _offlineQueue.getQueuedActions();
      emit(
        state.copyWith(
          queuedActions: updatedQueue,
          feedbackMessage:
              'Not-delivered saved offline (${updatedQueue.length} pending).',
          isError: false,
        ),
      );
      return;
    }

    emit(state.copyWith(isBusy: true, clearFeedback: true));
    final res = await _repository.markDeliveryStop(
      riderId: _riderId!,
      deliveryId: event.stop.id,
      status: DeliveryStatus.notDelivered,
      notDeliveredReason: event.reason,
      actionId: actionId,
      nowOverrideUtc: nowUtc,
    );

    emit(
      state.copyWith(
        isBusy: false,
        feedbackMessage: res.status == 'rejected'
            ? (res.reason ?? 'Rejected by server.')
            : 'Marked Not Delivered (${event.reason.label}). Customer not charged.',
        isError: res.status == 'rejected',
      ),
    );
  }

  Future<void> _onSyncQueued(
      RiderSyncQueuedRequested event, Emitter<RiderState> emit) async {
    if (state.queuedActions.isEmpty) return;
    if (state.isOffline) {
      emit(state.copyWith(
        feedbackMessage: 'Still offline. Connect to sync queued actions.',
        isError: true,
      ));
      return;
    }

    emit(state.copyWith(isBusy: true));
    final results = await _repository.syncOfflineActions(
      state.queuedActions,
      nowOverrideUtc: event.nowOverrideUtc,
    );
    var syncedCount = 0;
    var rejectedCount = 0;
    for (final r in results) {
      if (r.status == 'processed' || r.status == 'duplicate') {
        await _offlineQueue.removeAction(r.actionId);
        syncedCount++;
      } else {
        await _offlineQueue.removeAction(r.actionId);
        rejectedCount++;
      }
    }
    final remaining = await _offlineQueue.getQueuedActions();
    emit(
      state.copyWith(
        isBusy: false,
        queuedActions: remaining,
        feedbackMessage: rejectedCount > 0
            ? 'Synced $syncedCount actions; $rejectedCount rejected (lockout/expired).'
            : 'Synced $syncedCount offline actions cleanly without duplicates!',
        isError: rejectedCount > 0,
      ),
    );
  }

  Future<void> _onReordered(
      RiderStopsReordered event, Emitter<RiderState> emit) async {
    if (_riderId == null) return;
    await _repository.reorderRiderStops(_riderId!, event.orderedStopIds);
  }

  void _onClearFeedback(RiderClearFeedback event, Emitter<RiderState> emit) {
    emit(state.copyWith(clearFeedback: true, clearProof: true));
  }

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
