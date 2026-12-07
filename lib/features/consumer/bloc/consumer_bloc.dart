import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/models/models.dart';
import '../../../core/repositories/dairy_repository.dart';
import '../../../core/services/ist_clock.dart';

abstract class ConsumerEvent extends Equatable {
  const ConsumerEvent();
  @override
  List<Object?> get props => [];
}

class ConsumerStarted extends ConsumerEvent {
  const ConsumerStarted(this.userId, {this.initialUser});
  final String userId;
  final UserProfile? initialUser;
  @override
  List<Object?> get props => [userId, initialUser];
}

class _ConsumerDataUpdated extends ConsumerEvent {
  const _ConsumerDataUpdated({
    this.user,
    this.products,
    this.subscriptions,
    this.deliveries,
    this.transactions,
    this.offers,
    this.settings,
  });

  final UserProfile? user;
  final List<Product>? products;
  final List<Subscription>? subscriptions;
  final List<DeliveryStop>? deliveries;
  final List<WalletTransaction>? transactions;
  final List<Offer>? offers;
  final AppSettings? settings;
}

class ConsumerSubscriptionSaved extends ConsumerEvent {
  const ConsumerSubscriptionSaved({
    this.subscriptionId,
    required this.productId,
    required this.quantity,
    required this.frequency,
    required this.weekdays,
    required this.startDate,
    required this.deliveryInstructions,
    this.pauseStartDate,
    this.pauseEndDate,
  });

  final String? subscriptionId;
  final String productId;
  final int quantity;
  final SubscriptionFrequency frequency;
  final List<int> weekdays;
  final String startDate;
  final String deliveryInstructions;
  final String? pauseStartDate;
  final String? pauseEndDate;
}

class ConsumerSkipDateToggled extends ConsumerEvent {
  const ConsumerSkipDateToggled({
    required this.targetDate,
    required this.isSkipped,
  });

  final String targetDate;
  final bool isSkipped;
}

class ConsumerAddonAdded extends ConsumerEvent {
  const ConsumerAddonAdded({
    required this.targetDate,
    required this.productId,
    required this.quantity,
  });

  final String targetDate;
  final String productId;
  final int quantity;
}

class ConsumerInstructionsUpdated extends ConsumerEvent {
  const ConsumerInstructionsUpdated(this.instructions);
  final String instructions;
}

class ConsumerComplaintSubmitted extends ConsumerEvent {
  const ConsumerComplaintSubmitted({
    required this.deliveryId,
    required this.deliveryDate,
    required this.category,
    required this.description,
    this.photoUrl,
  });

  final String deliveryId;
  final String deliveryDate;
  final String category;
  final String description;
  final String? photoUrl;
}

class ConsumerRazorpayOrderRequested extends ConsumerEvent {
  const ConsumerRazorpayOrderRequested({
    required this.amountInr,
    this.offerId,
  });

  final double amountInr;
  final String? offerId;
}

class ConsumerRazorpayPaymentVerified extends ConsumerEvent {
  const ConsumerRazorpayPaymentVerified({
    required this.orderId,
    required this.paymentId,
    required this.signature,
  });

  final String orderId;
  final String paymentId;
  final String signature;
}

class ConsumerClearTransient extends ConsumerEvent {
  const ConsumerClearTransient();
}

class ConsumerState extends Equatable {
  const ConsumerState({
    this.isLoading = true,
    this.isBusy = false,
    this.user,
    this.products = const [],
    this.subscriptions = const [],
    this.deliveries = const [],
    this.transactions = const [],
    this.offers = const [],
    this.settings = const AppSettings(),
    this.feedbackMessage,
    this.isError = false,
    this.pendingRazorpayOrder,
  });

  final bool isLoading;
  final bool isBusy;
  final UserProfile? user;
  final List<Product> products;
  final List<Subscription> subscriptions;
  final List<DeliveryStop> deliveries;
  final List<WalletTransaction> transactions;
  final List<Offer> offers;
  final AppSettings settings;
  final String? feedbackMessage;
  final bool isError;
  final RazorpayOrderInfo? pendingRazorpayOrder;

  double get dailySubscriptionCost {
    return subscriptions
        .where((s) => s.status == SubscriptionStatus.active)
        .fold(0, (sum, s) => sum + s.dailyCost);
  }

  bool get isLowBalance {
    if (user == null || dailySubscriptionCost <= 0) return false;
    return user!.walletBalance < dailySubscriptionCost * 2;
  }

  DeliveryStop? deliveryForDate(String dateStr) {
    for (final d in deliveries) {
      if (d.deliveryDate == dateStr) return d;
    }
    return null;
  }

  DeliveryStop? get tomorrowDelivery =>
      deliveryForDate(IstClock.tomorrowDateStr());

  ConsumerState copyWith({
    bool? isLoading,
    bool? isBusy,
    UserProfile? user,
    List<Product>? products,
    List<Subscription>? subscriptions,
    List<DeliveryStop>? deliveries,
    List<WalletTransaction>? transactions,
    List<Offer>? offers,
    AppSettings? settings,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? isError,
    RazorpayOrderInfo? pendingRazorpayOrder,
    bool clearOrder = false,
  }) {
    return ConsumerState(
      isLoading: isLoading ?? this.isLoading,
      isBusy: isBusy ?? this.isBusy,
      user: user ?? this.user,
      products: products ?? this.products,
      subscriptions: subscriptions ?? this.subscriptions,
      deliveries: deliveries ?? this.deliveries,
      transactions: transactions ?? this.transactions,
      offers: offers ?? this.offers,
      settings: settings ?? this.settings,
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      isError: isError ?? this.isError,
      pendingRazorpayOrder: clearOrder
          ? null
          : (pendingRazorpayOrder ?? this.pendingRazorpayOrder),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isBusy,
        user,
        products,
        subscriptions,
        deliveries,
        transactions,
        offers,
        settings,
        feedbackMessage,
        isError,
        pendingRazorpayOrder,
      ];
}

class ConsumerBloc extends Bloc<ConsumerEvent, ConsumerState> {
  ConsumerBloc(this._repository) : super(const ConsumerState()) {
    on<ConsumerStarted>(_onStarted);
    on<_ConsumerDataUpdated>(_onDataUpdated);
    on<ConsumerSubscriptionSaved>(_onSubscriptionSaved);
    on<ConsumerSkipDateToggled>(_onSkipToggled);
    on<ConsumerAddonAdded>(_onAddonAdded);
    on<ConsumerInstructionsUpdated>(_onInstructionsUpdated);
    on<ConsumerComplaintSubmitted>(_onComplaintSubmitted);
    on<ConsumerRazorpayOrderRequested>(_onOrderRequested);
    on<ConsumerRazorpayPaymentVerified>(_onPaymentVerified);
    on<ConsumerClearTransient>(_onClearTransient);
  }

  final DairyRepository _repository;
  final List<StreamSubscription<dynamic>> _subs = [];
  String? _userId;

  Future<void> _onStarted(
      ConsumerStarted event, Emitter<ConsumerState> emit) async {
    _userId = event.userId;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();

    if (event.initialUser != null) {
      emit(state.copyWith(isLoading: false, user: event.initialUser));
    }

    _subs.add(_repository.watchUser(event.userId).listen(
      (u) => add(_ConsumerDataUpdated(user: u)),
      onError: (_) => add(const _ConsumerDataUpdated()),
    ));
    _subs.add(_repository.watchProducts().listen(
      (p) => add(_ConsumerDataUpdated(products: p)),
      onError: (_) => add(const _ConsumerDataUpdated()),
    ));
    _subs.add(_repository.watchUserSubscriptions(event.userId).listen(
      (s) => add(_ConsumerDataUpdated(subscriptions: s)),
      onError: (_) => add(const _ConsumerDataUpdated()),
    ));
    _subs.add(_repository.watchUserDeliveries(event.userId).listen(
      (d) => add(_ConsumerDataUpdated(deliveries: d)),
      onError: (_) => add(const _ConsumerDataUpdated()),
    ));
    _subs.add(_repository.watchUserTransactions(event.userId).listen(
      (t) => add(_ConsumerDataUpdated(transactions: t)),
      onError: (_) => add(const _ConsumerDataUpdated()),
    ));
    _subs.add(_repository.watchOffers().listen(
      (o) => add(_ConsumerDataUpdated(offers: o)),
      onError: (_) => add(const _ConsumerDataUpdated()),
    ));
    _subs.add(_repository.watchSettings().listen(
      (st) => add(_ConsumerDataUpdated(settings: st)),
      onError: (_) => add(const _ConsumerDataUpdated()),
    ));
  }

  void _onDataUpdated(
      _ConsumerDataUpdated event, Emitter<ConsumerState> emit) {
    emit(
      state.copyWith(
        isLoading: false,
        user: event.user,
        products: event.products,
        subscriptions: event.subscriptions,
        deliveries: event.deliveries,
        transactions: event.transactions,
        offers: event.offers,
        settings: event.settings,
      ),
    );
  }

  Future<void> _onSubscriptionSaved(
      ConsumerSubscriptionSaved event, Emitter<ConsumerState> emit) async {
    if (_userId == null) return;
    emit(state.copyWith(isBusy: true, clearFeedback: true));
    try {
      final res = await _repository.upsertSubscription(
        userId: _userId!,
        subscriptionId: event.subscriptionId,
        productId: event.productId,
        quantity: event.quantity,
        frequency: event.frequency,
        weekdays: event.weekdays,
        startDate: event.startDate,
        deliveryInstructions: event.deliveryInstructions,
        pauseStartDate: event.pauseStartDate,
        pauseEndDate: event.pauseEndDate,
      );
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: res.message,
        isError: !res.ok,
      ));
    } catch (e) {
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  Future<void> _onSkipToggled(
      ConsumerSkipDateToggled event, Emitter<ConsumerState> emit) async {
    if (_userId == null) return;
    emit(state.copyWith(isBusy: true, clearFeedback: true));
    try {
      final res = await _repository.toggleSkipDate(
        userId: _userId!,
        targetDate: event.targetDate,
        isSkipped: event.isSkipped,
      );
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: res.message,
        isError: !res.ok,
      ));
    } catch (e) {
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  Future<void> _onAddonAdded(
      ConsumerAddonAdded event, Emitter<ConsumerState> emit) async {
    if (_userId == null) return;
    emit(state.copyWith(isBusy: true, clearFeedback: true));
    try {
      final res = await _repository.addOneTimeAddon(
        userId: _userId!,
        targetDate: event.targetDate,
        productId: event.productId,
        quantity: event.quantity,
      );
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: res.message,
        isError: !res.ok,
      ));
    } catch (e) {
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  Future<void> _onInstructionsUpdated(
      ConsumerInstructionsUpdated event, Emitter<ConsumerState> emit) async {
    if (_userId == null) return;
    try {
      await _repository.updateDeliveryInstructions(_userId!, event.instructions);
      emit(state.copyWith(
        feedbackMessage: 'Delivery instructions updated.',
        isError: false,
      ));
    } catch (e) {
      emit(state.copyWith(
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  Future<void> _onComplaintSubmitted(
      ConsumerComplaintSubmitted event, Emitter<ConsumerState> emit) async {
    if (_userId == null || state.user == null) return;
    emit(state.copyWith(isBusy: true, clearFeedback: true));
    try {
      await _repository.submitComplaint(
        userId: _userId!,
        customerName: state.user!.name,
        deliveryId: event.deliveryId,
        deliveryDate: event.deliveryDate,
        category: event.category,
        description: event.description,
        photoUrl: event.photoUrl,
      );
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: 'Complaint submitted to support team.',
        isError: false,
      ));
    } catch (e) {
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  Future<void> _onOrderRequested(
      ConsumerRazorpayOrderRequested event, Emitter<ConsumerState> emit) async {
    if (_userId == null) return;
    emit(state.copyWith(isBusy: true, clearOrder: true, clearFeedback: true));
    try {
      final order = await _repository.createRazorpayOrder(
        userId: _userId!,
        amountInr: event.amountInr,
        offerId: event.offerId,
      );
      emit(state.copyWith(isBusy: false, pendingRazorpayOrder: order));
    } catch (e) {
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  Future<void> _onPaymentVerified(
      ConsumerRazorpayPaymentVerified event, Emitter<ConsumerState> emit) async {
    if (_userId == null) return;
    emit(state.copyWith(isBusy: true, clearOrder: true));
    try {
      final res = await _repository.verifyRazorpayPayment(
        userId: _userId!,
        orderId: event.orderId,
        paymentId: event.paymentId,
        signature: event.signature,
      );
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: res.message,
        isError: !res.ok,
      ));
    } catch (e) {
      emit(state.copyWith(
        isBusy: false,
        feedbackMessage: e.toString(),
        isError: true,
      ));
    }
  }

  void _onClearTransient(
      ConsumerClearTransient event, Emitter<ConsumerState> emit) {
    emit(state.copyWith(clearFeedback: true, clearOrder: true));
  }

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
