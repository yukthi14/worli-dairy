import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/ist_clock.dart';
import 'dairy_repository.dart';

/// Production Firebase repository backed by Firestore streams, Firebase Auth custom tokens,
/// and the hosted Cloud Functions / Express backend for server-enforced rules.
class FirebaseDairyRepository implements DairyRepository {
  FirebaseDairyRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    http.Client? httpClient,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _http = httpClient ?? http.Client();

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final http.Client _http;

  Future<Map<String, String>> _authHeaders() async {
    final token = await _auth.currentUser?.getIdToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> _post(
      String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    final resp = await _http.post(
      uri,
      headers: await _authHeaders(),
      body: jsonEncode(body),
    );
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode >= 400) {
      throw Exception(decoded['error'] ?? decoded['message'] ?? 'Request failed');
    }
    return decoded;
  }

  @override
  Future<UserProfile> loginWithPhoneOtp({
    required String phone,
    required String otp,
    String? name,
  }) async {
    final res = await _post('/auth/verify-otp', {
      'phone': phone,
      'otp': otp,
      if (name != null) 'name': name,
    });
    final customToken = res['customToken'] as String;
    await _auth.signInWithCustomToken(customToken);
    return UserProfile.fromMap(Map<String, dynamic>.from(res['user'] as Map));
  }

  @override
  Future<UserProfile?> getCurrentUser() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    final snap = await _db.collection('users').doc(uid).get();
    if (!snap.exists) return null;
    return UserProfile.fromMap(snap.data()!);
  }

  @override
  Future<void> logout() => _auth.signOut();

  @override
  Stream<AppSettings> watchSettings() =>
      _db.collection('settings').doc('app').snapshots().map(
            (s) => s.exists ? AppSettings.fromMap(s.data()!) : const AppSettings(),
          );

  @override
  Stream<UserProfile?> watchUser(String uid) =>
      _db.collection('users').doc(uid).snapshots().map(
            (s) => s.exists ? UserProfile.fromMap(s.data()!) : null,
          );

  @override
  Stream<List<Product>> watchProducts() => _db
      .collection('products')
      .snapshots()
      .map((q) => q.docs.map((d) => Product.fromMap(d.data())).toList());

  @override
  Stream<List<Subscription>> watchUserSubscriptions(String userId) => _db
      .collection('subscriptions')
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map((q) => q.docs.map((d) => Subscription.fromMap(d.data())).toList());

  @override
  Stream<List<DeliveryStop>> watchUserDeliveries(String userId) => _db
      .collection('deliveries')
      .where('userId', isEqualTo: userId)
      .orderBy('deliveryDate', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => DeliveryStop.fromMap(d.data())).toList());

  @override
  Stream<List<WalletTransaction>> watchUserTransactions(String userId) => _db
      .collection('walletTransactions')
      .where('userId', isEqualTo: userId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((q) =>
          q.docs.map((d) => WalletTransaction.fromMap(d.data())).toList());

  @override
  Stream<List<Offer>> watchOffers() => _db
      .collection('offers')
      .snapshots()
      .map((q) => q.docs.map((d) => Offer.fromMap(d.data())).toList());

  @override
  Stream<List<Complaint>> watchComplaints() => _db
      .collection('complaints')
      .snapshots()
      .map((q) => q.docs.map((d) => Complaint.fromMap(d.data())).toList());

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
    final res = await _post('/subscriptions/upsert', {
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
      'productId': productId,
      'quantity': quantity,
      'frequency': frequency.name,
      'weekdays': weekdays,
      'startDate': startDate,
      'deliveryInstructions': deliveryInstructions,
      'pauseStartDate': pauseStartDate,
      'pauseEndDate': pauseEndDate,
    });
    return ActionResult(
      ok: true,
      cutoffApplied: res['cutoffApplied'] as bool? ?? false,
      message: res['message'] as String? ?? 'Subscription updated.',
    );
  }

  @override
  Future<ActionResult> toggleSkipDate({
    required String userId,
    required String targetDate,
    required bool isSkipped,
    DateTime? nowOverrideUtc,
  }) async {
    try {
      final res = await _post('/deliveries/skip', {
        'targetDate': targetDate,
        'isSkipped': isSkipped,
      });
      return ActionResult(
        ok: res['ok'] as bool? ?? true,
        message: res['message'] as String? ?? 'Updated.',
      );
    } catch (e) {
      return ActionResult(ok: false, cutoffApplied: true, message: e.toString());
    }
  }

  @override
  Future<ActionResult> addOneTimeAddon({
    required String userId,
    required String targetDate,
    required String productId,
    required int quantity,
    DateTime? nowOverrideUtc,
  }) async {
    try {
      final res = await _post('/deliveries/addon', {
        'targetDate': targetDate,
        'productId': productId,
        'quantity': quantity,
      });
      return ActionResult(
        ok: res['ok'] as bool? ?? true,
        message: res['message'] as String? ?? 'Add-on saved.',
      );
    } catch (e) {
      return ActionResult(ok: false, cutoffApplied: true, message: e.toString());
    }
  }

  @override
  Future<void> updateDeliveryInstructions(String userId, String instructions) {
    return _db
        .collection('users')
        .doc(userId)
        .update({'deliveryInstructions': instructions});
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
  }

  @override
  Future<RazorpayOrderInfo> createRazorpayOrder({
    required String userId,
    required double amountInr,
    String? offerId,
  }) async {
    final res = await _post('/wallet/razorpay/create-order', {
      'amountInr': amountInr,
      if (offerId != null) 'offerId': offerId,
    });
    return RazorpayOrderInfo(
      orderId: res['orderId'] as String,
      amountPaise: (res['amountPaise'] as num).toInt(),
      keyId: res['keyId'] as String,
      previewBonusInr: (res['previewBonusInr'] as num?)?.toDouble() ?? 0,
      appliedOfferId: res['appliedOfferId'] as String?,
    );
  }

  @override
  Future<ActionResult> verifyRazorpayPayment({
    required String userId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final res = await _post('/wallet/razorpay/verify', {
      'orderId': orderId,
      'paymentId': paymentId,
      'signature': signature,
    });
    final bonus = (res['bonusCredited'] as num?)?.toDouble() ?? 0;
    final credited = (res['creditedAmount'] as num?)?.toDouble() ?? 0;
    return ActionResult(
      ok: true,
      message: bonus > 0
          ? 'Credited ₹${credited.toInt()} + ₹${bonus.toInt()} offer bonus!'
          : 'Credited ₹${credited.toInt()} to wallet!',
    );
  }

  @override
  Stream<List<DeliveryStop>> watchRiderRoute(String riderId, String dateStr) =>
      _db
          .collection('deliveries')
          .where('riderId', isEqualTo: riderId)
          .where('deliveryDate', isEqualTo: dateStr)
          .orderBy('stopOrder')
          .snapshots()
          .map((q) => q.docs
              .map((d) => DeliveryStop.fromMap(d.data()))
              .where((s) => s.status != DeliveryStatus.skipped)
              .toList());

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
    try {
      final res = await _post('/rider/deliveries/mark', {
        'deliveryId': deliveryId,
        'status':
            status == DeliveryStatus.delivered ? 'delivered' : 'not_delivered',
        if (notDeliveredReason != null)
          'notDeliveredReason': notDeliveredReason.apiValue,
        'proofPhotoUrl': proofPhotoUrl,
        'proofLat': proofLat,
        'proofLng': proofLng,
        'bottlesCollected': bottlesCollected,
        'codCollected': codCollected,
        'actionId': actionId,
        if (offlineCapturedAtIso != null)
          'offlineCapturedAtIso': offlineCapturedAtIso,
      });
      return SyncBatchItemResult(
        actionId: actionId,
        status: res['status'] as String? ?? 'processed',
        reason: res['reason'] as String?,
      );
    } catch (e) {
      return SyncBatchItemResult(
        actionId: actionId,
        status: 'rejected',
        reason: e.toString(),
      );
    }
  }

  @override
  Future<List<SyncBatchItemResult>> syncOfflineActions(
    List<OfflineDeliveryAction> actions, {
    DateTime? nowOverrideUtc,
  }) async {
    final res = await _post('/rider/deliveries/sync-batch', {
      'actions': actions.map((a) => a.toMap()).toList(),
    });
    final list = res['results'] as List<dynamic>? ?? const [];
    return list
        .map((e) => SyncBatchItemResult(
              actionId: e['actionId'] as String,
              status: e['status'] as String,
              reason: e['reason'] as String?,
            ))
        .toList();
  }

  @override
  Future<void> reorderRiderStops(
      String riderId, List<String> orderedStopIds) async {
    final batch = _db.batch();
    for (var i = 0; i < orderedStopIds.length; i++) {
      batch.update(
        _db.collection('deliveries').doc(orderedStopIds[i]),
        {'stopOrder': i + 1},
      );
    }
    await batch.commit();
  }

  @override
  Stream<List<UserProfile>> watchAllUsers() => _db
      .collection('users')
      .snapshots()
      .map((q) => q.docs.map((d) => UserProfile.fromMap(d.data())).toList());

  @override
  Stream<List<DeliveryStop>> watchDeliveriesForDate(String dateStr) => _db
      .collection('deliveries')
      .where('deliveryDate', isEqualTo: dateStr)
      .snapshots()
      .map((q) => q.docs.map((d) => DeliveryStop.fromMap(d.data())).toList());

  @override
  Stream<List<DeliveryStop>> watchAllDeliveries() => _db
      .collection('deliveries')
      .snapshots()
      .map((q) => q.docs.map((d) => DeliveryStop.fromMap(d.data())).toList());

  @override
  Future<DemandSheet> getDemandForDate(String targetDate,
      {DateTime? nowOverrideUtc}) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}/admin/demand?date=$targetDate');
    final resp = await _http.get(uri, headers: await _authHeaders());
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawLines = decoded['lines'] as List<dynamic>? ?? const [];
    return DemandSheet(
      targetDate: decoded['targetDate'] as String? ?? targetDate,
      isLocked: decoded['isLocked'] as bool? ?? false,
      lines: rawLines
          .map((e) => DemandLine(
                productId: e['productId'] as String,
                productName: e['productName'] as String,
                productUnit: e['productUnit'] as String,
                totalQuantity: (e['totalQuantity'] as num).toInt(),
                estimatedRevenue: (e['estimatedRevenue'] as num).toDouble(),
              ))
          .toList(),
    );
  }

  @override
  Future<void> saveProduct(Product product) =>
      _db.collection('products').doc(product.id).set(product.toMap());

  @override
  Future<void> saveOffer(Offer offer) =>
      _db.collection('offers').doc(offer.id).set(offer.toMap());

  @override
  Future<void> manualWalletAdjustment({
    required String userId,
    required double amount,
    required bool isCredit,
    required String reason,
    required String adminUid,
  }) async {
    await _post('/admin/wallet-adjustment', {
      'userId': userId,
      'amount': amount,
      'type': isCredit ? 'credit' : 'debit',
      'reason': reason,
    });
  }

  @override
  Future<void> assignCustomerToRider({
    required String customerUid,
    required String riderId,
    required int stopOrder,
  }) async {
    await _db.collection('users').doc(customerUid).update({
      'assignedRiderId': riderId,
      'stopOrder': stopOrder,
    });
  }

  @override
  Future<void> addRider({
    required String name,
    required String phone,
    required String neighborhood,
  }) async {
    final uid = 'rider_${DateTime.now().millisecondsSinceEpoch}';
    await _db.collection('users').doc(uid).set(
          UserProfile(
            uid: uid,
            name: name,
            phone: phone,
            role: UserRole.rider,
            neighborhood: neighborhood,
            createdAt: IstClock.todayDateStr(),
          ).toMap(),
        );
  }

  @override
  Future<void> resolveComplaint({
    required String complaintId,
    required bool refund,
    required double refundAmount,
    required String adminNote,
  }) async {
    await _post('/admin/complaints/resolve', {
      'complaintId': complaintId,
      'action': refund ? 'refund' : 'resolve',
      'refundAmount': refundAmount,
      'adminNote': adminNote,
    });
  }

  @override
  Future<void> updateSettings(AppSettings settings) async {
    await _post('/admin/settings', settings.toMap());
  }

  @override
  Future<int> runLockoutSweep(String dateStr) async {
    final res = await _post('/admin/lockout-sweep', {'date': dateStr});
    return (res['lockedCount'] as num?)?.toInt() ?? 0;
  }
}
