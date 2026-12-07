import { Offer, UserProfile } from './types';

export interface OfferEvaluationResult {
  eligible: boolean;
  bonusAmount: number;
  discountAmount: number;
  freeDaysGranted: number;
  reason?: string;
}

export function evaluateOfferForRecharge(params: {
  offer: Offer;
  user: UserProfile;
  rechargeAmount: number;
  istDate: string;
}): OfferEvaluationResult {
  const { offer, user, rechargeAmount, istDate } = params;

  if (!offer.isActive) {
    return { eligible: false, bonusAmount: 0, discountAmount: 0, freeDaysGranted: 0, reason: 'Offer is inactive.' };
  }
  if (istDate < offer.startDate || istDate > offer.endDate) {
    return { eligible: false, bonusAmount: 0, discountAmount: 0, freeDaysGranted: 0, reason: 'Offer expired or not started.' };
  }

  const usedCount = user.usedOfferCounts[offer.id] ?? 0;
  if (usedCount >= offer.usageLimitPerCustomer) {
    return {
      eligible: false,
      bonusAmount: 0,
      discountAmount: 0,
      freeDaysGranted: 0,
      reason: 'Customer usage limit reached for this offer.',
    };
  }

  if (offer.type === 'bonus_credit') {
    const minAmount = offer.minRechargeAmount ?? 0;
    if (rechargeAmount < minAmount) {
      return {
        eligible: false,
        bonusAmount: 0,
        discountAmount: 0,
        freeDaysGranted: 0,
        reason: `Minimum recharge of ₹${minAmount} required.`,
      };
    }
    return {
      eligible: true,
      bonusAmount: offer.value,
      discountAmount: offer.value,
      freeDaysGranted: 0,
    };
  }

  if (offer.type === 'free_days') {
    const minAmount = offer.minRechargeAmount ?? 1500;
    if (rechargeAmount < minAmount) {
      return {
        eligible: false,
        bonusAmount: 0,
        discountAmount: 0,
        freeDaysGranted: 0,
        reason: `Minimum prepaid plan of ₹${minAmount} required.`,
      };
    }
    // Convert free days into wallet credit equivalent or tracked free days
    return {
      eligible: true,
      bonusAmount: offer.value * 60, // ₹60/day standard Cow Milk 500ml credit
      discountAmount: offer.value * 60,
      freeDaysGranted: offer.value,
    };
  }

  return {
    eligible: false,
    bonusAmount: 0,
    discountAmount: 0,
    freeDaysGranted: 0,
    reason: 'Offer applies to subscription delivery, not wallet recharge.',
  };
}

export function evaluateNewSubscriberOfferForDelivery(params: {
  offer: Offer;
  user: UserProfile;
  deliveredOrderCount: number;
  baseItemPrice: number;
  istDate: string;
}): { eligible: boolean; discountedUnitPrice: number; discountGiven: number } {
  const { offer, user, deliveredOrderCount, baseItemPrice, istDate } = params;

  if (
    !offer.isActive ||
    offer.type !== 'new_sub_discount' ||
    istDate < offer.startDate ||
    istDate > offer.endDate
  ) {
    return { eligible: false, discountedUnitPrice: baseItemPrice, discountGiven: 0 };
  }

  const usedCount = user.usedOfferCounts[offer.id] ?? 0;
  if (usedCount >= offer.usageLimitPerCustomer || deliveredOrderCount >= 7) {
    return { eligible: false, discountedUnitPrice: baseItemPrice, discountGiven: 0 };
  }

  const promoPrice = Math.min(baseItemPrice, offer.value);
  return {
    eligible: true,
    discountedUnitPrice: promoPrice,
    discountGiven: Math.max(0, baseItemPrice - promoPrice),
  };
}

export interface MilestoneReward {
  badgeId: string;
  streakTarget: number;
  title: string;
  walletCredit: number;
}

export const STREAK_MILESTONES: MilestoneReward[] = [
  { badgeId: 'streak_7', streakTarget: 7, title: '7-Day Freshness Streak', walletCredit: 25 },
  { badgeId: 'streak_30', streakTarget: 30, title: '30-Day Streak — Free Curd Bonus', walletCredit: 60 },
  { badgeId: 'streak_90', streakTarget: 90, title: '90-Day Dairy Champion', walletCredit: 250 },
];

export function computeNewMilestonesForStreak(params: {
  newStreakCount: number;
  earnedBadges: string[];
}): MilestoneReward[] {
  return STREAK_MILESTONES.filter(
    (m) => params.newStreakCount >= m.streakTarget && !params.earnedBadges.includes(m.badgeId)
  );
}
