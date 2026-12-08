import '../models/models.dart';

class DemandLine {
  const DemandLine({
    required this.productId,
    required this.productName,
    required this.productUnit,
    required this.totalQuantity,
    required this.estimatedRevenue,
  });

  final String productId;
  final String productName;
  final String productUnit;
  final int totalQuantity;
  final double estimatedRevenue;
}

class DemandSheet {
  const DemandSheet({
    required this.targetDate,
    required this.isLocked,
    required this.lines,
  });

  final String targetDate;
  final bool isLocked;
  final List<DemandLine> lines;
}

class ActionResult {
  const ActionResult({
    required this.ok,
    required this.message,
    this.cutoffApplied = false,
  });

  final bool ok;
  final String message;
  final bool cutoffApplied;
}

class RazorpayOrderInfo {
  const RazorpayOrderInfo({
    required this.orderId,
    required this.amountPaise,
    required this.keyId,
    required this.previewBonusInr,
    this.appliedOfferId,
  });

  final String orderId;
  final int amountPaise;
  final String keyId;
  final double previewBonusInr;
  final String? appliedOfferId;
}

class SyncBatchItemResult {
  const SyncBatchItemResult({
    required this.actionId,
    required this.status, // processed | duplicate | rejected
    this.reason,
  });

  final String actionId;
  final String status;
  final String? reason;
}

abstract class DairyRepository {
  Future<void> init();

  // Auth
  Future<UserProfile> loginWithPhoneOtp({
    required String phone,
    required String otp,
    String? name,
  });
  Future<UserProfile?> getCurrentUser();
  Future<UserProfile?> getCachedCurrentUser();
  Future<void> logout();

  // Streams / Queries
  Stream<AppSettings> watchSettings();
  Stream<UserProfile?> watchUser(String uid);
  Stream<List<Product>> watchProducts();
  Stream<List<Subscription>> watchUserSubscriptions(String userId);
  Stream<List<DeliveryStop>> watchUserDeliveries(String userId);
  Stream<List<WalletTransaction>> watchUserTransactions(String userId);
  Stream<List<Offer>> watchOffers();
  Stream<List<Complaint>> watchComplaints();

  // Consumer mutations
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
  });

  Future<ActionResult> toggleSkipDate({
    required String userId,
    required String targetDate,
    required bool isSkipped,
    DateTime? nowOverrideUtc,
  });

  Future<ActionResult> addOneTimeAddon({
    required String userId,
    required String targetDate,
    required String productId,
    required int quantity,
    DateTime? nowOverrideUtc,
  });

  Future<void> updateDeliveryInstructions(String userId, String instructions);

  Future<void> submitComplaint({
    required String userId,
    required String customerName,
    required String deliveryId,
    required String deliveryDate,
    required String category,
    required String description,
    String? photoUrl,
  });

  // Razorpay Wallet Recharge
  Future<RazorpayOrderInfo> createRazorpayOrder({
    required String userId,
    required double amountInr,
    String? offerId,
  });

  Future<ActionResult> verifyRazorpayPayment({
    required String userId,
    required String orderId,
    required String paymentId,
    required String signature,
  });

  // Rider
  Stream<List<DeliveryStop>> watchRiderRoute(String riderId, String dateStr);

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
  });

  Future<List<SyncBatchItemResult>> syncOfflineActions(
    List<OfflineDeliveryAction> actions, {
    DateTime? nowOverrideUtc,
  });

  Future<void> reorderRiderStops(String riderId, List<String> orderedStopIds);

  // Admin
  Stream<List<UserProfile>> watchAllUsers();
  Stream<List<Subscription>> watchAllSubscriptions();
  Stream<List<DeliveryStop>> watchDeliveriesForDate(String dateStr);
  Stream<List<DeliveryStop>> watchAllDeliveries();

  Future<DemandSheet> getDemandForDate(String targetDate, {DateTime? nowOverrideUtc});
  Future<void> saveProduct(Product product);
  Future<void> saveOffer(Offer offer);
  Future<void> manualWalletAdjustment({
    required String userId,
    required double amount,
    required bool isCredit,
    required String reason,
    required String adminUid,
  });
  Future<void> assignCustomerToRider({
    required String customerUid,
    required String riderId,
    required int stopOrder,
  });
  Future<void> addRider({
    required String name,
    required String phone,
    required String neighborhood,
  });
  Future<void> resolveComplaint({
    required String complaintId,
    required bool refund,
    required double refundAmount,
    required String adminNote,
  });
  Future<void> updateSettings(AppSettings settings);
  Future<int> runLockoutSweep(String dateStr);
  Future<void> reseedDemoData();
}
