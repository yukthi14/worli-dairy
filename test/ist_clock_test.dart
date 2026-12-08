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

    test('free_days offer credits 2 free days (₹120) and enforces usage limit', () async {
      final repo = LocalDairyRepository();
      final startBal = (await repo.watchUser('cust_1').first)!.walletBalance;

      // 1st recharge with off_30day_2free (₹1800+ -> +₹120 bonus)
      final o1 = await repo.createRazorpayOrder(
        userId: 'cust_1',
        amountInr: 1800,
        offerId: 'off_30day_2free',
      );
      expect(o1.previewBonusInr, 120);
      await repo.verifyRazorpayPayment(
        userId: 'cust_1',
        orderId: o1.orderId,
        paymentId: 'pay_free_1',
        signature: 'sig_ok',
      );

      // 2nd recharge hits limit 2/2 -> still +₹120
      final o2 = await repo.createRazorpayOrder(
        userId: 'cust_1',
        amountInr: 1800,
        offerId: 'off_30day_2free',
      );
      expect(o2.previewBonusInr, 120);
      await repo.verifyRazorpayPayment(
        userId: 'cust_1',
        orderId: o2.orderId,
        paymentId: 'pay_free_2',
        signature: 'sig_ok',
      );

      // 3rd recharge exceeds usageLimitPerCustomer (2) -> ₹0 bonus
      final o3 = await repo.createRazorpayOrder(
        userId: 'cust_1',
        amountInr: 1800,
        offerId: 'off_30day_2free',
      );
      expect(o3.previewBonusInr, 0);
      await repo.verifyRazorpayPayment(
        userId: 'cust_1',
        orderId: o3.orderId,
        paymentId: 'pay_free_3',
        signature: 'sig_ok',
      );

      final userAfter = await repo.watchUser('cust_1').first;
      expect(userAfter!.walletBalance, startBal + 5400 + 240);
      expect(userAfter.usedOfferCounts['off_30day_2free'], 2);
    });

    test('new_sub_discount charges ₹1 on new subscriber milk delivery', () async {
      // Dec 9, 2026 10:00 AM UTC -> 3:30 PM IST (before 8 PM cutoff)
      final setupUtc = DateTime.utc(2026, 12, 9, 10, 0);
      final repo = LocalDairyRepository(initialNowUtc: setupUtc);

      final order = await repo.createRazorpayOrder(
        userId: 'cust_2',
        amountInr: 100,
      );
      await repo.verifyRazorpayPayment(
        userId: 'cust_2',
        orderId: order.orderId,
        paymentId: 'pay_new_sub',
        signature: 'sig_ok',
      );

      final saveRes = await repo.upsertSubscription(
        userId: 'cust_2',
        productId: 'prod_cow_milk',
        quantity: 1,
        frequency: SubscriptionFrequency.daily,
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
        startDate: '2026-12-10',
        deliveryInstructions: 'Leave at the door',
        nowOverrideUtc: setupUtc,
      );
      expect(saveRes.ok, true);

      // Dec 10, 2026 6:15 AM IST -> 00:45 UTC (before 7 AM lockout)
      final deliveryUtc = DateTime.utc(2026, 12, 10, 0, 45);
      final markRes = await repo.markDeliveryStop(
        riderId: 'rider_1',
        deliveryId: 'cust_2_2026-12-10',
        status: DeliveryStatus.delivered,
        proofLat: 12.90,
        proofLng: 77.58,
        actionId: 'new_sub_day1',
        nowOverrideUtc: deliveryUtc,
      );
      expect(markRes.status, 'processed');

      final cust2 = await repo.watchUser('cust_2').first;
      expect(cust2!.walletBalance, 99); // Charged ₹1 instead of ₹60
      expect(cust2.usedOfferCounts['off_1rs_new_sub'], 1);
    });

    test('90-day streak awards ₹250 milestone once without double-awarding', () async {
      final setupUtc = DateTime.utc(2026, 12, 9, 10, 0); // 3:30 PM IST Dec 9
      final baseMorningUtc = DateTime.utc(2026, 12, 10, 0, 30); // 6:00 AM IST Dec 10
      final repo = LocalDairyRepository(initialNowUtc: setupUtc);

      // Ensure cust_1 has a daily subscription active from 2026-12-10
      await repo.upsertSubscription(
        userId: 'cust_1',
        subscriptionId: 'sub_cust_1_prod_cow_milk',
        productId: 'prod_cow_milk',
        quantity: 1,
        frequency: SubscriptionFrequency.daily,
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
        startDate: '2026-12-10',
        deliveryInstructions: 'Leave at the door',
        nowOverrideUtc: setupUtc,
      );

      // Fund wallet so 61 daily deliveries succeed cleanly
      final order = await repo.createRazorpayOrder(
        userId: 'cust_1',
        amountInr: 5000,
      );
      await repo.verifyRazorpayPayment(
        userId: 'cust_1',
        orderId: order.orderId,
        paymentId: 'pay_streak_90',
        signature: 'sig_ok',
      );

      // cust_1 starts at streakCount = 30; deliver 61 consecutive days (31..91)
      for (var i = 0; i < 61; i++) {
        final dayMorningUtc = baseMorningUtc.add(Duration(days: i));
        final dStr = IstClock.todayDateStr(dayMorningUtc);
        if (i >= 2) {
          // Restore/create stop 2 days ahead at noon IST (before cutoff)
          final preCutoffUtc =
              dayMorningUtc.subtract(const Duration(days: 1, hours: 6));
          await repo.toggleSkipDate(
            userId: 'cust_1',
            targetDate: dStr,
            isSkipped: false,
            nowOverrideUtc: preCutoffUtc,
          );
        }
        final res = await repo.markDeliveryStop(
          riderId: 'rider_1',
          deliveryId: 'cust_1_$dStr',
          status: DeliveryStatus.delivered,
          proofLat: 12.90,
          proofLng: 77.58,
          actionId: 's90_$i',
          nowOverrideUtc: dayMorningUtc,
        );
        expect(res.status, 'processed');
      }

      final cust1 = await repo.watchUser('cust_1').first;
      expect(cust1!.streakCount, 91);
      expect(cust1.earnedBadges, containsAll(['streak_7', 'streak_30', 'streak_90']));

      final txs = await repo.watchUserTransactions('cust_1').first;
      final milestone90Txs =
          txs.where((t) => t.id == 'milestone_cust_1_90').toList();
      expect(milestone90Txs.length, 1);
      expect(milestone90Txs.first.amount, 250);
    });

    test('updated operational settings persist across logout, login, and restart', () async {
      final repo1 = LocalDairyRepository(persistToPrefs: true);
      await repo1.init();

      await repo1.loginWithPhoneOtp(phone: '+919900000001', otp: '123456');
      await repo1.updateSettings(
        const AppSettings(
          cutoffHourIst: 21,
          cutoffMinuteIst: 30,
          lockoutHourIst: 18,
          lockoutMinuteIst: 45,
          offlineGraceMinutes: 40,
        ),
      );
      await repo1.logout();

      // Re-login as rider on same repository
      await repo1.loginWithPhoneOtp(phone: '+919900000002', otp: '123456');
      final sameSessionSettings = await repo1.watchSettings().first;
      expect(sameSessionSettings.lockoutHourIst, 18);
      expect(sameSessionSettings.lockoutMinuteIst, 45);
      expect(sameSessionSettings.cutoffHourIst, 21);

      // Simulate full app restart
      final repo2 = LocalDairyRepository(persistToPrefs: true);
      await repo2.init();
      final restartedSettings = await repo2.watchSettings().first;
      expect(restartedSettings.lockoutHourIst, 18);
      expect(restartedSettings.lockoutMinuteIst, 45);
      expect(restartedSettings.offlineGraceMinutes, 40);
    });
  });
}
