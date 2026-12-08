import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/ist_clock.dart';
import 'dairy_repository.dart';
import 'local_dairy_repository.dart';
import 'seed_data_factory.dart';

/// Pure Firebase repository using Firestore transactions, Firestore server timestamps,
/// Firebase Auth, and Firestore real-time streams, with fast timeout & sample-data
/// fallback if Firestore rules/network are unreachable.
class FirebaseDairyRepository implements DairyRepository {
  FirebaseDairyRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    LocalDairyRepository? fallback,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _fallback = fallback ?? LocalDairyRepository(persistToPrefs: true);

  @override
  Future<void> init() async {
    await _fallback.init();
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawSettings = prefs.getString(_cachedSettingsKey);
      if (rawSettings != null && rawSettings.isNotEmpty) {
        final cached = AppSettings.fromMap(
          Map<String, dynamic>.from(jsonDecode(rawSettings) as Map),
        );
        _latestSettings = cached;
        await _fallback.updateSettings(cached);
      }
    } catch (_) {}
    try {
      await _ensureAuthSession();
      final settingsSnap = await _db
          .collection('settings')
          .doc('app')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 2));
      if (settingsSnap.exists && settingsSnap.data() != null) {
        await _persistCachedSettings(
          AppSettings.fromMap(settingsSnap.data()!),
          syncFallback: true,
        );
      }
      _firestoreWritable = true;
    } catch (_) {
      _firestoreWritable = false;
    }
  }

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final LocalDairyRepository _fallback;
  static const _activeUidKey = 'dd_active_firebase_uid';
  static const _cachedUserKey = 'dd_cached_user_profile_v1';
  static const _cachedSettingsKey = 'dd_cached_settings_v1';

  AppSettings? _latestSettings;
  Duration? _serverClockOffset;
  DateTime? _lastClockSyncLocalUtc;
  bool _seededChecked = false;
  bool _firestoreWritable = true;
  final _fallbackModeTick = StreamController<void>.broadcast();

  Future<void> _persistCachedSettings(
    AppSettings settings, {
    bool syncFallback = true,
  }) async {
    _latestSettings = settings;
    if (syncFallback) {
      await _fallback.updateSettings(settings);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedSettingsKey, jsonEncode(settings.toMap()));
    } catch (_) {}
  }

  void _markFirestoreUnavailable() {
    if (_firestoreWritable) {
      _firestoreWritable = false;
      if (!_fallbackModeTick.isClosed) _fallbackModeTick.add(null);
    }
  }

  Future<T> _withFallback<T>(
    Future<T> Function() remote,
    Future<T> Function() local,
  ) async {
    if (!_firestoreWritable) return local();
    try {
      return await remote().timeout(const Duration(seconds: 12));
    } catch (_) {
      _markFirestoreUnavailable();
      return local();
    }
  }

  Future<void> _ensureAuthSession() async {
    if (_auth.currentUser != null) return;
    try {
      await _auth.signInAnonymously().timeout(const Duration(seconds: 3));
    } catch (_) {
      // Continues gracefully if Anonymous Auth is disabled in Firebase Console.
    }
  }

  /// Fetches authoritative UTC time from Firestore server so device clock
  /// manipulation cannot bypass 8:00 PM cutoff or 7:00 AM lockout.
  /// Caches offset for 60 seconds so transactions don't waste extra roundtrips.
  Future<DateTime> _serverNowUtc() async {
    final localNow = DateTime.now().toUtc();
    if (!_firestoreWritable) return localNow;
    if (_serverClockOffset != null &&
        _lastClockSyncLocalUtc != null &&
        localNow.difference(_lastClockSyncLocalUtc!).inSeconds < 60) {
      return localNow.add(_serverClockOffset!);
    }
    try {
      final ref = _db.collection('serverClock').doc('now');
      await ref
          .set({'ts': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 3));
      final snap = await ref
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 3));
      final ts = snap.data()?['ts'] as Timestamp?;
      if (ts != null) {
        final serverUtc = ts.toDate().toUtc();
        _serverClockOffset = serverUtc.difference(DateTime.now().toUtc());
        _lastClockSyncLocalUtc = DateTime.now().toUtc();
        return serverUtc;
      }
    } catch (_) {}
    return localNow;
  }

  Future<AppSettings> _fetchSettings() async {
    if (_firestoreWritable) {
      try {
        final snap = await _db
            .collection('settings')
            .doc('app')
            .get()
            .timeout(const Duration(seconds: 3));
        if (snap.exists && snap.data() != null) {
          final parsed = AppSettings.fromMap(snap.data()!);
          await _persistCachedSettings(parsed, syncFallback: true);
          return parsed;
        }
      } catch (_) {}
    }
    return _latestSettings ?? await _fallback.watchSettings().first;
  }

  Future<void> _ensureSeeded() async {
    if (_seededChecked) return;
    _seededChecked = true;
    try {
      final existing = await _db
          .collection('products')
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 4));
      if (existing.docs.isEmpty) {
        await reseedDemoData().timeout(const Duration(seconds: 8));
      }
    } catch (_) {
      _firestoreWritable = false;
    }
  }

  /// Wraps a Firestore stream so the UI never hangs on a loading spinner if
  /// Firestore is slow, offline, or returns permission-denied.
  Stream<T> _streamWithFallback<T>(
    Stream<T> firestoreStream,
    Stream<T> Function() fallbackStream, {
    bool Function(T value)? isEmptyCheck,
  }) {
    return Stream<T>.multi((controller) {
      var receivedValidFirestore = false;
      StreamSubscription<T>? fallbackSub;
      Timer? timeoutTimer;

      void startFallback() {
        if (fallbackSub != null || controller.isClosed) return;
        fallbackSub = fallbackStream().listen(
          (v) {
            if (!receivedValidFirestore && !controller.isClosed) {
              controller.add(v);
            }
          },
          onError: (_) {},
        );
      }

      if (!_firestoreWritable) {
        startFallback();
      } else {
        timeoutTimer = Timer(const Duration(milliseconds: 3000), () {
          if (!receivedValidFirestore) {
            startFallback();
          }
        });
      }

      late final StreamSubscription<T> fsSub;
      late final StreamSubscription<void> modeSub;

      modeSub = _fallbackModeTick.stream.listen((_) {
        receivedValidFirestore = false;
        timeoutTimer?.cancel();
        fsSub.cancel();
        startFallback();
      });

      fsSub = firestoreStream.listen(
        (data) {
          if (!_firestoreWritable) return;
          if (isEmptyCheck != null && isEmptyCheck(data)) {
            if (!receivedValidFirestore) startFallback();
            return;
          }
          receivedValidFirestore = true;
          timeoutTimer?.cancel();
          fallbackSub?.cancel();
          fallbackSub = null;
          if (!controller.isClosed) controller.add(data);
        },
        onError: (_) {
          _markFirestoreUnavailable();
          timeoutTimer?.cancel();
          startFallback();
        },
      );

      controller.onCancel = () async {
        timeoutTimer?.cancel();
        await modeSub.cancel();
        await fsSub.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  @override
  Future<void> reseedDemoData() async {
    await _fallback.reseedDemoData();
    final bundle = SeedDataFactory.create();
    final ops = <Future<void>>[];

    WriteBatch batch = _db.batch();
    var count = 0;

    Future<void> addOp(DocumentReference<Map<String, dynamic>> ref,
        Map<String, dynamic> data) async {
      batch.set(ref, data);
      count++;
      if (count >= 400) {
        ops.add(batch.commit());
        batch = _db.batch();
        count = 0;
      }
    }

    await addOp(_db.collection('settings').doc('app'), bundle.settings.toMap());
    for (final p in bundle.products) {
      await addOp(_db.collection('products').doc(p.id), p.toMap());
    }
    for (final o in bundle.offers) {
      await addOp(_db.collection('offers').doc(o.id), o.toMap());
    }
    for (final u in bundle.users) {
      await addOp(_db.collection('users').doc(u.uid), u.toMap());
    }
    for (final s in bundle.subscriptions) {
      await addOp(_db.collection('subscriptions').doc(s.id), s.toMap());
    }
    for (final d in bundle.deliveries) {
      await addOp(_db.collection('deliveries').doc(d.id), d.toMap());
    }
    for (final t in bundle.transactions) {
      await addOp(_db.collection('walletTransactions').doc(t.id), t.toMap());
    }
    for (final c in bundle.complaints) {
      await addOp(_db.collection('complaints').doc(c.id), c.toMap());
    }
    if (count > 0) {
      ops.add(batch.commit());
    }
    await Future.wait(ops);
    _firestoreWritable = true;
  }

  @override
  Future<UserProfile> loginWithPhoneOtp({
    required String phone,
    required String otp,
    String? name,
  }) async {
    if (otp != AppConfig.mockOtp) {
      throw Exception('Invalid OTP. Use fixed test OTP ${AppConfig.mockOtp}.');
    }

    await _ensureAuthSession();
    await _ensureSeeded();

    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final normalized = phone.startsWith('+')
        ? phone
        : '+91${digits.length >= 10 ? digits.substring(digits.length - 10) : digits}';

    UserProfile? user;
    if (_firestoreWritable) {
      try {
        final q = await _db
            .collection('users')
            .where('phone', isEqualTo: normalized)
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 4));

        if (q.docs.isNotEmpty) {
          user = UserProfile.fromMap(q.docs.first.data());
        } else {
          final uid = 'user_$digits';
          user = UserProfile(
            uid: uid,
            name: (name != null && name.trim().isNotEmpty)
                ? name.trim()
                : 'New Consumer',
            phone: normalized,
            role: UserRole.consumer,
            address: 'HSR Layout Sector 2, Bengaluru',
            neighborhood: 'HSR Layout',
            assignedRiderId: 'rider_1',
            stopOrder: 25,
            referralCode:
                'DAIRY${digits.length >= 4 ? digits.substring(digits.length - 4) : digits}',
            createdAt: DateTime.now().toUtc().toIso8601String(),
          );
          await _db
              .collection('users')
              .doc(uid)
              .set(user.toMap())
              .timeout(const Duration(seconds: 3));
        }
      } catch (_) {
        _firestoreWritable = false;
      }
    }

    user ??= await _fallback.loginWithPhoneOtp(
      phone: normalized,
      otp: otp,
      name: name,
    );

    _fallback.syncCachedUser(user);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeUidKey, user.uid);
    await prefs.setString(_cachedUserKey, jsonEncode(user.toMap()));
    return user;
  }

  @override
  Future<UserProfile?> getCachedCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cachedUserKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        return UserProfile.fromMap(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
      } catch (_) {}
    }
    final uid = prefs.getString(_activeUidKey);
    if (uid != null) {
      return _fallback.watchUser(uid).first;
    }
    return null;
  }

  @override
  Future<UserProfile?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString(_activeUidKey);
    if (uid == null) return null;
    await _ensureAuthSession();
    if (_firestoreWritable) {
      try {
        final snap = await _db
            .collection('users')
            .doc(uid)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 3));
        if (snap.exists && snap.data() != null) {
          final fresh = UserProfile.fromMap(snap.data()!);
          _fallback.syncCachedUser(fresh);
          await prefs.setString(_cachedUserKey, jsonEncode(fresh.toMap()));
          return fresh;
        }
      } catch (_) {
        _markFirestoreUnavailable();
      }
    }
    return getCachedCurrentUser();
  }

  @override
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeUidKey);
    await prefs.remove(_cachedUserKey);
    await _fallback.logout();
  }

  @override
  Stream<AppSettings> watchSettings() => _streamWithFallback(
        _db.collection('settings').doc('app').snapshots().asyncMap((s) async {
          if (s.exists && s.data() != null) {
            final parsed = AppSettings.fromMap(s.data()!);
            if (_latestSettings != parsed) {
              unawaited(_persistCachedSettings(parsed, syncFallback: true));
            }
            return parsed;
          }
          return _latestSettings ?? await _fallback.watchSettings().first;
        }),
        _fallback.watchSettings,
      );

  @override
  Stream<UserProfile?> watchUser(String uid) => _streamWithFallback(
        _db.collection('users').doc(uid).snapshots().map((s) {
          if (!s.exists || s.data() == null) {
            return null;
          }
          final u = UserProfile.fromMap(s.data()!);
          if (!s.metadata.isFromCache) {
            _fallback.syncCachedUser(u);
            unawaited(_cacheUserProfile(u));
          }
          return u;
        }),
        () => _fallback.watchUser(uid).map((u) {
          if (u != null) unawaited(_cacheUserProfile(u));
          return u;
        }),
        isEmptyCheck: (u) => u == null,
      );

  Future<void> _cacheUserProfile(UserProfile user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_activeUidKey) == user.uid) {
        await prefs.setString(_cachedUserKey, jsonEncode(user.toMap()));
      }
    } catch (_) {}
  }

  @override
  Stream<List<Product>> watchProducts() => _streamWithFallback(
        _db
            .collection('products')
            .snapshots()
            .map((q) => q.docs.map((d) => Product.fromMap(d.data())).toList()),
        _fallback.watchProducts,
        isEmptyCheck: (list) => list.isEmpty,
      );

  @override
  Stream<List<Subscription>> watchUserSubscriptions(String userId) =>
      _streamWithFallback(
        _db
            .collection('subscriptions')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((q) =>
                q.docs.map((d) => Subscription.fromMap(d.data())).toList()),
        () => _fallback.watchUserSubscriptions(userId),
      );

  @override
  Stream<List<DeliveryStop>> watchUserDeliveries(String userId) =>
      _streamWithFallback(
        _db
            .collection('deliveries')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((q) =>
                q.docs.map((d) => DeliveryStop.fromMap(d.data())).toList()
                  ..sort((a, b) => b.deliveryDate.compareTo(a.deliveryDate))),
        () => _fallback.watchUserDeliveries(userId),
      );

  @override
  Stream<List<WalletTransaction>> watchUserTransactions(String userId) =>
      _streamWithFallback(
        _db
            .collection('walletTransactions')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((q) => q.docs
                .map((d) => WalletTransaction.fromMap(d.data()))
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt))),
        () => _fallback.watchUserTransactions(userId),
      );

  @override
  Stream<List<Offer>> watchOffers() => _streamWithFallback(
        _db
            .collection('offers')
            .snapshots()
            .map((q) => q.docs.map((d) => Offer.fromMap(d.data())).toList()),
        _fallback.watchOffers,
        isEmptyCheck: (list) => list.isEmpty,
      );

  @override
  Stream<List<Complaint>> watchComplaints() => _streamWithFallback(
        _db
            .collection('complaints')
            .snapshots()
            .map((q) => q.docs.map((d) => Complaint.fromMap(d.data())).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt))),
        _fallback.watchComplaints,
      );

  Future<void> _syncUserDeliveryForDate(
      String userId, String targetDateStr) async {
    final userSnap = await _db.collection('users').doc(userId).get();
    if (!userSnap.exists || userSnap.data() == null) return;
    final user = UserProfile.fromMap(userSnap.data()!);
    if (user.role != UserRole.consumer) return;

    final delId = '${userId}_$targetDateStr';
    final delRef = _db.collection('deliveries').doc(delId);
    final existingDelSnap = await delRef.get();
    if (existingDelSnap.exists && existingDelSnap.data() != null) {
      final existingDel = DeliveryStop.fromMap(existingDelSnap.data()!);
      if (existingDel.status == DeliveryStatus.delivered ||
          existingDel.status == DeliveryStatus.notDelivered) {
        return;
      }
    }

    final overrideSnap =
        await _db.collection('dayOverrides').doc(delId).get();
    final isSkipped = overrideSnap.data()?['isSkipped'] as bool? ?? false;
    final rawAddons =
        (overrideSnap.data()?['addons'] as List<dynamic>?) ?? const [];
    final addons = rawAddons
        .map((e) => DeliveryItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    if (isSkipped) {
      final skippedStop = DeliveryStop(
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
        deliveryDate: targetDateStr,
        items: const [],
        totalAmount: 0,
        deliveryInstructions: user.deliveryInstructions,
        status: DeliveryStatus.skipped,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );
      await delRef.set(skippedStop.toMap());
      return;
    }

    final subsSnap = await _db
        .collection('subscriptions')
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: 'active')
        .get();
    final subItems = subsSnap.docs
        .map((d) => Subscription.fromMap(d.data()))
        .where((s) => s.isActiveOnDate(targetDateStr))
        .map((s) => DeliveryItem(
              productId: s.productId,
              productName: s.productName,
              productUnit: s.productUnit,
              unitPrice: s.unitPrice,
              quantity: s.quantity,
            ))
        .toList();

    final allItems = [...subItems, ...addons];
    if (allItems.isEmpty) {
      if (existingDelSnap.exists) await delRef.delete();
      return;
    }

    final total = allItems.fold<double>(
        0, (acc, item) => acc + item.unitPrice * item.quantity);

    final stop = DeliveryStop(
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
      deliveryDate: targetDateStr,
      items: allItems,
      totalAmount: total,
      deliveryInstructions: user.deliveryInstructions,
      status: DeliveryStatus.pending,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await delRef.set(stop.toMap());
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
  }) =>
      _withFallback(
        () async {
          final nowUtc = nowOverrideUtc ?? await _serverNowUtc();
          final settings = await _fetchSettings();
          final tomorrow = IstClock.tomorrowDateStr(nowUtc);
          final dayAfter = IstClock.dayAfterTomorrowDateStr(nowUtc);
          final earliest =
              IstClock.earliestEffectiveDate(settings, overrideUtc: nowUtc);
          final cutoffApplied = earliest.compareTo(tomorrow) > 0 &&
              startDate.compareTo(tomorrow) <= 0;

          final prodSnap =
              await _db.collection('products').doc(productId).get();
          if (!prodSnap.exists || prodSnap.data() == null) {
            throw Exception('Product not found.');
          }
          final product = Product.fromMap(prodSnap.data()!);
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

          await _db.collection('subscriptions').doc(subId).set(sub.toMap());
          await _db
              .collection('users')
              .doc(userId)
              .update({'deliveryInstructions': deliveryInstructions});

          await _syncUserDeliveryForDate(userId, tomorrow);
          await _syncUserDeliveryForDate(userId, dayAfter);

          return ActionResult(
            ok: true,
            cutoffApplied: cutoffApplied,
            message: cutoffApplied
                ? 'Updated! Changes made after 8:00 PM IST apply from $dayAfter.'
                : 'Subscription saved for $effectiveStart.',
          );
        },
        () => _fallback.upsertSubscription(
          userId: userId,
          subscriptionId: subscriptionId,
          productId: productId,
          quantity: quantity,
          frequency: frequency,
          weekdays: weekdays,
          startDate: startDate,
          deliveryInstructions: deliveryInstructions,
          pauseStartDate: pauseStartDate,
          pauseEndDate: pauseEndDate,
          nowOverrideUtc: nowOverrideUtc,
        ),
      );

  @override
  Future<ActionResult> toggleSkipDate({
    required String userId,
    required String targetDate,
    required bool isSkipped,
    DateTime? nowOverrideUtc,
  }) =>
      _withFallback(
        () async {
          final nowUtc = nowOverrideUtc ?? await _serverNowUtc();
          final settings = await _fetchSettings();
          if (!IstClock.canModifyDate(targetDate, settings,
              overrideUtc: nowUtc)) {
            final earliest =
                IstClock.earliestEffectiveDate(settings, overrideUtc: nowUtc);
            return ActionResult(
              ok: false,
              cutoffApplied: true,
              message:
                  'Past ${IstClock.formatTimeLabel(settings.cutoffHourIst, settings.cutoffMinuteIst)} cutoff. Changes apply from $earliest.',
            );
          }

          final ovRef =
              _db.collection('dayOverrides').doc('${userId}_$targetDate');
          final existing = await ovRef.get();
          final addons = existing.data()?['addons'] ?? const <dynamic>[];
          await ovRef.set({
            'id': '${userId}_$targetDate',
            'userId': userId,
            'date': targetDate,
            'isSkipped': isSkipped,
            'addons': addons,
            'updatedAt': nowUtc.toIso8601String(),
          });

          await _syncUserDeliveryForDate(userId, targetDate);
          return ActionResult(
            ok: true,
            message: isSkipped
                ? 'Skipped $targetDate. Removed from rider route & admin demand.'
                : 'Restored delivery for $targetDate.',
          );
        },
        () => _fallback.toggleSkipDate(
          userId: userId,
          targetDate: targetDate,
          isSkipped: isSkipped,
          nowOverrideUtc: nowOverrideUtc,
        ),
      );

  @override
  Future<ActionResult> addOneTimeAddon({
    required String userId,
    required String targetDate,
    required String productId,
    required int quantity,
    DateTime? nowOverrideUtc,
  }) =>
      _withFallback(
        () async {
          final nowUtc = nowOverrideUtc ?? await _serverNowUtc();
          final settings = await _fetchSettings();
          if (!IstClock.canModifyDate(targetDate, settings,
              overrideUtc: nowUtc)) {
            final earliest =
                IstClock.earliestEffectiveDate(settings, overrideUtc: nowUtc);
            return ActionResult(
              ok: false,
              cutoffApplied: true,
              message: 'Past cutoff. Add-ons apply from $earliest.',
            );
          }

          final prodSnap =
              await _db.collection('products').doc(productId).get();
          if (!prodSnap.exists || prodSnap.data() == null) {
            throw Exception('Product not found.');
          }
          final product = Product.fromMap(prodSnap.data()!);

          final ovRef =
              _db.collection('dayOverrides').doc('${userId}_$targetDate');
          final ovSnap = await ovRef.get();
          final existingAddons = List<Map<String, dynamic>>.from(
              ovSnap.data()?['addons'] ?? const []);
          existingAddons.add(
            DeliveryItem(
              productId: product.id,
              productName: product.name,
              productUnit: product.unit,
              unitPrice: product.price,
              quantity: quantity,
              isAddon: true,
            ).toMap(),
          );

          await ovRef.set({
            'id': '${userId}_$targetDate',
            'userId': userId,
            'date': targetDate,
            'isSkipped': false,
            'addons': existingAddons,
            'updatedAt': nowUtc.toIso8601String(),
          });

          await _syncUserDeliveryForDate(userId, targetDate);
          return ActionResult(
            ok: true,
            message: 'Added ${quantity}x ${product.name} for $targetDate.',
          );
        },
        () => _fallback.addOneTimeAddon(
          userId: userId,
          targetDate: targetDate,
          productId: productId,
          quantity: quantity,
          nowOverrideUtc: nowOverrideUtc,
        ),
      );

  @override
  Future<void> updateDeliveryInstructions(String userId, String instructions) =>
      _withFallback(
        () => _db
            .collection('users')
            .doc(userId)
            .update({'deliveryInstructions': instructions}),
        () => _fallback.updateDeliveryInstructions(userId, instructions),
      );

  @override
  Future<void> submitComplaint({
    required String userId,
    required String customerName,
    required String deliveryId,
    required String deliveryDate,
    required String category,
    required String description,
    String? photoUrl,
  }) =>
      _withFallback(
        () async {
          final doc = _db.collection('complaints').doc();
          await doc.set(
            Complaint(
              id: doc.id,
              userId: userId,
              customerName: customerName,
              deliveryId: deliveryId,
              deliveryDate: deliveryDate,
              category: category,
              description: description,
              photoUrl: photoUrl,
              createdAt: DateTime.now().toUtc().toIso8601String(),
            ).toMap(),
          );
        },
        () => _fallback.submitComplaint(
          userId: userId,
          customerName: customerName,
          deliveryId: deliveryId,
          deliveryDate: deliveryDate,
          category: category,
          description: description,
          photoUrl: photoUrl,
        ),
      );

  @override
  Future<RazorpayOrderInfo> createRazorpayOrder({
    required String userId,
    required double amountInr,
    String? offerId,
  }) =>
      _withFallback(
        () async {
          final userSnap = await _db.collection('users').doc(userId).get();
          final user = UserProfile.fromMap(userSnap.data()!);
          final today = IstClock.todayDateStr(await _serverNowUtc());
          double previewBonus = 0;
          String? validOfferId;

          if (offerId != null) {
            final offSnap = await _db.collection('offers').doc(offerId).get();
            if (offSnap.exists && offSnap.data() != null) {
              final offer = Offer.fromMap(offSnap.data()!);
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
          await _db.collection('razorpayOrders').doc(orderId).set({
            'orderId': orderId,
            'userId': userId,
            'amountInr': amountInr,
            'appliedOfferId': validOfferId,
            'previewBonusInr': previewBonus,
            'status': 'created',
            'createdAt': DateTime.now().toUtc().toIso8601String(),
          });

          final settings = await _fetchSettings();
          final effectiveKeyId = settings.razorpayKeyId.trim().isNotEmpty
              ? settings.razorpayKeyId.trim()
              : AppConfig.razorpayTestKeyId;

          return RazorpayOrderInfo(
            orderId: orderId,
            amountPaise: (amountInr * 100).round(),
            keyId: effectiveKeyId,
            previewBonusInr: previewBonus,
            appliedOfferId: validOfferId,
          );
        },
        () => _fallback.createRazorpayOrder(
          userId: userId,
          amountInr: amountInr,
          offerId: offerId,
        ),
      );

  @override
  Future<ActionResult> verifyRazorpayPayment({
    required String userId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) =>
      _withFallback(
        () async {
          final nowUtc = await _serverNowUtc();
          final istDate = IstClock.todayDateStr(nowUtc);

          UserProfile? updatedUser;
          final result = await _db.runTransaction((tx) async {
            // Firestore requires ALL reads (tx.get) BEFORE any writes (tx.set / tx.update).
            final orderRef = _db.collection('razorpayOrders').doc(orderId);
            final orderSnap = await tx.get(orderRef);
            if (!orderSnap.exists || orderSnap.data() == null) {
              return const ActionResult(ok: false, message: 'Order not found.');
            }
            final orderData = orderSnap.data()!;

            final creditKey = 'rzp_$paymentId';
            final txRef = _db.collection('walletTransactions').doc(creditKey);
            final existingTx = await tx.get(txRef);
            if (existingTx.exists) {
              return const ActionResult(ok: true, message: 'Already credited.');
            }

            final userRef = _db.collection('users').doc(userId);
            final userSnap = await tx.get(userRef);
            if (!userSnap.exists || userSnap.data() == null) {
              return const ActionResult(ok: false, message: 'User not found.');
            }
            final user = UserProfile.fromMap(userSnap.data()!);

            final offerId = orderData['appliedOfferId'] as String?;
            DocumentReference<Map<String, dynamic>>? offerRef;
            Offer? offer;
            if (offerId != null) {
              offerRef = _db.collection('offers').doc(offerId);
              final offerSnap = await tx.get(offerRef);
              if (offerSnap.exists && offerSnap.data() != null) {
                offer = Offer.fromMap(offerSnap.data()!);
              }
            }

            final amountInr = (orderData['amountInr'] as num).toDouble();
            var balance = user.walletBalance + amountInr;
            var bonusCredited = 0.0;
            final usedMap = Map<String, int>.from(user.usedOfferCounts);

            // Writes start here after all tx.get calls complete.
            tx.set(
              txRef,
              WalletTransaction(
                id: creditKey,
                userId: userId,
                type: WalletTxType.credit,
                amount: amountInr,
                title: 'Wallet Credit',
                description: 'Razorpay Recharge ($paymentId)',
                referenceId: paymentId,
                idempotencyKey: creditKey,
                createdAt: nowUtc.toIso8601String(),
                istDate: istDate,
              ).toMap(),
            );

            if (offer != null && offerRef != null) {
              final used = usedMap[offer.id] ?? 0;
              if (offer.isActive && used < offer.usageLimitPerCustomer) {
                final bonus =
                    (orderData['previewBonusInr'] as num?)?.toDouble() ?? 0;
                if (bonus > 0) {
                  bonusCredited = bonus;
                  balance += bonus;
                  usedMap[offer.id] = used + 1;
                  final offerKey = 'offer_${offer.id}_$paymentId';
                  tx.set(
                    _db.collection('walletTransactions').doc(offerKey),
                    WalletTransaction(
                      id: offerKey,
                      userId: userId,
                      type: WalletTxType.offer,
                      amount: bonus,
                      title: 'Offer Credit',
                      description: offer.title,
                      referenceId: offer.id,
                      idempotencyKey: offerKey,
                      createdAt: nowUtc.toIso8601String(),
                      istDate: istDate,
                    ).toMap(),
                  );
                  tx.update(offerRef, {
                    'usedCount': offer.usedCount + 1,
                    'totalDiscountGiven': offer.totalDiscountGiven + bonus,
                  });
                }
              }
            }

            tx.update(userRef, {
              'walletBalance': balance,
              'usedOfferCounts': usedMap,
            });
            tx.update(orderRef, {'status': 'paid', 'paymentId': paymentId});

            updatedUser = user.copyWith(
              walletBalance: balance,
              usedOfferCounts: usedMap,
            );

            return ActionResult(
              ok: true,
              message: bonusCredited > 0
                  ? 'Recharged ₹${amountInr.toInt()} + ₹${bonusCredited.toInt()} offer bonus!'
                  : 'Recharged ₹${amountInr.toInt()} successfully!',
            );
          });

          if (updatedUser != null) {
            _fallback.syncCachedUser(updatedUser!);
            await _cacheUserProfile(updatedUser!);
          }
          return result;
        },
        () => _fallback.verifyRazorpayPayment(
          userId: userId,
          orderId: orderId,
          paymentId: paymentId,
          signature: signature,
        ),
      );

  @override
  Stream<List<DeliveryStop>> watchRiderRoute(String riderId, String dateStr) =>
      _streamWithFallback(
        _db
            .collection('deliveries')
            .where('riderId', isEqualTo: riderId)
            .where('deliveryDate', isEqualTo: dateStr)
            .snapshots()
            .map((q) {
          final list = q.docs
              .map((d) => DeliveryStop.fromMap(d.data()))
              .where((s) => s.status != DeliveryStatus.skipped)
              .toList()
            ..sort((a, b) => a.stopOrder.compareTo(b.stopOrder));
          return list;
        }),
        () => _fallback.watchRiderRoute(riderId, dateStr),
        isEmptyCheck: (list) => !_firestoreWritable && list.isEmpty,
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
  }) =>
      _withFallback(
        () async {
          final nowUtc = nowOverrideUtc ?? await _serverNowUtc();
          final settings = await _fetchSettings();
          final ist = IstClock.nowIst(nowUtc);
          final todayStr = IstClock.todayDateStr(nowUtc);

          final preDelSnap =
              await _db.collection('deliveries').doc(deliveryId).get();
          var priorDeliveredCount = 0;
          String? newSubOfferId;
          if (preDelSnap.exists && preDelSnap.data() != null) {
            final preStop = DeliveryStop.fromMap(preDelSnap.data()!);
            final priorSnap = await _db
                .collection('deliveries')
                .where('userId', isEqualTo: preStop.userId)
                .where('status', isEqualTo: 'delivered')
                .limit(7)
                .get();
            priorDeliveredCount = priorSnap.docs.length;
            if (priorDeliveredCount < 7) {
              final offersSnap = await _db
                  .collection('offers')
                  .where('type', isEqualTo: OfferType.newSubDiscount.apiValue)
                  .where('isActive', isEqualTo: true)
                  .get();
              for (final doc in offersSnap.docs) {
                final o = Offer.fromMap(doc.data());
                if (todayStr.compareTo(o.startDate) >= 0 &&
                    todayStr.compareTo(o.endDate) <= 0) {
                  newSubOfferId = o.id;
                  break;
                }
              }
            }
          }

          return _db.runTransaction((tx) async {
      final delRef = _db.collection('deliveries').doc(deliveryId);
      final delSnap = await tx.get(delRef);
      if (!delSnap.exists || delSnap.data() == null) {
        return SyncBatchItemResult(
          actionId: actionId,
          status: 'rejected',
          reason: 'Stop not found.',
        );
      }
      final stop = DeliveryStop.fromMap(delSnap.data()!);

      final isSweepOnly =
          stop.status == DeliveryStatus.notDelivered &&
          stop.notDeliveredReason == NotDeliveredReason.missedDeliveryWindow &&
          offlineCapturedAtIso != null;
      if (stop.syncedActionId == actionId ||
          stop.status == DeliveryStatus.delivered ||
          (stop.status == DeliveryStatus.notDelivered && !isSweepOnly)) {
        return SyncBatchItemResult(actionId: actionId, status: 'duplicate');
      }

      final isLockedNow = IstClock.isAfterLockout(settings, overrideUtc: nowUtc);
      if (isLockedNow) {
        if (offlineCapturedAtIso == null) {
          return SyncBatchItemResult(
            actionId: actionId,
            status: 'rejected',
            reason:
                'Delivery lockout (${IstClock.formatTimeLabel(settings.lockoutHourIst, settings.lockoutMinuteIst)}) passed.',
          );
        }
        final capturedUtc = DateTime.tryParse(offlineCapturedAtIso)?.toUtc();
        if (capturedUtc == null ||
            IstClock.isAfterLockout(settings, overrideUtc: capturedUtc)) {
          return SyncBatchItemResult(
            actionId: actionId,
            status: 'rejected',
            reason: 'Offline action recorded after lockout.',
          );
        }
        final graceEndMins = settings.lockoutHourIst * 60 +
            settings.lockoutMinuteIst +
            settings.offlineGraceMinutes;
        if (ist.hour * 60 + ist.minute > graceEndMins) {
          return SyncBatchItemResult(
            actionId: actionId,
            status: 'rejected',
            reason: 'Offline sync grace window expired.',
          );
        }
      }

      final userRef = _db.collection('users').doc(stop.userId);
      final userSnap = await tx.get(userRef);
      if (!userSnap.exists || userSnap.data() == null) {
        return SyncBatchItemResult(
          actionId: actionId,
          status: 'rejected',
          reason: 'Customer not found.',
        );
      }
      final user = UserProfile.fromMap(userSnap.data()!);

      if (status == DeliveryStatus.notDelivered) {
        final reason =
            notDeliveredReason ?? NotDeliveredReason.customerUnavailable;
        tx.update(delRef, {
          'status': 'not_delivered',
          'notDeliveredReason': reason.apiValue,
          'syncedActionId': actionId,
          'walletDebited': false,
          'updatedAt': nowUtc.toIso8601String(),
        });
        if (reason != NotDeliveredReason.missedDeliveryWindow) {
          tx.update(userRef, {'streakCount': 0});
        }
        return SyncBatchItemResult(actionId: actionId, status: 'processed');
      }

      final debitKey = 'delivery_${stop.id}';
      final debitTxRef = _db.collection('walletTransactions').doc(debitKey);
      final existingDebit = await tx.get(debitTxRef);

      DocumentReference<Map<String, dynamic>>? newSubOfferRef;
      Offer? newSubOffer;
      if (!existingDebit.exists &&
          newSubOfferId != null &&
          priorDeliveredCount < 7) {
        newSubOfferRef = _db.collection('offers').doc(newSubOfferId);
        final offerSnap = await tx.get(newSubOfferRef);
        if (offerSnap.exists && offerSnap.data() != null) {
          final parsed = Offer.fromMap(offerSnap.data()!);
          if (parsed.isActive &&
              parsed.type == OfferType.newSubDiscount &&
              todayStr.compareTo(parsed.startDate) >= 0 &&
              todayStr.compareTo(parsed.endDate) <= 0) {
            newSubOffer = parsed;
          }
        }
      }

      var balance = user.walletBalance;
      var walletDebited = false;
      var streak = user.streakCount;
      final badges = List<String>.from(user.earnedBadges);
      final usedMap = Map<String, int>.from(user.usedOfferCounts);

      var effectiveCharge = stop.totalAmount;
      var appliedOfferDiscount = 0.0;
      if (newSubOffer != null) {
        final used = usedMap[newSubOffer.id] ?? 0;
        final milkItems = stop.items.where((i) => !i.isAddon);
        if (used < newSubOffer.usageLimitPerCustomer && milkItems.isNotEmpty) {
          final firstMilk = milkItems.first;
          final promoPrice = newSubOffer.value < firstMilk.unitPrice
              ? newSubOffer.value
              : firstMilk.unitPrice;
          final discount =
              (firstMilk.unitPrice - promoPrice).clamp(0.0, effectiveCharge);
          if (discount > 0) {
            appliedOfferDiscount = discount;
            effectiveCharge =
                (effectiveCharge - discount).clamp(0.0, double.infinity);
          }
        }
      }

      if (!existingDebit.exists &&
          effectiveCharge > 0 &&
          codCollected < effectiveCharge) {
        if (balance >= effectiveCharge) {
          balance -= effectiveCharge;
          walletDebited = true;
          tx.set(
            debitTxRef,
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
            ).toMap(),
          );
          if (newSubOffer != null &&
              newSubOfferRef != null &&
              appliedOfferDiscount > 0) {
            usedMap[newSubOffer.id] = (usedMap[newSubOffer.id] ?? 0) + 1;
            tx.update(newSubOfferRef, {
              'usedCount': newSubOffer.usedCount + 1,
              'totalDiscountGiven':
                  newSubOffer.totalDiscountGiven + appliedOfferDiscount,
            });
          }
          streak += 1;

          if (streak >= 7 && !badges.contains('streak_7')) {
            badges.add('streak_7');
            balance += 25;
            final key = 'milestone_${stop.userId}_7';
            tx.set(
              _db.collection('walletTransactions').doc(key),
              WalletTransaction(
                id: key,
                userId: stop.userId,
                type: WalletTxType.offer,
                amount: 25,
                title: 'Milestone Reward',
                description: '7-Day Freshness Streak Bonus',
                idempotencyKey: key,
                createdAt: nowUtc.toIso8601String(),
                istDate: IstClock.todayDateStr(nowUtc),
              ).toMap(),
            );
          }
          if (streak >= 30 && !badges.contains('streak_30')) {
            badges.add('streak_30');
            balance += 60;
            final key = 'milestone_${stop.userId}_30';
            tx.set(
              _db.collection('walletTransactions').doc(key),
              WalletTransaction(
                id: key,
                userId: stop.userId,
                type: WalletTxType.offer,
                amount: 60,
                title: 'Milestone Reward',
                description: '30-Day Streak — Free Curd Bonus',
                idempotencyKey: key,
                createdAt: nowUtc.toIso8601String(),
                istDate: IstClock.todayDateStr(nowUtc),
              ).toMap(),
            );
          }
          if (streak >= 90 && !badges.contains('streak_90')) {
            badges.add('streak_90');
            balance += 250;
            final key = 'milestone_${stop.userId}_90';
            tx.set(
              _db.collection('walletTransactions').doc(key),
              WalletTransaction(
                id: key,
                userId: stop.userId,
                type: WalletTxType.offer,
                amount: 250,
                title: 'Milestone Reward',
                description: '90-Day Dairy Champion Bonus',
                idempotencyKey: key,
                createdAt: nowUtc.toIso8601String(),
                istDate: IstClock.todayDateStr(nowUtc),
              ).toMap(),
            );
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
          (user.bottlesDueForReturn + bottlesDelivered - bottlesCollected)
              .clamp(0, 999);

      tx.update(userRef, {
        'walletBalance': balance,
        'streakCount': streak,
        'longestStreak':
            streak > user.longestStreak ? streak : user.longestStreak,
        'earnedBadges': badges,
        'usedOfferCounts': usedMap,
        'bottlesDueForReturn': nextBottles,
      });

      tx.update(delRef, {
        'status': 'delivered',
        'proofPhotoUrl': proofPhotoUrl,
        'proofLat': proofLat ?? stop.lat,
        'proofLng': proofLng ?? stop.lng,
        'proofTimestampIst':
            '${ist.hour.toString().padLeft(2, '0')}:${ist.minute.toString().padLeft(2, '0')} IST • ${IstClock.formatDate(ist)}',
        'bottlesCollected': bottlesCollected,
        'codCollected': codCollected,
        'syncedActionId': actionId,
        'walletDebited': walletDebited,
        'updatedAt': nowUtc.toIso8601String(),
      });

            return SyncBatchItemResult(actionId: actionId, status: 'processed');
          });
        },
        () => _fallback.markDeliveryStop(
          riderId: riderId,
          deliveryId: deliveryId,
          status: status,
          notDeliveredReason: notDeliveredReason,
          proofPhotoUrl: proofPhotoUrl,
          proofLat: proofLat,
          proofLng: proofLng,
          bottlesCollected: bottlesCollected,
          codCollected: codCollected,
          actionId: actionId,
          offlineCapturedAtIso: offlineCapturedAtIso,
          nowOverrideUtc: nowOverrideUtc,
        ),
      );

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
          String riderId, List<String> orderedStopIds) =>
      _withFallback(
        () async {
          final batch = _db.batch();
          for (var i = 0; i < orderedStopIds.length; i++) {
            batch.update(
              _db.collection('deliveries').doc(orderedStopIds[i]),
              {'stopOrder': i + 1},
            );
          }
          await batch.commit();
        },
        () => _fallback.reorderRiderStops(riderId, orderedStopIds),
      );

  @override
  Stream<List<UserProfile>> watchAllUsers() => _streamWithFallback(
        _db
            .collection('users')
            .snapshots()
            .map((q) => q.docs.map((d) => UserProfile.fromMap(d.data())).toList()),
        _fallback.watchAllUsers,
        isEmptyCheck: (list) => list.isEmpty,
      );

  @override
  Stream<List<Subscription>> watchAllSubscriptions() => _streamWithFallback(
        _db
            .collection('subscriptions')
            .snapshots()
            .map((q) =>
                q.docs.map((d) => Subscription.fromMap(d.data())).toList()),
        _fallback.watchAllSubscriptions,
        isEmptyCheck: (list) => list.isEmpty,
      );

  @override
  Stream<List<DeliveryStop>> watchDeliveriesForDate(String dateStr) =>
      _streamWithFallback(
        _db
            .collection('deliveries')
            .where('deliveryDate', isEqualTo: dateStr)
            .snapshots()
            .map((q) =>
                q.docs.map((d) => DeliveryStop.fromMap(d.data())).toList()),
        () => _fallback.watchDeliveriesForDate(dateStr),
      );

  @override
  Stream<List<DeliveryStop>> watchAllDeliveries() => _streamWithFallback(
        _db
            .collection('deliveries')
            .snapshots()
            .map((q) =>
                q.docs.map((d) => DeliveryStop.fromMap(d.data())).toList()),
        _fallback.watchAllDeliveries,
        isEmptyCheck: (list) => list.isEmpty,
      );

  @override
  Future<DemandSheet> getDemandForDate(String targetDate,
      {DateTime? nowOverrideUtc}) async {
    if (!_firestoreWritable) {
      return _fallback.getDemandForDate(targetDate,
          nowOverrideUtc: nowOverrideUtc);
    }
    try {
      final nowUtc = nowOverrideUtc ?? await _serverNowUtc();
      final settings = await _fetchSettings();
      final earliest =
          IstClock.earliestEffectiveDate(settings, overrideUtc: nowUtc);
      final isLocked = targetDate.compareTo(earliest) < 0;

      final snap = await _db
          .collection('deliveries')
          .where('deliveryDate', isEqualTo: targetDate)
          .get()
          .timeout(const Duration(seconds: 4));

      final map = <String, DemandLine>{};
      for (final doc in snap.docs) {
        final stop = DeliveryStop.fromMap(doc.data());
        if (stop.status == DeliveryStatus.skipped) continue;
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
    } catch (_) {
      return _fallback.getDemandForDate(targetDate,
          nowOverrideUtc: nowOverrideUtc);
    }
  }

  @override
  Future<void> saveProduct(Product product) => _withFallback(
        () => _db.collection('products').doc(product.id).set(product.toMap()),
        () => _fallback.saveProduct(product),
      );

  @override
  Future<void> saveOffer(Offer offer) => _withFallback(
        () => _db.collection('offers').doc(offer.id).set(offer.toMap()),
        () => _fallback.saveOffer(offer),
      );

  @override
  Future<void> manualWalletAdjustment({
    required String userId,
    required double amount,
    required bool isCredit,
    required String reason,
    required String adminUid,
  }) =>
      _withFallback(
        () async {
          if (reason.trim().isEmpty) throw Exception('Reason is required.');
          final nowUtc = await _serverNowUtc();
          final istDate = IstClock.todayDateStr(nowUtc);
          final key = 'admin_adj_${userId}_${nowUtc.millisecondsSinceEpoch}';

          await _db.runTransaction((tx) async {
            final userRef = _db.collection('users').doc(userId);
            final userSnap = await tx.get(userRef);
            if (!userSnap.exists || userSnap.data() == null) {
              throw Exception('Customer not found.');
            }
            final user = UserProfile.fromMap(userSnap.data()!);
            final nextBalance =
                user.walletBalance + (isCredit ? amount : -amount);
            tx.update(userRef, {'walletBalance': nextBalance});
            tx.set(
              _db.collection('walletTransactions').doc(key),
              WalletTransaction(
                id: key,
                userId: userId,
                type: isCredit ? WalletTxType.credit : WalletTxType.debit,
                amount: amount,
                title: isCredit ? 'Admin Credit' : 'Admin Debit',
                description: reason,
                referenceId: adminUid,
                idempotencyKey: key,
                createdAt: nowUtc.toIso8601String(),
                istDate: istDate,
              ).toMap(),
            );
          });
        },
        () => _fallback.manualWalletAdjustment(
          userId: userId,
          amount: amount,
          isCredit: isCredit,
          reason: reason,
          adminUid: adminUid,
        ),
      );

  @override
  Future<void> assignCustomerToRider({
    required String customerUid,
    required String riderId,
    required int stopOrder,
  }) =>
      _withFallback(
        () async {
          await _db.collection('users').doc(customerUid).update({
            'assignedRiderId': riderId,
            'stopOrder': stopOrder,
          });
          final pendingSnap = await _db
              .collection('deliveries')
              .where('userId', isEqualTo: customerUid)
              .where('status', isEqualTo: 'pending')
              .get();
          final batch = _db.batch();
          for (final doc in pendingSnap.docs) {
            batch.update(
                doc.reference, {'riderId': riderId, 'stopOrder': stopOrder});
          }
          await batch.commit();
        },
        () => _fallback.assignCustomerToRider(
          customerUid: customerUid,
          riderId: riderId,
          stopOrder: stopOrder,
        ),
      );

  @override
  Future<void> addRider({
    required String name,
    required String phone,
    required String neighborhood,
  }) =>
      _withFallback(
        () async {
          final uid = 'rider_${DateTime.now().millisecondsSinceEpoch}';
          await _db.collection('users').doc(uid).set(
                UserProfile(
                  uid: uid,
                  name: name,
                  phone: phone,
                  role: UserRole.rider,
                  neighborhood: neighborhood,
                  createdAt: DateTime.now().toUtc().toIso8601String(),
                ).toMap(),
              );
        },
        () => _fallback.addRider(
          name: name,
          phone: phone,
          neighborhood: neighborhood,
        ),
      );

  @override
  Future<void> resolveComplaint({
    required String complaintId,
    required bool refund,
    required double refundAmount,
    required String adminNote,
  }) =>
      _withFallback(
        () async {
          final compRef = _db.collection('complaints').doc(complaintId);
          final compSnap = await compRef.get();
          if (!compSnap.exists || compSnap.data() == null) return;
          final comp = Complaint.fromMap(compSnap.data()!);

          await compRef.update({
            'status': refund ? 'refunded' : 'resolved',
            'refundAmount': refund ? refundAmount : 0,
            'adminNote': adminNote,
          });

          if (refund && refundAmount > 0) {
            await manualWalletAdjustment(
              userId: comp.userId,
              amount: refundAmount,
              isCredit: true,
              reason: 'Complaint refund: $adminNote',
              adminUid: 'admin_1',
            );
          }
        },
        () => _fallback.resolveComplaint(
          complaintId: complaintId,
          refund: refund,
          refundAmount: refundAmount,
          adminNote: adminNote,
        ),
      );

  @override
  Future<void> updateSettings(AppSettings settings) async {
    await _persistCachedSettings(settings, syncFallback: true);
    if (!_firestoreWritable) return;
    try {
      await _db
          .collection('settings')
          .doc('app')
          .set(settings.toMap())
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      _markFirestoreUnavailable();
    }
  }

  @override
  Future<int> runLockoutSweep(String dateStr) => _withFallback(
        () async {
          final serverUtc = await _serverNowUtc();
          final settings = await _fetchSettings();
          if (!IstClock.isAfterLockout(settings, overrideUtc: serverUtc)) {
            return 0;
          }
          final pending = await _db
              .collection('deliveries')
              .where('deliveryDate', isEqualTo: dateStr)
              .where('status', isEqualTo: 'pending')
              .get();

          final batch = _db.batch();
          for (final doc in pending.docs) {
            batch.update(doc.reference, {
              'status': 'not_delivered',
              'notDeliveredReason': 'missed_delivery_window',
              'walletDebited': false,
              'updatedAt': DateTime.now().toUtc().toIso8601String(),
            });
          }
          await batch.commit();
          return pending.size;
        },
        () => _fallback.runLockoutSweep(dateStr),
      );
}
