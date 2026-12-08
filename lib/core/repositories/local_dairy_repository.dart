import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/ist_clock.dart';
import 'dairy_repository.dart';
import 'seed_data_factory.dart';

/// Shared in-memory reactive repository mirroring backend Cloud Functions/Firestore rules.
/// Active when `firebase_options.dart` still holds placeholder keys so the entire app
/// works out-of-the-box with one source of truth across Consumer, Rider, and Admin.
class LocalDairyRepository implements DairyRepository {
  LocalDairyRepository({
    DateTime? initialNowUtc,
    this.persistToPrefs = false,
  }) {
    final bundle = SeedDataFactory.create(nowUtc: initialNowUtc);
    _settings = bundle.settings;
    _products = List.of(bundle.products);
    _users = List.of(bundle.users);
    _subscriptions = List.of(bundle.subscriptions);
    _deliveries = List.of(bundle.deliveries);
    _transactions = List.of(bundle.transactions);
    _offers = List.of(bundle.offers);
    _complaints = List.of(bundle.complaints);
  }

  final bool persistToPrefs;
  static const _storePrefsKey = 'dd_local_store_v1';

  late AppSettings _settings;
  late List<Product> _products;
  late List<UserProfile> _users;
  late List<Subscription> _subscriptions;
  late List<DeliveryStop> _deliveries;
  late List<WalletTransaction> _transactions;
  late List<Offer> _offers;
  late List<Complaint> _complaints;
  final Map<String, Map<String, dynamic>> _pendingOrders = {};
  final Set<String> _processedIdempotencyKeys = {};
  UserProfile? _currentUser;

  final _tick = StreamController<int>.broadcast();
  int _version = 0;

  @override
  Future<void> init() async {
    if (!persistToPrefs) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storePrefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (data['settings'] != null) {
        _settings = AppSettings.fromMap(
            Map<String, dynamic>.from(data['settings'] as Map));
      }
      if (data['products'] != null) {
        _products = (data['products'] as List<dynamic>)
            .map((e) => Product.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['users'] != null) {
        _users = (data['users'] as List<dynamic>)
            .map((e) => UserProfile.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['subscriptions'] != null) {
        _subscriptions = (data['subscriptions'] as List<dynamic>)
            .map((e) =>
                Subscription.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['deliveries'] != null) {
        _deliveries = (data['deliveries'] as List<dynamic>)
            .map((e) =>
                DeliveryStop.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['transactions'] != null) {
        _transactions = (data['transactions'] as List<dynamic>)
            .map((e) =>
                WalletTransaction.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['offers'] != null) {
        _offers = (data['offers'] as List<dynamic>)
            .map((e) => Offer.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['complaints'] != null) {
        _complaints = (data['complaints'] as List<dynamic>)
            .map((e) => Complaint.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['idempotencyKeys'] != null) {
        _processedIdempotencyKeys
          ..clear()
          ..addAll(List<String>.from(data['idempotencyKeys'] as List));
      }
    } catch (_) {}
  }

  Future<void> _saveToPrefs() async {
    if (!persistToPrefs) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'settings': _settings.toMap(),
        'products': _products.map((e) => e.toMap()).toList(),
        'users': _users.map((e) => e.toMap()).toList(),
        'subscriptions': _subscriptions.map((e) => e.toMap()).toList(),
        'deliveries': _deliveries.map((e) => e.toMap()).toList(),
        'transactions': _transactions.map((e) => e.toMap()).toList(),
        'offers': _offers.map((e) => e.toMap()).toList(),
        'complaints': _complaints.map((e) => e.toMap()).toList(),
        'idempotencyKeys': _processedIdempotencyKeys.toList(),
      });
      await prefs.setString(_storePrefsKey, payload);
    } catch (_) {}
  }

  void _emit() {
    _version++;
    if (!_tick.isClosed) _tick.add(_version);
    unawaited(_saveToPrefs());
  }

  Stream<T> _reactive<T>(T Function() selector) {
    return Stream<T>.multi((controller) {
      controller.add(selector());
      final sub = _tick.stream.listen(
        (_) {
          if (!controller.isClosed) controller.add(selector());
        },
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<UserProfile> loginWithPhoneOtp({
    required String phone,
    required String otp,
    String? name,
  }) async {
    if (otp != '123456') {
      throw Exception('Invalid OTP.');
    }
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final normalized = phone.startsWith('+')
        ? phone
        : '+91${digits.length >= 10 ? digits.substring(digits.length - 10) : digits}';

    final idx = _users.indexWhere((u) => u.phone == normalized);
    if (idx >= 0) {
      _currentUser = _users[idx];
      return _currentUser!;
    }

    final created = UserProfile(
      uid: 'user_$digits',
      name: (name != null && name.trim().isNotEmpty) ? name.trim() : 'New Consumer',
      phone: normalized,
      role: UserRole.consumer,
      address: 'HSR Layout Sector 2, Bengaluru',
      neighborhood: 'HSR Layout',
      assignedRiderId: 'rider_1',
      stopOrder: _users.length + 1,
      referralCode: 'DAIRY${digits.substring(digits.length - 4)}',
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
    _users.add(created);
    _currentUser = created;
    _emit();
    return created;
  }

  @override
  Future<UserProfile?> getCurrentUser() async => _currentUser;

  @override
  Future<UserProfile?> getCachedCurrentUser() async => _currentUser;

  @override
  Future<void> logout() async {
    _currentUser = null;
  }

  @override
  Stream<AppSettings> watchSettings() => _reactive(() => _settings);

  @override
  Stream<UserProfile?> watchUser(String uid) => _reactive(() {
        final idx = _users.indexWhere((u) => u.uid == uid);
        return idx >= 0 ? _users[idx] : null;
      });

  @override
  Stream<List<Product>> watchProducts() => _reactive(() => List.of(_products));

  @override
  Stream<List<Subscription>> watchUserSubscriptions(String userId) => _reactive(
        () => _subscriptions.where((s) => s.userId == userId).toList(),
      );

  @override
  Stream<List<DeliveryStop>> watchUserDeliveries(String userId) => _reactive(
        () => _deliveries.where((d) => d.userId == userId).toList()
          ..sort((a, b) => b.deliveryDate.compareTo(a.deliveryDate)),
      );

  @override
  Stream<List<WalletTransaction>> watchUserTransactions(String userId) =>
      _reactive(
        () => _transactions.where((t) => t.userId == userId).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  @override
  Stream<List<Offer>> watchOffers() => _reactive(() => List.of(_offers));

  @override
  Stream<List<Complaint>> watchComplaints() =>
      _reactive(() => List.of(_complaints)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  void _syncDeliveryStopForUserDate(String userId, String dateStr,
      {bool forceSkip = false, List<DeliveryItem> addons = const []}) {
    final userIdx = _users.indexWhere((u) => u.uid == userId);
    if (userIdx < 0) return;
    final user = _users[userIdx];

    final delId = '${userId}_$dateStr';
    final existingIdx = _deliveries.indexWhere((d) => d.id == delId);
    if (existingIdx >= 0) {
      final st = _deliveries[existingIdx].status;
      if (st == DeliveryStatus.delivered || st == DeliveryStatus.notDelivered) {
        return;
      }
    }

    if (forceSkip) {
      final skipped = DeliveryStop(
        id: delId,
        userId: userId,
        customerName: user.name,
        customerPhone: user.phone,
        address: user.address,
        neighborhood: user.neighborhood,
        lat: user.lat,
        lng: user.lng,
        riderId: user.assignedRiderId ?? 'rider_1',
        stopOrder: user.stopOrder,
        deliveryDate: dateStr,
        items: const [],
        totalAmount: 0,
        deliveryInstructions: user.deliveryInstructions,
        status: DeliveryStatus.skipped,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );
      if (existingIdx >= 0) {
        _deliveries[existingIdx] = skipped;
      } else {
        _deliveries.add(skipped);
      }
      return;
    }

    final existingAddons = addons.isNotEmpty
        ? addons
        : (existingIdx >= 0
            ? _deliveries[existingIdx].items.where((i) => i.isAddon).toList()
            : <DeliveryItem>[]);

    final subItems = _subscriptions
        .where((s) => s.userId == userId && s.isActiveOnDate(dateStr))
        .map((s) => DeliveryItem(
              productId: s.productId,
              productName: s.productName,
              productUnit: s.productUnit,
              unitPrice: s.unitPrice,
              quantity: s.quantity,
            ))
        .toList();

    final allItems = [...subItems, ...existingAddons];
    if (allItems.isEmpty) {
      if (existingIdx >= 0) _deliveries.removeAt(existingIdx);
      return;
    }

    final total = allItems.fold<double>(
        0, (sum, item) => sum + item.unitPrice * item.quantity);

    final updated = DeliveryStop(
      id: delId,
      userId: userId,
      customerName: user.name,
      customerPhone: user.phone,
      address: user.address,
      neighborhood: user.neighborhood,
      lat: user.lat,
      lng: user.lng,
      riderId: user.assignedRiderId ?? 'rider_1',
      stopOrder: user.stopOrder,
      deliveryDate: dateStr,
      items: allItems,
      totalAmount: total,
      deliveryInstructions: user.deliveryInstructions,
      status: DeliveryStatus.pending,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );

    if (existingIdx >= 0) {
      _deliveries[existingIdx] = updated;
    } else {
      _deliveries.add(updated);
    }
  }

  @override
  Future<ActionResult> upsertSubscription({
    required String userId,
    String? subscriptionId,
    required String productId,
    required int quantity,
    required SubscriptionFrequency frequency,
    required List<int> weekdays,
    required String startDate,
    required String deliveryInstructions,
    String? pauseStartDate,
    String? pauseEndDate,
    DateTime? nowOverrideUtc,
  }) async {
    final nowUtc = nowOverrideUtc ?? DateTime.now().toUtc();
    final tomorrow = IstClock.tomorrowDateStr(nowUtc);
    final dayAfter = IstClock.dayAfterTomorrowDateStr(nowUtc);
    final earliest = IstClock.earliestEffectiveDate(_settings, overrideUtc: nowUtc);
    final cutoffApplied =
        earliest.compareTo(tomorrow) > 0 && startDate.compareTo(tomorrow) <= 0;

    final product = _products.firstWhere((p) => p.id == productId);
    final effectiveStart =
        startDate.compareTo(earliest) > 0 ? startDate : earliest;

    final subId = subscriptionId ?? 'sub_${userId}_$productId';
    final sub = Subscription(
      id: subId,
      userId: userId,
      productId: product.id,
      productName: product.name,
      productUnit: product.unit,
      unitPrice: product.price,
      quantity: quantity.clamp(1, 20),
      frequency: frequency,
      weekdays: weekdays,
      startDate: effectiveStart,
      effectiveFromDate: earliest,
      pauseStartDate: pauseStartDate,
      pauseEndDate: pauseEndDate,
      deliveryInstructions: deliveryInstructions,
      updatedAt: nowUtc.toIso8601String(),
    );

    final idx = _subscriptions.indexWhere((s) => s.id == subId);
    if (idx >= 0) {
      _subscriptions[idx] = sub;
    } else {
      _subscriptions.add(sub);
    }

    final uIdx = _users.indexWhere((u) => u.uid == userId);
    if (uIdx >= 0) {
      _users[uIdx] =
          _users[uIdx].copyWith(deliveryInstructions: deliveryInstructions);
    }

    _syncDeliveryStopForUserDate(userId, tomorrow);
    _syncDeliveryStopForUserDate(userId, dayAfter);
    _emit();

    return ActionResult(
      ok: true,
      cutoffApplied: cutoffApplied,
      message: cutoffApplied
          ? 'Updated! Changes made after 8:00 PM IST apply from $dayAfter.'
          : 'Subscription saved for $effectiveStart.',
    );
  }

  @override
  Future<ActionResult> toggleSkipDate({
    required String userId,
    required String targetDate,
    required bool isSkipped,
    DateTime? nowOverrideUtc,
  }) async {
    final nowUtc = nowOverrideUtc ?? DateTime.now().toUtc();
    if (!IstClock.canModifyDate(targetDate, _settings, overrideUtc: nowUtc)) {
      final earliest =
          IstClock.earliestEffectiveDate(_settings, overrideUtc: nowUtc);
      return ActionResult(
        ok: false,
        cutoffApplied: true,
        message:
            'Past 8:00 PM IST cutoff. Changes apply from $earliest (day after tomorrow).',
      );
    }

    _syncDeliveryStopForUserDate(userId, targetDate, forceSkip: isSkipped);
    _emit();
    return ActionResult(
      ok: true,
      message: isSkipped
          ? 'Skipped $targetDate. Removed from rider route & admin demand.'
          : 'Restored delivery for $targetDate.',
    );
  }

  @override
  Future<ActionResult> addOneTimeAddon({
    required String userId,
    required String targetDate,
    required String productId,
    required int quantity,
    DateTime? nowOverrideUtc,
  }) async {
    final nowUtc = nowOverrideUtc ?? DateTime.now().toUtc();
    if (!IstClock.canModifyDate(targetDate, _settings, overrideUtc: nowUtc)) {
      final earliest =
          IstClock.earliestEffectiveDate(_settings, overrideUtc: nowUtc);
      return ActionResult(
        ok: false,
        cutoffApplied: true,
        message: 'Past 8:00 PM IST cutoff. Add-ons apply from $earliest.',
      );
    }

    final product = _products.firstWhere((p) => p.id == productId);
    final delId = '${userId}_$targetDate';
    final existingIdx = _deliveries.indexWhere((d) => d.id == delId);
    final currentAddons = existingIdx >= 0
        ? _deliveries[existingIdx].items.where((i) => i.isAddon).toList()
        : <DeliveryItem>[];

    currentAddons.add(
      DeliveryItem(
        productId: product.id,
        productName: product.name,
        productUnit: product.unit,
        unitPrice: product.price,
        quantity: quantity,
        isAddon: true,
      ),
    );
    _syncDeliveryStopForUserDate(userId, targetDate, addons: currentAddons);
    _emit();
    return ActionResult(
      ok: true,
      message: 'Added ${quantity}x ${product.name} for $targetDate.',
    );
  }

  @override
  Future<void> updateDeliveryInstructions(
      String userId, String instructions) async {
    final uIdx = _users.indexWhere((u) => u.uid == userId);
    if (uIdx >= 0) {
      _users[uIdx] = _users[uIdx].copyWith(deliveryInstructions: instructions);
      _emit();
    }
  }

  @override
  Future<void> submitComplaint({
    required String userId,
    required String customerName,
    required String deliveryId,
    required String deliveryDate,
    required String category,
    required String description,
    String? photoUrl,
  }) async {
    _complaints.add(
      Complaint(
        id: 'comp_${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        customerName: customerName,
        deliveryId: deliveryId,
        deliveryDate: deliveryDate,
        category: category,
        description: description,
        photoUrl: photoUrl,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
    _emit();
  }

  @override
  Future<RazorpayOrderInfo> createRazorpayOrder({
    required String userId,
    required double amountInr,
    String? offerId,
  }) async {
    final user = _users.firstWhere((u) => u.uid == userId);
    final today = IstClock.todayDateStr();
    double previewBonus = 0;
    String? validOfferId;

    if (offerId != null) {
      final offerIdx = _offers.indexWhere((o) => o.id == offerId);
      if (offerIdx >= 0) {
        final offer = _offers[offerIdx];
        final used = user.usedOfferCounts[offer.id] ?? 0;
        if (offer.isActive &&
            used < offer.usageLimitPerCustomer &&
            today.compareTo(offer.startDate) >= 0 &&
            today.compareTo(offer.endDate) <= 0) {
          if (offer.type == OfferType.bonusCredit &&
              amountInr >= (offer.minRechargeAmount ?? 0)) {
            previewBonus = offer.value;
            validOfferId = offer.id;
          } else if (offer.type == OfferType.freeDays &&
              amountInr >= (offer.minRechargeAmount ?? 1800)) {
            previewBonus = offer.value * 60;
            validOfferId = offer.id;
          }
        }
      }
    }

    final orderId = 'order_test_${DateTime.now().millisecondsSinceEpoch}';
    _pendingOrders[orderId] = {
      'userId': userId,
      'amountInr': amountInr,
      'offerId': validOfferId,
      'bonusInr': previewBonus,
    };
    return RazorpayOrderInfo(
      orderId: orderId,
      amountPaise: (amountInr * 100).round(),
      keyId: _settings.razorpayKeyId.trim().isNotEmpty
          ? _settings.razorpayKeyId.trim()
          : AppConfig.razorpayTestKeyId,
      previewBonusInr: previewBonus,
      appliedOfferId: validOfferId,
    );
  }

  @override
  Future<ActionResult> verifyRazorpayPayment({
    required String userId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final idempKey = 'rzp_$paymentId';
    if (_processedIdempotencyKeys.contains(idempKey)) {
      return const ActionResult(ok: true, message: 'Already credited.');
    }
    final order = _pendingOrders[orderId];
    if (order == null) {
      return const ActionResult(ok: false, message: 'Order not found.');
    }
    _processedIdempotencyKeys.add(idempKey);

    final amountInr = order['amountInr'] as double;
    final offerId = order['offerId'] as String?;
    final bonusInr = (order['bonusInr'] as double?) ?? 0;

    final now = DateTime.now().toUtc();
    final istDate = IstClock.todayDateStr(now);
    final uIdx = _users.indexWhere((u) => u.uid == userId);
    if (uIdx < 0) return const ActionResult(ok: false, message: 'User missing.');

    var balance = _users[uIdx].walletBalance + amountInr;
    _transactions.add(
      WalletTransaction(
        id: idempKey,
        userId: userId,
        type: WalletTxType.credit,
        amount: amountInr,
        title: 'Wallet Credit',
        description: 'Razorpay Recharge ($paymentId)',
        referenceId: paymentId,
        idempotencyKey: idempKey,
        createdAt: now.toIso8601String(),
        istDate: istDate,
      ),
    );

    if (offerId != null && bonusInr > 0) {
      final oIdx = _offers.indexWhere((o) => o.id == offerId);
      if (oIdx >= 0) {
        balance += bonusInr;
        _transactions.add(
          WalletTransaction(
            id: 'offer_${offerId}_$paymentId',
            userId: userId,
            type: WalletTxType.offer,
            amount: bonusInr,
            title: 'Offer Credit',
            description: _offers[oIdx].title,
            referenceId: offerId,
            idempotencyKey: 'offer_${offerId}_$paymentId',
            createdAt: now.toIso8601String(),
            istDate: istDate,
          ),
        );
        _offers[oIdx] = _offers[oIdx].copyWith(
          usedCount: _offers[oIdx].usedCount + 1,
          totalDiscountGiven: _offers[oIdx].totalDiscountGiven + bonusInr,
        );
        final usedMap = Map<String, int>.from(_users[uIdx].usedOfferCounts);
        usedMap[offerId] = (usedMap[offerId] ?? 0) + 1;
        _users[uIdx] = _users[uIdx].copyWith(usedOfferCounts: usedMap);
      }
    }

    _users[uIdx] = _users[uIdx].copyWith(walletBalance: balance);
    _emit();
    await _saveToPrefs();

    return ActionResult(
      ok: true,
      message: bonusInr > 0
          ? 'Recharged ₹${amountInr.toInt()} + ₹${bonusInr.toInt()} offer bonus!'
          : 'Recharged ₹${amountInr.toInt()} successfully!',
    );
  }

  @override
  Stream<List<DeliveryStop>> watchRiderRoute(String riderId, String dateStr) =>
      _reactive(
        () => _deliveries
            .where((d) =>
                d.riderId == riderId &&
                d.deliveryDate == dateStr &&
                d.status != DeliveryStatus.skipped)
            .toList()
          ..sort((a, b) => a.stopOrder.compareTo(b.stopOrder)),
      );

  @override
  Future<SyncBatchItemResult> markDeliveryStop({
    required String riderId,
    required String deliveryId,
    required DeliveryStatus status,
    NotDeliveredReason? notDeliveredReason,
    String? proofPhotoUrl,
    double? proofLat,
    double? proofLng,
    int bottlesCollected = 0,
    double codCollected = 0,
    required String actionId,
    String? offlineCapturedAtIso,
    DateTime? nowOverrideUtc,
  }) async {
    final nowUtc = nowOverrideUtc ?? DateTime.now().toUtc();
    final ist = IstClock.nowIst(nowUtc);
    final idx = _deliveries.indexWhere((d) => d.id == deliveryId);
    if (idx < 0) {
      return SyncBatchItemResult(
        actionId: actionId,
        status: 'rejected',
        reason: 'Stop not found.',
      );
    }

    final stop = _deliveries[idx];
    final isSweepOverride =
        stop.status == DeliveryStatus.notDelivered &&
        stop.notDeliveredReason == NotDeliveredReason.missedDeliveryWindow &&
        offlineCapturedAtIso != null;
    if (stop.syncedActionId == actionId ||
        stop.status == DeliveryStatus.delivered ||
        (stop.status == DeliveryStatus.notDelivered && !isSweepOverride)) {
      return SyncBatchItemResult(actionId: actionId, status: 'duplicate');
    }

    // Lockout enforcement (7:00 AM IST default)
    final isLockedNow = IstClock.isAfterLockout(_settings, overrideUtc: nowUtc);
    if (isLockedNow) {
      if (offlineCapturedAtIso == null) {
        return SyncBatchItemResult(
          actionId: actionId,
          status: 'rejected',
          reason:
              'Delivery lockout (${IstClock.formatTimeLabel(_settings.lockoutHourIst, _settings.lockoutMinuteIst)}) passed.',
        );
      }
      final capturedUtc = DateTime.tryParse(offlineCapturedAtIso)?.toUtc();
      if (capturedUtc == null ||
          IstClock.isAfterLockout(_settings, overrideUtc: capturedUtc)) {
        return SyncBatchItemResult(
          actionId: actionId,
          status: 'rejected',
          reason: 'Offline action was recorded after lockout.',
        );
      }
      final graceEndMins =
          _settings.lockoutHourIst * 60 + _settings.lockoutMinuteIst + _settings.offlineGraceMinutes;
      final nowMins = ist.hour * 60 + ist.minute;
      if (nowMins > graceEndMins) {
        return SyncBatchItemResult(
          actionId: actionId,
          status: 'rejected',
          reason: 'Offline sync grace window expired.',
        );
      }
    }

    final uIdx = _users.indexWhere((u) => u.uid == stop.userId);
    if (uIdx < 0) {
      return SyncBatchItemResult(
        actionId: actionId,
        status: 'rejected',
        reason: 'Customer missing.',
      );
    }

    if (status == DeliveryStatus.notDelivered) {
      final reason =
          notDeliveredReason ?? NotDeliveredReason.customerUnavailable;
      _deliveries[idx] = stop.copyWith(
        status: DeliveryStatus.notDelivered,
        notDeliveredReason: reason,
        syncedActionId: actionId,
        walletDebited: false,
        updatedAt: nowUtc.toIso8601String(),
      );
      if (reason != NotDeliveredReason.missedDeliveryWindow) {
        _users[uIdx] = _users[uIdx].copyWith(streakCount: 0);
      }
      _emit();
      return SyncBatchItemResult(actionId: actionId, status: 'processed');
    }

    // Delivered
    final debitKey = 'delivery_${stop.id}';
    var walletDebited = false;
    var balance = _users[uIdx].walletBalance;
    var streak = _users[uIdx].streakCount;
    final badges = List<String>.from(_users[uIdx].earnedBadges);

    // Evaluate active new-subscriber ₹1 milk offer if eligible
    var effectiveCharge = stop.totalAmount;
    final usedMap = Map<String, int>.from(_users[uIdx].usedOfferCounts);
    final priorDeliveredCount = _deliveries
        .where((d) =>
            d.userId == stop.userId && d.status == DeliveryStatus.delivered)
        .length;
    final todayStr = IstClock.todayDateStr(nowUtc);
    final newSubIdx = _offers.indexWhere((o) =>
        o.isActive &&
        o.type == OfferType.newSubDiscount &&
        todayStr.compareTo(o.startDate) >= 0 &&
        todayStr.compareTo(o.endDate) <= 0);
    if (newSubIdx >= 0 && priorDeliveredCount < 7) {
      final newSubOffer = _offers[newSubIdx];
      final used = usedMap[newSubOffer.id] ?? 0;
      final milkItems = stop.items.where((i) => !i.isAddon);
      if (used < newSubOffer.usageLimitPerCustomer && milkItems.isNotEmpty) {
        final firstMilk = milkItems.first;
        final promoPrice =
            newSubOffer.value < firstMilk.unitPrice ? newSubOffer.value : firstMilk.unitPrice;
        final discount = (firstMilk.unitPrice - promoPrice).clamp(0.0, effectiveCharge);
        if (discount > 0) {
          effectiveCharge = (effectiveCharge - discount).clamp(0.0, double.infinity);
          usedMap[newSubOffer.id] = used + 1;
          _offers[newSubIdx] = newSubOffer.copyWith(
            usedCount: newSubOffer.usedCount + 1,
            totalDiscountGiven: newSubOffer.totalDiscountGiven + discount,
          );
        }
      }
    }

    if (!_processedIdempotencyKeys.contains(debitKey) &&
        effectiveCharge > 0 &&
        codCollected < effectiveCharge) {
      if (balance >= effectiveCharge) {
        _processedIdempotencyKeys.add(debitKey);
        balance -= effectiveCharge;
        walletDebited = true;
        _transactions.add(
          WalletTransaction(
            id: debitKey,
            userId: stop.userId,
            type: WalletTxType.debit,
            amount: effectiveCharge,
            title: 'Milk Purchase',
            description: stop.items
                .map((i) => '${i.productName} x${i.quantity}')
                .join(', '),
            referenceId: stop.id,
            idempotencyKey: debitKey,
            createdAt: nowUtc.toIso8601String(),
            istDate: todayStr,
          ),
        );
        streak += 1;
        // Milestone checks (7, 30, 90 days)
        for (final milestone in const [
          ('streak_7', 7, 25.0, '7-Day Freshness Streak Bonus'),
          ('streak_30', 30, 60.0, '30-Day Streak — Free Curd Bonus'),
          ('streak_90', 90, 250.0, '90-Day Dairy Champion Bonus'),
        ]) {
          if (streak >= milestone.$2 && !badges.contains(milestone.$1)) {
            badges.add(milestone.$1);
            balance += milestone.$3;
            final mKey = 'milestone_${stop.userId}_${milestone.$2}';
            _transactions.add(
              WalletTransaction(
                id: mKey,
                userId: stop.userId,
                type: WalletTxType.offer,
                amount: milestone.$3,
                title: 'Milestone Reward',
                description: milestone.$4,
                idempotencyKey: mKey,
                createdAt: nowUtc.toIso8601String(),
                istDate: todayStr,
              ),
            );
          }
        }
      } else {
        streak = 0;
      }
    } else if (codCollected >= effectiveCharge) {
      streak += 1;
    }

    final bottlesDelivered = stop.items
        .where((i) => i.productName.toLowerCase().contains('milk'))
        .fold<int>(0, (s, i) => s + i.quantity);
    final nextBottles =
        (_users[uIdx].bottlesDueForReturn + bottlesDelivered - bottlesCollected)
            .clamp(0, 999);

    _users[uIdx] = _users[uIdx].copyWith(
      walletBalance: balance,
      streakCount: streak,
      longestStreak:
          streak > _users[uIdx].longestStreak ? streak : _users[uIdx].longestStreak,
      earnedBadges: badges,
      bottlesDueForReturn: nextBottles,
      usedOfferCounts: usedMap,
    );

    _deliveries[idx] = stop.copyWith(
      status: DeliveryStatus.delivered,
      proofPhotoUrl: proofPhotoUrl,
      proofLat: proofLat ?? stop.lat,
      proofLng: proofLng ?? stop.lng,
      proofTimestampIst:
          '${ist.hour.toString().padLeft(2, '0')}:${ist.minute.toString().padLeft(2, '0')} IST • ${IstClock.formatDate(ist)}',
      bottlesCollected: bottlesCollected,
      codCollected: codCollected,
      syncedActionId: actionId,
      walletDebited: walletDebited,
      updatedAt: nowUtc.toIso8601String(),
    );

    _emit();
    return SyncBatchItemResult(actionId: actionId, status: 'processed');
  }

  @override
  Future<List<SyncBatchItemResult>> syncOfflineActions(
    List<OfflineDeliveryAction> actions, {
    DateTime? nowOverrideUtc,
  }) async {
    final results = <SyncBatchItemResult>[];
    for (final act in actions) {
      results.add(
        await markDeliveryStop(
          riderId: act.riderId,
          deliveryId: act.deliveryId,
          status: act.status,
          notDeliveredReason: act.notDeliveredReason,
          proofPhotoUrl: act.proofPhotoUrl,
          proofLat: act.proofLat,
          proofLng: act.proofLng,
          bottlesCollected: act.bottlesCollected,
          codCollected: act.codCollected,
          actionId: act.actionId,
          offlineCapturedAtIso: act.capturedAtIso,
          nowOverrideUtc: nowOverrideUtc,
        ),
      );
    }
    return results;
  }

  @override
  Future<void> reorderRiderStops(
      String riderId, List<String> orderedStopIds) async {
    for (var i = 0; i < orderedStopIds.length; i++) {
      final idx = _deliveries.indexWhere((d) => d.id == orderedStopIds[i]);
      if (idx >= 0) {
        _deliveries[idx] = _deliveries[idx].copyWith(stopOrder: i + 1);
      }
    }
    _emit();
  }

  void syncCachedUser(UserProfile user) {
    final idx = _users.indexWhere((u) => u.uid == user.uid);
    if (idx >= 0) {
      if (_users[idx] == user) return;
      _users[idx] = user;
    } else {
      _users.add(user);
    }
    if (_currentUser?.uid == user.uid) {
      _currentUser = user;
    }
    _emit();
  }

  @override
  Stream<List<UserProfile>> watchAllUsers() =>
      _reactive(() => List.of(_users));

  @override
  Stream<List<Subscription>> watchAllSubscriptions() =>
      _reactive(() => List.of(_subscriptions));

  @override
  Stream<List<DeliveryStop>> watchDeliveriesForDate(String dateStr) =>
      _reactive(
        () => _deliveries.where((d) => d.deliveryDate == dateStr).toList(),
      );

  @override
  Stream<List<DeliveryStop>> watchAllDeliveries() =>
      _reactive(() => List.of(_deliveries));

  @override
  Future<DemandSheet> getDemandForDate(String targetDate,
      {DateTime? nowOverrideUtc}) async {
    final nowUtc = nowOverrideUtc ?? DateTime.now().toUtc();
    final earliest =
        IstClock.earliestEffectiveDate(_settings, overrideUtc: nowUtc);
    final isLocked = targetDate.compareTo(earliest) < 0;

    final map = <String, DemandLine>{};
    for (final stop in _deliveries.where((d) =>
        d.deliveryDate == targetDate && d.status != DeliveryStatus.skipped)) {
      for (final item in stop.items) {
        final prev = map[item.productId];
        if (prev != null) {
          map[item.productId] = DemandLine(
            productId: item.productId,
            productName: item.productName,
            productUnit: item.productUnit,
            totalQuantity: prev.totalQuantity + item.quantity,
            estimatedRevenue:
                prev.estimatedRevenue + item.unitPrice * item.quantity,
          );
        } else {
          map[item.productId] = DemandLine(
            productId: item.productId,
            productName: item.productName,
            productUnit: item.productUnit,
            totalQuantity: item.quantity,
            estimatedRevenue: item.unitPrice * item.quantity,
          );
        }
      }
    }
    return DemandSheet(
      targetDate: targetDate,
      isLocked: isLocked,
      lines: map.values.toList()
        ..sort((a, b) => a.productName.compareTo(b.productName)),
    );
  }

  @override
  Future<void> saveProduct(Product product) async {
    final idx = _products.indexWhere((p) => p.id == product.id);
    if (idx >= 0) {
      _products[idx] = product;
    } else {
      _products.add(product);
    }
    _emit();
  }

  @override
  Future<void> saveOffer(Offer offer) async {
    final idx = _offers.indexWhere((o) => o.id == offer.id);
    if (idx >= 0) {
      _offers[idx] = offer;
    } else {
      _offers.add(offer);
    }
    _emit();
  }

  @override
  Future<void> manualWalletAdjustment({
    required String userId,
    required double amount,
    required bool isCredit,
    required String reason,
    required String adminUid,
  }) async {
    if (reason.trim().isEmpty) throw Exception('Reason is required.');
    final uIdx = _users.indexWhere((u) => u.uid == userId);
    if (uIdx < 0) throw Exception('Customer not found.');
    final delta = isCredit ? amount : -amount;
    final nextBalance = _users[uIdx].walletBalance + delta;
    _users[uIdx] = _users[uIdx].copyWith(walletBalance: nextBalance);
    final now = DateTime.now().toUtc();
    final key = 'admin_adj_${userId}_${now.millisecondsSinceEpoch}';
    _transactions.add(
      WalletTransaction(
        id: key,
        userId: userId,
        type: isCredit ? WalletTxType.credit : WalletTxType.debit,
        amount: amount,
        title: isCredit ? 'Admin Credit' : 'Admin Debit',
        description: reason,
        referenceId: adminUid,
        idempotencyKey: key,
        createdAt: now.toIso8601String(),
        istDate: IstClock.todayDateStr(now),
      ),
    );
    _emit();
  }

  @override
  Future<void> assignCustomerToRider({
    required String customerUid,
    required String riderId,
    required int stopOrder,
  }) async {
    final uIdx = _users.indexWhere((u) => u.uid == customerUid);
    if (uIdx >= 0) {
      _users[uIdx] = _users[uIdx].copyWith(
        assignedRiderId: riderId,
        stopOrder: stopOrder,
      );
      for (var i = 0; i < _deliveries.length; i++) {
        if (_deliveries[i].userId == customerUid &&
            _deliveries[i].status == DeliveryStatus.pending) {
          final d = _deliveries[i];
          _deliveries[i] = DeliveryStop(
            id: d.id,
            userId: d.userId,
            customerName: d.customerName,
            customerPhone: d.customerPhone,
            address: d.address,
            neighborhood: d.neighborhood,
            lat: d.lat,
            lng: d.lng,
            riderId: riderId,
            stopOrder: stopOrder,
            deliveryDate: d.deliveryDate,
            items: d.items,
            totalAmount: d.totalAmount,
            deliveryInstructions: d.deliveryInstructions,
            status: d.status,
            updatedAt: DateTime.now().toUtc().toIso8601String(),
          );
        }
      }
      _emit();
    }
  }

  @override
  Future<void> addRider({
    required String name,
    required String phone,
    required String neighborhood,
  }) async {
    final uid = 'rider_${DateTime.now().millisecondsSinceEpoch}';
    _users.add(
      UserProfile(
        uid: uid,
        name: name,
        phone: phone,
        role: UserRole.rider,
        neighborhood: neighborhood,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
    _emit();
  }

  @override
  Future<void> resolveComplaint({
    required String complaintId,
    required bool refund,
    required double refundAmount,
    required String adminNote,
  }) async {
    final idx = _complaints.indexWhere((c) => c.id == complaintId);
    if (idx < 0) return;
    final comp = _complaints[idx];
    _complaints[idx] = comp.copyWith(
      status: refund ? 'refunded' : 'resolved',
      refundAmount: refund ? refundAmount : 0,
      adminNote: adminNote,
    );
    if (refund && refundAmount > 0) {
      await manualWalletAdjustment(
        userId: comp.userId,
        amount: refundAmount,
        isCredit: true,
        reason: 'Complaint refund: $adminNote',
        adminUid: 'admin_1',
      );
    }
    _emit();
  }

  @override
  Future<void> updateSettings(AppSettings settings) async {
    _settings = settings;
    _emit();
    await _saveToPrefs();
  }

  @override
  Future<int> runLockoutSweep(String dateStr) async {
    var count = 0;
    for (var i = 0; i < _deliveries.length; i++) {
      final d = _deliveries[i];
      if (d.deliveryDate == dateStr && d.status == DeliveryStatus.pending) {
        _deliveries[i] = d.copyWith(
          status: DeliveryStatus.notDelivered,
          notDeliveredReason: NotDeliveredReason.missedDeliveryWindow,
          walletDebited: false,
          updatedAt: DateTime.now().toUtc().toIso8601String(),
        );
        count++;
      }
    }
    _emit();
    return count;
  }

  @override
  Future<void> reseedDemoData() async {
    final bundle = SeedDataFactory.create();
    _settings = bundle.settings;
    _products = List.of(bundle.products);
    _users = List.of(bundle.users);
    _subscriptions = List.of(bundle.subscriptions);
    _deliveries = List.of(bundle.deliveries);
    _transactions = List.of(bundle.transactions);
    _offers = List.of(bundle.offers);
    _complaints = List.of(bundle.complaints);
    _processedIdempotencyKeys.clear();
    _pendingOrders.clear();
    _emit();
  }
}
