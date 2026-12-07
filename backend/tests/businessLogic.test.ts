import { describe, expect, it } from 'vitest';
import { computeDemandForDate } from '../shared/demandLogic';
import {
  canModifyDeliveryDate,
  getEarliestEffectiveDeliveryDate,
  isAfterOrderCutoffIst,
  isAfterRiderLockoutIst,
  toIstParts,
  validateRiderDeliveryAction,
} from '../shared/istTime';
import {
  computeNewMilestonesForStreak,
  evaluateNewSubscriberOfferForDelivery,
  evaluateOfferForRecharge,
} from '../shared/offerLogic';
import { DayOverride, Offer, Subscription, UserProfile } from '../shared/types';
import { isLowBalance, planWalletCredit, planWalletDebit } from '../shared/walletLogic';

describe('IST Timezone, 8:00 PM Cutoff & 7:00 AM Rider Lockout', () => {
  it('converts UTC timestamp to IST parts accurately', () => {
    // 2026-12-10 14:25:00 UTC == 2026-12-10 19:55:00 IST
    const utc = new Date('2026-12-10T14:25:00.000Z');
    const ist = toIstParts(utc);
    expect(ist.dateStr).toBe('2026-12-10');
    expect(ist.hour).toBe(19);
    expect(ist.minute).toBe(55);
  });

  it('enforces 8:00 PM IST cutoff for tomorrow deliveries', () => {
    // 7:55 PM IST -> before cutoff -> tomorrow (Dec 11) allowed
    const beforeCutoff = new Date('2026-12-10T14:25:00.000Z');
    expect(isAfterOrderCutoffIst(beforeCutoff)).toBe(false);
    expect(getEarliestEffectiveDeliveryDate(beforeCutoff)).toBe('2026-12-11');
    expect(canModifyDeliveryDate(beforeCutoff, '2026-12-11').allowed).toBe(true);

    // 8:05 PM IST -> after cutoff -> tomorrow (Dec 11) rejected, earliest is Dec 12
    const afterCutoff = new Date('2026-12-10T14:35:00.000Z');
    expect(isAfterOrderCutoffIst(afterCutoff)).toBe(true);
    expect(getEarliestEffectiveDeliveryDate(afterCutoff)).toBe('2026-12-12');
    const dec11Check = canModifyDeliveryDate(afterCutoff, '2026-12-11');
    expect(dec11Check.allowed).toBe(false);
    expect(dec11Check.earliestAllowedDate).toBe('2026-12-12');
  });

  it('enforces 7:00 AM IST rider lockout on server', () => {
    // 6:55 AM IST = 01:25 UTC
    const beforeLockout = new Date('2026-12-11T01:25:00.000Z');
    expect(isAfterRiderLockoutIst(beforeLockout)).toBe(false);
    const liveOk = validateRiderDeliveryAction({
      serverNowUtc: beforeLockout,
      deliveryDateStr: '2026-12-11',
      hasProof: true,
    });
    expect(liveOk.allowed).toBe(true);

    // 7:05 AM IST = 01:35 UTC -> online action rejected
    const afterLockout = new Date('2026-12-11T01:35:00.000Z');
    expect(isAfterRiderLockoutIst(afterLockout)).toBe(true);
    const liveBlocked = validateRiderDeliveryAction({
      serverNowUtc: afterLockout,
      deliveryDateStr: '2026-12-11',
      hasProof: true,
    });
    expect(liveBlocked.allowed).toBe(false);
  });

  it('handles offline action at 6:55 AM syncing at 7:20 AM with proof vs spoofing at 9:00 AM', () => {
    const capturedAt655 = '2026-12-11T01:25:00.000Z'; // 6:55 AM IST
    const syncAt720 = new Date('2026-12-11T01:50:00.000Z'); // 7:20 AM IST (within 30m grace)
    const validGrace = validateRiderDeliveryAction({
      serverNowUtc: syncAt720,
      deliveryDateStr: '2026-12-11',
      offlineCapturedAtIso: capturedAt655,
      hasProof: true,
    });
    expect(validGrace.allowed).toBe(true);
    expect(validGrace.acceptedViaOfflineGrace).toBe(true);

    // Reject if no proof attached
    const noProof = validateRiderDeliveryAction({
      serverNowUtc: syncAt720,
      deliveryDateStr: '2026-12-11',
      offlineCapturedAtIso: capturedAt655,
      hasProof: false,
    });
    expect(noProof.allowed).toBe(false);

    // Reject if syncing way too late (e.g., 9:00 AM IST = 03:30 UTC)
    const syncAt900 = new Date('2026-12-11T03:30:00.000Z');
    const expiredGrace = validateRiderDeliveryAction({
      serverNowUtc: syncAt900,
      deliveryDateStr: '2026-12-11',
      offlineCapturedAtIso: capturedAt655,
      hasProof: true,
    });
    expect(expiredGrace.allowed).toBe(false);
  });
});

describe('Demand Sheet & One Source of Truth', () => {
  it('removes skipped deliveries and includes one-time addons in demand', () => {
    const subs: Subscription[] = [
      {
        id: 's1',
        userId: 'u1',
        productId: 'p_milk',
        productName: 'Cow Milk',
        productUnit: '500 ml',
        unitPrice: 60,
        quantity: 2,
        frequency: 'daily',
        weekdays: [],
        startDate: '2026-12-01',
        effectiveFromDate: '2026-12-01',
        status: 'active',
        deliveryInstructions: 'Leave at door',
        updatedAt: '2026-12-01T00:00:00Z',
      },
      {
        id: 's2',
        userId: 'u2',
        productId: 'p_milk',
        productName: 'Cow Milk',
        productUnit: '500 ml',
        unitPrice: 60,
        quantity: 1,
        frequency: 'daily',
        weekdays: [],
        startDate: '2026-12-01',
        effectiveFromDate: '2026-12-01',
        status: 'active',
        deliveryInstructions: 'Ring bell',
        updatedAt: '2026-12-01T00:00:00Z',
      },
    ];

    const overrides: Record<string, DayOverride> = {
      u1: {
        id: 'u1_2026-12-11',
        userId: 'u1',
        date: '2026-12-11',
        isSkipped: true,
        addons: [],
        updatedAt: '2026-12-10T10:00:00Z',
      },
      u2: {
        id: 'u2_2026-12-11',
        userId: 'u2',
        date: '2026-12-11',
        isSkipped: false,
        addons: [
          {
            productId: 'p_curd',
            productName: 'Fresh Curd',
            productUnit: '200 g',
            unitPrice: 30,
            quantity: 1,
          },
        ],
        updatedAt: '2026-12-10T10:00:00Z',
      },
    };

    const demand = computeDemandForDate(subs, overrides, '2026-12-11');
    expect(demand).toHaveLength(2);
    expect(demand.find((d) => d.productId === 'p_milk')?.totalQuantity).toBe(1);
    expect(demand.find((d) => d.productId === 'p_curd')?.totalQuantity).toBe(1);
  });
});

describe('Wallet Deductions, Low Balance & Offer Calculations', () => {
  it('plans wallet debit safely and prevents overdraft when disallowed', () => {
    const okDebit = planWalletDebit({
      userId: 'u1',
      currentBalance: 420,
      amount: 60,
      title: 'Milk Purchase',
      description: 'Cow Milk x1',
      referenceId: 'del_1',
      idempotencyKey: 'delivery_del_1',
      nowIso: '2026-12-10T01:00:00Z',
      istDate: '2026-12-10',
    });
    expect(okDebit.ok).toBe(true);
    expect(okDebit.plan?.newBalance).toBe(360);

    const failDebit = planWalletDebit({
      userId: 'u1',
      currentBalance: 40,
      amount: 60,
      title: 'Milk Purchase',
      description: 'Cow Milk x1',
      referenceId: 'del_2',
      idempotencyKey: 'delivery_del_2',
      nowIso: '2026-12-10T01:00:00Z',
      istDate: '2026-12-10',
    });
    expect(failDebit.ok).toBe(false);
    expect(isLowBalance(100, 60)).toBe(true);
    expect(isLowBalance(200, 60)).toBe(false);
  });

  it('calculates recharge bonus offer and enforces usage limits', () => {
    const offer: Offer = {
      id: 'off_2000_bonus',
      title: '₹100 Bonus Credit on ₹2000 Recharge',
      description: 'Extra ₹100 on ₹2000+ recharge',
      type: 'bonus_credit',
      value: 100,
      minRechargeAmount: 2000,
      eligibility: 'all',
      startDate: '2026-12-01',
      endDate: '2026-12-31',
      usageLimitPerCustomer: 1,
      isActive: true,
      usedCount: 0,
      totalDiscountGiven: 0,
    };

    const user: UserProfile = {
      uid: 'u1',
      name: 'Yukthi',
      phone: '+919900112233',
      role: 'consumer',
      walletBalance: 420,
      streakCount: 30,
      longestStreak: 30,
      earnedBadges: ['streak_7', 'streak_30'],
      bottlesDueForReturn: 2,
      usedOfferCounts: {},
      createdAt: '2026-11-01T00:00:00Z',
    };

    const belowMin = evaluateOfferForRecharge({
      offer,
      user,
      rechargeAmount: 1000,
      istDate: '2026-12-10',
    });
    expect(belowMin.eligible).toBe(false);

    const eligible = evaluateOfferForRecharge({
      offer,
      user,
      rechargeAmount: 2000,
      istDate: '2026-12-10',
    });
    expect(eligible.eligible).toBe(true);
    expect(eligible.bonusAmount).toBe(100);

    // Usage limit reached
    user.usedOfferCounts[offer.id] = 1;
    const limitReached = evaluateOfferForRecharge({
      offer,
      user,
      rechargeAmount: 2000,
      istDate: '2026-12-10',
    });
    expect(limitReached.eligible).toBe(false);
  });

  it('awards milestone rewards without double-awarding and evaluates ₹1 new subscriber offer', () => {
    const rewards = computeNewMilestonesForStreak({
      newStreakCount: 30,
      earnedBadges: ['streak_7'],
    });
    expect(rewards).toHaveLength(1);
    expect(rewards[0].badgeId).toBe('streak_30');

    const newSubOffer: Offer = {
      id: 'off_1rs_milk',
      title: 'First 7 Days at ₹1',
      description: 'New subscribers get first 7 milk deliveries at ₹1',
      type: 'new_sub_discount',
      value: 1,
      eligibility: 'new_subscribers',
      startDate: '2026-12-01',
      endDate: '2026-12-31',
      usageLimitPerCustomer: 7,
      isActive: true,
      usedCount: 0,
      totalDiscountGiven: 0,
    };
    const user: UserProfile = {
      uid: 'u_new',
      name: 'Arjun',
      phone: '+919900112244',
      role: 'consumer',
      walletBalance: 100,
      streakCount: 0,
      longestStreak: 0,
      earnedBadges: [],
      bottlesDueForReturn: 0,
      usedOfferCounts: {},
      createdAt: '2026-12-10T00:00:00Z',
    };

    const res = evaluateNewSubscriberOfferForDelivery({
      offer: newSubOffer,
      user,
      deliveredOrderCount: 0,
      baseItemPrice: 60,
      istDate: '2026-12-10',
    });
    expect(res.eligible).toBe(true);
    expect(res.discountedUnitPrice).toBe(1);
    expect(res.discountGiven).toBe(59);

    const creditPlan = planWalletCredit({
      userId: 'u1',
      currentBalance: 420,
      amount: 100,
      type: 'offer',
      title: 'Offer Credit',
      description: 'Bonus',
      referenceId: 'off_1',
      idempotencyKey: 'k1',
      nowIso: '2026-12-10T00:00:00Z',
      istDate: '2026-12-10',
    });
    expect(creditPlan.plan?.newBalance).toBe(520);
  });
});
