import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:worli_dairy/core/models/models.dart';
import 'package:worli_dairy/core/repositories/local_dairy_repository.dart';
import 'package:worli_dairy/core/services/ist_clock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  group('IST Clock & Cutoff / Lockout Rules', () {
    const settings = AppSettings();

    test('8:00 PM IST cutoff controls tomorrow vs day after tomorrow', () {
      // 7:55 PM IST on Dec 10 -> 14:25 UTC
      final beforeCutoff = DateTime.utc(2026, 12, 10, 14, 25);
      expect(IstClock.isAfterCutoff(settings, overrideUtc: beforeCutoff), false);
      expect(
        IstClock.earliestEffectiveDate(settings, overrideUtc: beforeCutoff),
        '2026-12-11',
      );
      expect(
        IstClock.canModifyDate('2026-12-11', settings, overrideUtc: beforeCutoff),
        true,
      );

      // 8:05 PM IST on Dec 10 -> 14:35 UTC
      final afterCutoff = DateTime.utc(2026, 12, 10, 14, 35);
      expect(IstClock.isAfterCutoff(settings, overrideUtc: afterCutoff), true);
      expect(
        IstClock.earliestEffectiveDate(settings, overrideUtc: afterCutoff),
        '2026-12-12',
      );
      expect(
        IstClock.canModifyDate('2026-12-11', settings, overrideUtc: afterCutoff),
        false,
      );
    });

    test('7:00 AM IST rider lockout triggers accurately', () {
      // 6:55 AM IST = 01:25 UTC
      final beforeLock = DateTime.utc(2026, 12, 11, 1, 25);
      expect(IstClock.isAfterLockout(settings, overrideUtc: beforeLock), false);

      // 7:05 AM IST = 01:35 UTC
      final afterLock = DateTime.utc(2026, 12, 11, 1, 35);
      expect(IstClock.isAfterLockout(settings, overrideUtc: afterLock), true);
    });
  });

  group('LocalDairyRepository One Source of Truth & Idempotency', () {
    test('skipping tomorrow removes stop from rider route and admin demand', () async {
      // 10:00 AM IST -> before 8 PM cutoff
      final fixedUtc = DateTime.utc(2026, 12, 10, 4, 30);
      final repo = LocalDairyRepository(initialNowUtc: fixedUtc);
      final tomorrow = IstClock.tomorrowDateStr(fixedUtc);

      final demandBefore =
          await repo.getDemandForDate(tomorrow, nowOverrideUtc: fixedUtc);
      final milkBefore = demandBefore.lines
          .firstWhere((l) => l.productId == 'prod_cow_milk')
          .totalQuantity;

      final res = await repo.toggleSkipDate(
        userId: 'cust_1',
        targetDate: tomorrow,
        isSkipped: true,
        nowOverrideUtc: fixedUtc,
      );
      expect(res.ok, true);

      final routeTomorrow = await repo.watchRiderRoute('rider_1', tomorrow).first;
      expect(routeTomorrow.any((s) => s.userId == 'cust_1'), false);

      final demandAfter =
          await repo.getDemandForDate(tomorrow, nowOverrideUtc: fixedUtc);
      final milkAfter = demandAfter.lines
          .firstWhere((l) => l.productId == 'prod_cow_milk')
          .totalQuantity;
      expect(milkAfter, milkBefore - 1);
    });

    test('duplicate delivery sync never charges wallet twice', () async {
      // 6:30 AM IST -> 01:00 UTC
      final morningUtc = DateTime.utc(2026, 12, 10, 1, 0);
      final repo = LocalDairyRepository(initialNowUtc: morningUtc);
      final today = IstClock.todayDateStr(morningUtc);
      final stopId = 'cust_1_$today';

      final userBefore = await repo.watchUser('cust_1').first;
      final startBalance = userBefore!.walletBalance;

      final r1 = await repo.markDeliveryStop(
        riderId: 'rider_1',
        deliveryId: stopId,
        status: DeliveryStatus.delivered,
        proofLat: 12.90,
        proofLng: 77.58,
        actionId: 'act_1',
        nowOverrideUtc: morningUtc,
      );
      expect(r1.status, 'processed');

      final r2 = await repo.markDeliveryStop(
        riderId: 'rider_1',
        deliveryId: stopId,
        status: DeliveryStatus.delivered,
        proofLat: 12.90,
        proofLng: 77.58,
        actionId: 'act_1',
        nowOverrideUtc: morningUtc,
      );
      expect(r2.status, 'duplicate');

      final userAfter = await repo.watchUser('cust_1').first;
      expect(userAfter!.walletBalance, startBalance - 90); // 60 milk + 30 curd addon
    });

    test('Razorpay recharge applies bonus offer and respects usage limit', () async {
      final repo = LocalDairyRepository();
      final userBefore = await repo.watchUser('cust_1').first;
      final initialBal = userBefore!.walletBalance;

      // cust_1 has usedOfferCounts['off_2000_bonus'] == 1, limit is 3 -> eligible
      final order = await repo.createRazorpayOrder(
        userId: 'cust_1',
        amountInr: 2000,
        offerId: 'off_2000_bonus',
      );
      expect(order.previewBonusInr, 100);

      final verify1 = await repo.verifyRazorpayPayment(
        userId: 'cust_1',
        orderId: order.orderId,
        paymentId: 'pay_test_999',
        signature: 'sig_ok',
      );
      expect(verify1.ok, true);

      // Repeated callback must NOT credit twice
      final verify2 = await repo.verifyRazorpayPayment(
        userId: 'cust_1',
        orderId: order.orderId,
        paymentId: 'pay_test_999',
        signature: 'sig_ok',
      );
      expect(verify2.message, 'Already credited.');

      final userAfter = await repo.watchUser('cust_1').first;
      expect(userAfter!.walletBalance, initialBal + 2100);
    });

    test('7:00 AM lockout sweep marks open stops missed without charging & allows 6:55 AM offline grace sync at 7:20 AM', () async {
      final morningUtc = DateTime.utc(2026, 12, 10, 1, 25); // 6:55 AM IST
      final repo = LocalDairyRepository(initialNowUtc: morningUtc);
      final today = IstClock.todayDateStr(morningUtc);
      final stopId = 'cust_1_$today';

      final userBefore = await repo.watchUser('cust_1').first;
      final startBal = userBefore!.walletBalance;

      // 7:05 AM IST -> live mark rejected & sweep marks open stops missed_delivery_window
      final afterLockUtc = DateTime.utc(2026, 12, 10, 1, 35); // 7:05 AM IST
      final liveRejected = await repo.markDeliveryStop(
        riderId: 'rider_1',
        deliveryId: stopId,
        status: DeliveryStatus.delivered,
        proofLat: 12.90,
        proofLng: 77.58,
        actionId: 'live_late',
        nowOverrideUtc: afterLockUtc,
      );
      expect(liveRejected.status, 'rejected');

      final swept = await repo.runLockoutSweep(today);
      expect(swept, greaterThan(0));

      final userAfterSweep = await repo.watchUser('cust_1').first;
      expect(userAfterSweep!.walletBalance, startBal); // zero charge

      final sweptStop = (await repo.watchDeliveriesForDate(today).first)
          .firstWhere((d) => d.id == stopId);
      expect(sweptStop.status, DeliveryStatus.notDelivered);
      expect(
        sweptStop.notDeliveredReason,
        NotDeliveredReason.missedDeliveryWindow,
      );

      // 6:55 AM offline delivery syncing at 7:20 AM IST (within 30m grace)
      final sync720Utc = DateTime.utc(2026, 12, 10, 1, 50); // 7:20 AM IST
      final graceSync = await repo.markDeliveryStop(
        riderId: 'rider_1',
        deliveryId: stopId,
        status: DeliveryStatus.delivered,
        proofLat: 12.90,
        proofLng: 77.58,
        actionId: 'offline_655',
        offlineCapturedAtIso: morningUtc.toIso8601String(),
        nowOverrideUtc: sync720Utc,
      );
      expect(graceSync.status, 'processed');
    });

    test('persisted wallet recharge survives simulated app restart', () async {
      final repo1 = LocalDairyRepository(persistToPrefs: true);
      await repo1.init();

      final order = await repo1.createRazorpayOrder(
        userId: 'cust_1',
        amountInr: 2000,
        offerId: 'off_2000_bonus',
      );
      await repo1.verifyRazorpayPayment(
        userId: 'cust_1',
        orderId: order.orderId,
        paymentId: 'pay_persist_001',
        signature: 'sig_ok',
      );

      // Simulate app restart with fresh repository instance
      final repo2 = LocalDairyRepository(persistToPrefs: true);
      await repo2.init();
      final restoredUser = await repo2.watchUser('cust_1').first;
      expect(restoredUser!.walletBalance, 2520);
    });
  });
}
