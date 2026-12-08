import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/models/models.dart';
import '../../../core/repositories/dairy_repository.dart';
import '../../../core/services/ist_clock.dart';

abstract class AdminEvent extends Equatable {
  const AdminEvent();
  @override
  List<Object?> get props => [];
}

class AdminStarted extends AdminEvent {
  const AdminStarted();
}

class _AdminStreamUpdated extends AdminEvent {
  const _AdminStreamUpdated({
    this.users,
    this.subscriptions,
    this.products,
    this.offers,
    this.complaints,
    this.deliveries,
    this.settings,
  });

  final List<UserProfile>? users;
  final List<Subscription>? subscriptions;
  final List<Product>? products;
  final List<Offer>? offers;
  final List<Complaint>? complaints;
  final List<DeliveryStop>? deliveries;
  final AppSettings? settings;
}

class AdminDemandDateChanged extends AdminEvent {
  const AdminDemandDateChanged(this.dateStr);
  final String dateStr;
}

class AdminProductSaved extends AdminEvent {
  const AdminProductSaved(this.product);
  final Product product;
}

class AdminOfferSaved extends AdminEvent {
  const AdminOfferSaved(this.offer);
  final Offer offer;
}

class AdminWalletAdjusted extends AdminEvent {
  const AdminWalletAdjusted({
    required this.userId,
    required this.amount,
    required this.isCredit,
    required this.reason,
    required this.adminUid,
  });

  final String userId;
  final double amount;
  final bool isCredit;
  final String reason;
  final String adminUid;
}

class AdminCustomerAssigned extends AdminEvent {
  const AdminCustomerAssigned({
    required this.customerUid,
    required this.riderId,
    required this.stopOrder,
  });

  final String customerUid;
  final String riderId;
  final int stopOrder;
}

class AdminRiderAdded extends AdminEvent {
  const AdminRiderAdded({
    required this.name,
    required this.phone,
    required this.neighborhood,
  });

  final String name;
  final String phone;
  final String neighborhood;
}

class AdminComplaintResolved extends AdminEvent {
  const AdminComplaintResolved({
    required this.complaintId,
    required this.refund,
    required this.refundAmount,
    required this.adminNote,
  });

  final String complaintId;
  final bool refund;
  final double refundAmount;
  final String adminNote;
}

class AdminSettingsUpdated extends AdminEvent {
  const AdminSettingsUpdated(this.settings);
  final AppSettings settings;
}

class AdminLockoutSweepTriggered extends AdminEvent {
  const AdminLockoutSweepTriggered();
}

class AdminReseedDemoRequested extends AdminEvent {
  const AdminReseedDemoRequested();
}

class AdminClearFeedback extends AdminEvent {
  const AdminClearFeedback();
}

class AdminState extends Equatable {
  const AdminState({
    this.isLoading = true,
    this.users = const [],
    this.subscriptions = const [],
    this.products = const [],
    this.offers = const [],
    this.complaints = const [],
    this.deliveries = const [],
    this.settings = const AppSettings(),
    this.selectedDemandDate = '',
    this.demandSheet,
    this.feedbackMessage,
    this.isError = false,
  });

  final bool isLoading;
  final List<UserProfile> users;
  final List<Subscription> subscriptions;
  final List<Product> products;
  final List<Offer> offers;
  final List<Complaint> complaints;
  final List<DeliveryStop> deliveries;
  final AppSettings settings;
  final String selectedDemandDate;
  final DemandSheet? demandSheet;
  final String? feedbackMessage;
  final bool isError;

  List<UserProfile> get customers =>
      users.where((u) => u.role == UserRole.consumer).toList();

  List<UserProfile> get riders =>
      users.where((u) => u.role == UserRole.rider).toList();

  List<DeliveryStop> get todayDeliveries {
    final today = IstClock.todayDateStr();
    return deliveries.where((d) => d.deliveryDate == today).toList();
  }

  AdminState copyWith({
    bool? isLoading,
    List<UserProfile>? users,
    List<Subscription>? subscriptions,
    List<Product>? products,
    List<Offer>? offers,
    List<Complaint>? complaints,
    List<DeliveryStop>? deliveries,
    AppSettings? settings,
    String? selectedDemandDate,
    DemandSheet? demandSheet,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? isError,
  }) {
    return AdminState(
      isLoading: isLoading ?? this.isLoading,
      users: users ?? this.users,
      subscriptions: subscriptions ?? this.subscriptions,
      products: products ?? this.products,
      offers: offers ?? this.offers,
      complaints: complaints ?? this.complaints,
      deliveries: deliveries ?? this.deliveries,
      settings: settings ?? this.settings,
      selectedDemandDate: selectedDemandDate ?? this.selectedDemandDate,
      demandSheet: demandSheet ?? this.demandSheet,
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      isError: isError ?? this.isError,
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        users,
        subscriptions,
        products,
        offers,
        complaints,
        deliveries,
        settings,
        selectedDemandDate,
        demandSheet,
        feedbackMessage,
        isError,
      ];
}

class AdminBloc extends Bloc<AdminEvent, AdminState> {
  AdminBloc(this._repository)
      : super(AdminState(selectedDemandDate: IstClock.tomorrowDateStr())) {
    on<AdminStarted>(_onStarted);
    on<_AdminStreamUpdated>(_onStreamUpdated);
    on<AdminDemandDateChanged>(_onDemandDateChanged);
    on<AdminProductSaved>(_onProductSaved);
    on<AdminOfferSaved>(_onOfferSaved);
    on<AdminWalletAdjusted>(_onWalletAdjusted);
    on<AdminCustomerAssigned>(_onCustomerAssigned);
    on<AdminRiderAdded>(_onRiderAdded);
    on<AdminComplaintResolved>(_onComplaintResolved);
    on<AdminSettingsUpdated>(_onSettingsUpdated);
    on<AdminLockoutSweepTriggered>(_onLockoutSweep);
    on<AdminReseedDemoRequested>(_onReseedDemo);
    on<AdminClearFeedback>(_onClearFeedback);
  }

  final DairyRepository _repository;
  final List<StreamSubscription<dynamic>> _subs = [];

  Future<void> _onStarted(AdminStarted event, Emitter<AdminState> emit) async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();

    _subs.add(_repository.watchAllUsers().listen(
      (u) => add(_AdminStreamUpdated(users: u)),
      onError: (_) => add(const _AdminStreamUpdated()),
    ));
    _subs.add(_repository.watchAllSubscriptions().listen(
      (s) => add(_AdminStreamUpdated(subscriptions: s)),
      onError: (_) => add(const _AdminStreamUpdated()),
    ));
    _subs.add(_repository.watchProducts().listen(
      (p) => add(_AdminStreamUpdated(products: p)),
      onError: (_) => add(const _AdminStreamUpdated()),
    ));
    _subs.add(_repository.watchOffers().listen(
      (o) => add(_AdminStreamUpdated(offers: o)),
      onError: (_) => add(const _AdminStreamUpdated()),
    ));
    _subs.add(_repository.watchComplaints().listen(
      (c) => add(_AdminStreamUpdated(complaints: c)),
      onError: (_) => add(const _AdminStreamUpdated()),
    ));
    _subs.add(_repository.watchAllDeliveries().listen(
      (d) => add(_AdminStreamUpdated(deliveries: d)),
      onError: (_) => add(const _AdminStreamUpdated()),
    ));
    _subs.add(_repository.watchSettings().listen(
      (st) => add(_AdminStreamUpdated(settings: st)),
      onError: (_) => add(const _AdminStreamUpdated()),
    ));
  }

  Future<void> _onStreamUpdated(
      _AdminStreamUpdated event, Emitter<AdminState> emit) async {
    final targetDate = state.selectedDemandDate.isEmpty
        ? IstClock.tomorrowDateStr()
        : state.selectedDemandDate;
    final demand = await _repository.getDemandForDate(targetDate);
    emit(
      state.copyWith(
        isLoading: false,
        users: event.users,
        subscriptions: event.subscriptions,
        products: event.products,
        offers: event.offers,
        complaints: event.complaints,
        deliveries: event.deliveries,
        settings: event.settings,
        demandSheet: demand,
      ),
    );
  }

  Future<void> _onDemandDateChanged(
      AdminDemandDateChanged event, Emitter<AdminState> emit) async {
    final demand = await _repository.getDemandForDate(event.dateStr);
    emit(state.copyWith(
      selectedDemandDate: event.dateStr,
      demandSheet: demand,
    ));
  }

  Future<void> _onProductSaved(
      AdminProductSaved event, Emitter<AdminState> emit) async {
    await _repository.saveProduct(event.product);
    emit(state.copyWith(
      feedbackMessage: 'Saved product ${event.product.name}.',
      isError: false,
    ));
  }

  Future<void> _onOfferSaved(
      AdminOfferSaved event, Emitter<AdminState> emit) async {
    await _repository.saveOffer(event.offer);
    emit(state.copyWith(
      feedbackMessage: 'Saved offer ${event.offer.title}.',
      isError: false,
    ));
  }

  Future<void> _onWalletAdjusted(
      AdminWalletAdjusted event, Emitter<AdminState> emit) async {
    try {
      await _repository.manualWalletAdjustment(
        userId: event.userId,
        amount: event.amount,
        isCredit: event.isCredit,
        reason: event.reason,
        adminUid: event.adminUid,
      );
      emit(state.copyWith(
        feedbackMessage: 'Wallet adjusted successfully.',
        isError: false,
      ));
    } catch (e) {
      emit(state.copyWith(
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  Future<void> _onCustomerAssigned(
      AdminCustomerAssigned event, Emitter<AdminState> emit) async {
    await _repository.assignCustomerToRider(
      customerUid: event.customerUid,
      riderId: event.riderId,
      stopOrder: event.stopOrder,
    );
    emit(state.copyWith(
      feedbackMessage: 'Customer route assignment updated.',
      isError: false,
    ));
  }

  Future<void> _onRiderAdded(
      AdminRiderAdded event, Emitter<AdminState> emit) async {
    await _repository.addRider(
      name: event.name,
      phone: event.phone,
      neighborhood: event.neighborhood,
    );
    emit(state.copyWith(
      feedbackMessage: 'Added rider ${event.name}.',
      isError: false,
    ));
  }

  Future<void> _onComplaintResolved(
      AdminComplaintResolved event, Emitter<AdminState> emit) async {
    await _repository.resolveComplaint(
      complaintId: event.complaintId,
      refund: event.refund,
      refundAmount: event.refundAmount,
      adminNote: event.adminNote,
    );
    emit(state.copyWith(
      feedbackMessage:
          event.refund ? 'Complaint refunded to wallet.' : 'Complaint resolved.',
      isError: false,
    ));
  }

  Future<void> _onSettingsUpdated(
      AdminSettingsUpdated event, Emitter<AdminState> emit) async {
    await _repository.updateSettings(event.settings);
    emit(state.copyWith(
      feedbackMessage: 'Cutoff & lockout settings updated.',
      isError: false,
    ));
  }

  Future<void> _onLockoutSweep(
      AdminLockoutSweepTriggered event, Emitter<AdminState> emit) async {
    final count = await _repository.runLockoutSweep(IstClock.todayDateStr());
    emit(state.copyWith(
      feedbackMessage:
          '7:00 AM lockout sweep completed: $count open stops marked missed.',
      isError: false,
    ));
  }

  Future<void> _onReseedDemo(
      AdminReseedDemoRequested event, Emitter<AdminState> emit) async {
    try {
      await _repository.reseedDemoData();
      emit(state.copyWith(
        feedbackMessage:
            'Firebase Firestore seeded with 6 products, 20 customers, 2 riders & 7 days history!',
        isError: false,
      ));
    } catch (e) {
      emit(state.copyWith(
        feedbackMessage:
            'Firestore seed blocked: enable Cloud Firestore & Anonymous Auth in Firebase Console (${e.toString()}).',
        isError: true,
      ));
    }
  }

  void _onClearFeedback(AdminClearFeedback event, Emitter<AdminState> emit) {
    emit(state.copyWith(clearFeedback: true));
  }

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
