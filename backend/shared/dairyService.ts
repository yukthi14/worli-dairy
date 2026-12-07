import * as crypto from 'crypto';
import type { Firestore } from 'firebase-admin/firestore';
import {
  buildItemsForUserOnDate,
  computeDemandForDate,
  DemandLine,
} from './demandLogic';
import {
  addDaysToIstDateStr,
  canModifyDeliveryDate,
  getEarliestEffectiveDeliveryDate,
  toIstParts,
  validateRiderDeliveryAction,
} from './istTime';
import {
  computeNewMilestonesForStreak,
  evaluateNewSubscriberOfferForDelivery,
  evaluateOfferForRecharge,
} from './offerLogic';
import {
  AppSettings,
  DayOverride,
  DEFAULT_SETTINGS,
  DeliveryStop,
  NotDeliveredReason,
  Offer,
  Product,
  Subscription,
  SubscriptionFrequency,
  UserProfile,
} from './types';
import { planWalletCredit, planWalletDebit } from './walletLogic';

export class DairyService {
  constructor(
    private readonly db: Firestore,
    private readonly razorpayConfig: {
      keyId: string;
      keySecret: string;
      webhookSecret?: string;
    }
  ) {}

  async getSettings(): Promise<AppSettings> {
    const snap = await this.db.collection('settings').doc('app').get();
    if (!snap.exists) return DEFAULT_SETTINGS;
    return { ...DEFAULT_SETTINGS, ...(snap.data() as Partial<AppSettings>) };
  }

  async syncUserDeliveryForDate(userId: string, targetDateStr: string): Promise<void> {
    const userSnap = await this.db.collection('users').doc(userId).get();
    if (!userSnap.exists) return;
    const user = userSnap.data() as UserProfile;
    if (user.role !== 'consumer') return;

    const subsSnap = await this.db
      .collection('subscriptions')
      .where('userId', '==', userId)
      .where('status', '==', 'active')
      .get();
    const userSubs = subsSnap.docs.map((d) => d.data() as Subscription);

    const overrideId = `${userId}_${targetDateStr}`;
    const overrideSnap = await this.db.collection('dayOverrides').doc(overrideId).get();
    const override = overrideSnap.exists
      ? (overrideSnap.data() as DayOverride)
      : undefined;

    const { items, isSkipped, totalAmount } = buildItemsForUserOnDate(
      userSubs,
      override,
      targetDateStr
    );

    const deliveryId = `${userId}_${targetDateStr}`;
    const deliveryRef = this.db.collection('deliveries').doc(deliveryId);
    const existingSnap = await deliveryRef.get();

    // Never overwrite a delivery that has already been completed
    if (existingSnap.exists) {
      const existing = existingSnap.data() as DeliveryStop;
      if (existing.status === 'delivered' || existing.status === 'not_delivered') {
        return;
      }
    }

    if (isSkipped || items.length === 0) {
      if (isSkipped) {
        const skippedDoc: DeliveryStop = {
          id: deliveryId,
          userId,
          customerName: user.name,
          customerPhone: user.phone,
          address: user.address ?? 'Bengaluru',
          neighborhood: user.neighborhood ?? 'Bengaluru',
          lat: user.lat ?? 12.9121,
          lng: user.lng ?? 77.6446,
          riderId: user.assignedRiderId ?? 'rider_1',
          stopOrder: user.stopOrder ?? 99,
          deliveryDate: targetDateStr,
          items: [],
          totalAmount: 0,
          deliveryInstructions: user.deliveryInstructions ?? 'Leave at the door',
          status: 'skipped',
          walletDebited: false,
          updatedAt: new Date().toISOString(),
        };
        await deliveryRef.set(skippedDoc);
      } else if (existingSnap.exists) {
        await deliveryRef.delete();
      }
      return;
    }

    const stopDoc: DeliveryStop = {
      id: deliveryId,
      userId,
      customerName: user.name,
      customerPhone: user.phone,
      address: user.address ?? 'Bengaluru',
      neighborhood: user.neighborhood ?? 'Bengaluru',
      lat: user.lat ?? 12.9121,
      lng: user.lng ?? 77.6446,
      riderId: user.assignedRiderId ?? 'rider_1',
      stopOrder: user.stopOrder ?? 99,
      deliveryDate: targetDateStr,
      items,
      totalAmount,
      deliveryInstructions: user.deliveryInstructions ?? 'Leave at the door',
      status: 'pending',
      walletDebited: false,
      updatedAt: new Date().toISOString(),
    };
    await deliveryRef.set(stopDoc);
  }

  async upsertSubscription(params: {
    userId: string;
    subscriptionId?: string;
    productId: string;
    quantity: number;
    frequency: SubscriptionFrequency;
    weekdays: number[];
    startDate: string;
    deliveryInstructions: string;
    pauseStartDate?: string | null;
    pauseEndDate?: string | null;
    nowUtc?: Date;
  }): Promise<{ subscription: Subscription; cutoffApplied: boolean; message: string }> {
    const nowUtc = params.nowUtc ?? new Date();
    const settings = await this.getSettings();
    const ist = toIstParts(nowUtc);
    const tomorrowIst = addDaysToIstDateStr(ist.dateStr, 1);
    const earliest = getEarliestEffectiveDeliveryDate(nowUtc, settings);

    const productSnap = await this.db.collection('products').doc(params.productId).get();
    if (!productSnap.exists) {
      throw new Error('Selected product not found.');
    }
    const product = productSnap.data() as Product;
    if (!product.isActive) {
      throw new Error('Selected product is currently inactive.');
    }

    const effectiveStart =
      params.startDate > earliest ? params.startDate : earliest;
    const cutoffApplied = earliest > tomorrowIst && params.startDate <= tomorrowIst;

    const subId = params.subscriptionId ?? `sub_${params.userId}_${params.productId}`;
    const sub: Subscription = {
      id: subId,
      userId: params.userId,
      productId: product.id,
      productName: product.name,
      productUnit: product.unit,
      unitPrice: product.price,
      quantity: Math.max(1, Math.min(20, Math.round(params.quantity))),
      frequency: params.frequency,
      weekdays: params.weekdays,
      startDate: effectiveStart,
      effectiveFromDate: earliest,
      pauseStartDate: params.pauseStartDate ?? null,
      pauseEndDate: params.pauseEndDate ?? null,
      status: 'active',
      deliveryInstructions: params.deliveryInstructions || 'Leave at the door',
      updatedAt: nowUtc.toISOString(),
    };

    await this.db.collection('subscriptions').doc(subId).set(sub);
    await this.db.collection('users').doc(params.userId).update({
      deliveryInstructions: sub.deliveryInstructions,
    });

    await this.syncUserDeliveryForDate(params.userId, tomorrowIst);
    await this.syncUserDeliveryForDate(
      params.userId,
      addDaysToIstDateStr(ist.dateStr, 2)
    );

    const message = cutoffApplied
      ? 'Updated! Since it is past 8:00 PM IST cutoff, changes apply from the day after tomorrow.'
      : 'Subscription updated for tomorrow morning delivery.';

    return { subscription: sub, cutoffApplied, message };
  }

  async setSkipForDate(params: {
    userId: string;
    targetDate: string;
    isSkipped: boolean;
    nowUtc?: Date;
  }): Promise<{ ok: boolean; effectiveDate: string; message: string }> {
    const nowUtc = params.nowUtc ?? new Date();
    const settings = await this.getSettings();
    const check = canModifyDeliveryDate(nowUtc, params.targetDate, settings);

    if (!check.allowed) {
      return {
        ok: false,
        effectiveDate: check.earliestAllowedDate,
        message: check.reason!,
      };
    }

    const overrideId = `${params.userId}_${params.targetDate}`;
    const ref = this.db.collection('dayOverrides').doc(overrideId);
    const snap = await ref.get();
    const existing = snap.exists ? (snap.data() as DayOverride) : null;

    const updated: DayOverride = {
      id: overrideId,
      userId: params.userId,
      date: params.targetDate,
      isSkipped: params.isSkipped,
      addons: existing?.addons ?? [],
      updatedAt: nowUtc.toISOString(),
    };
    await ref.set(updated);
    await this.syncUserDeliveryForDate(params.userId, params.targetDate);

    return {
      ok: true,
      effectiveDate: params.targetDate,
      message: params.isSkipped
        ? `Skipped delivery for ${params.targetDate}. Removed from rider route & demand sheet.`
        : `Restored delivery for ${params.targetDate}.`,
    };
  }

  async addOneTimeAddon(params: {
    userId: string;
    targetDate: string;
    productId: string;
    quantity: number;
    nowUtc?: Date;
  }): Promise<{ ok: boolean; message: string }> {
    const nowUtc = params.nowUtc ?? new Date();
    const settings = await this.getSettings();
    const check = canModifyDeliveryDate(nowUtc, params.targetDate, settings);
    if (!check.allowed) {
      return { ok: false, message: check.reason! };
    }

    const productSnap = await this.db.collection('products').doc(params.productId).get();
    if (!productSnap.exists) throw new Error('Product not found.');
    const product = productSnap.data() as Product;
    if (!product.isActive) throw new Error('Product is inactive.');

    const overrideId = `${params.userId}_${params.targetDate}`;
    const ref = this.db.collection('dayOverrides').doc(overrideId);
    const snap = await ref.get();
    const existing = snap.exists ? (snap.data() as DayOverride) : null;

    const addons = [...(existing?.addons ?? [])];
    const idx = addons.findIndex((a) => a.productId === product.id);
    if (idx >= 0) {
      addons[idx].quantity += params.quantity;
    } else {
      addons.push({
        productId: product.id,
        productName: product.name,
        productUnit: product.unit,
        unitPrice: product.price,
        quantity: Math.max(1, params.quantity),
      });
    }

    await ref.set({
      id: overrideId,
      userId: params.userId,
      date: params.targetDate,
      isSkipped: false,
      addons,
      updatedAt: nowUtc.toISOString(),
    } satisfies DayOverride);

    await this.syncUserDeliveryForDate(params.userId, params.targetDate);
    return {
      ok: true,
      message: `Added ${params.quantity}x ${product.name} for ${params.targetDate}.`,
    };
  }

  async getTomorrowsDemand(targetDate?: string): Promise<{
    targetDate: string;
    isLocked: boolean;
    lines: DemandLine[];
  }> {
    const nowUtc = new Date();
    const settings = await this.getSettings();
    const ist = toIstParts(nowUtc);
    const dateStr = targetDate ?? addDaysToIstDateStr(ist.dateStr, 1);

    const earliest = getEarliestEffectiveDeliveryDate(nowUtc, settings);
    const isLocked = dateStr < earliest;

    const subsSnap = await this.db
      .collection('subscriptions')
      .where('status', '==', 'active')
      .get();
    const subscriptions = subsSnap.docs.map((d) => d.data() as Subscription);

    const overridesSnap = await this.db
      .collection('dayOverrides')
      .where('date', '==', dateStr)
      .get();
    const overridesByUserId: Record<string, DayOverride> = {};
    for (const doc of overridesSnap.docs) {
      const ov = doc.data() as DayOverride;
      overridesByUserId[ov.userId] = ov;
    }

    const lines = computeDemandForDate(subscriptions, overridesByUserId, dateStr);
    return { targetDate: dateStr, isLocked, lines };
  }

  async createRazorpayOrder(params: {
    userId: string;
    amountInr: number;
    offerId?: string;
  }): Promise<{
    orderId: string;
    amountPaise: number;
    currency: string;
    keyId: string;
    previewBonusInr: number;
    appliedOfferId: string | null;
  }> {
    const amountInr = Math.round(params.amountInr);
    if (amountInr < 50 || amountInr > 50000) {
      throw new Error('Recharge amount must be between ₹50 and ₹50,000.');
    }

    const userSnap = await this.db.collection('users').doc(params.userId).get();
    if (!userSnap.exists) throw new Error('User not found.');
    const user = userSnap.data() as UserProfile;

    const istDate = toIstParts(new Date()).dateStr;
    let previewBonusInr = 0;
    let appliedOfferId: string | null = null;

    if (params.offerId) {
      const offerSnap = await this.db.collection('offers').doc(params.offerId).get();
      if (offerSnap.exists) {
        const offer = offerSnap.data() as Offer;
        const evalRes = evaluateOfferForRecharge({
          offer,
          user,
          rechargeAmount: amountInr,
          istDate,
        });
        if (evalRes.eligible) {
          previewBonusInr = evalRes.bonusAmount;
          appliedOfferId = offer.id;
        }
      }
    }

    const amountPaise = amountInr * 100;
    let orderId = `order_test_${Date.now()}_${Math.floor(Math.random() * 1000)}`;

    // Call real Razorpay Test API when real test keys are configured
    if (
      this.razorpayConfig.keyId.startsWith('rzp_test_') &&
      !this.razorpayConfig.keyId.includes('your_key_id') &&
      this.razorpayConfig.keySecret &&
      !this.razorpayConfig.keySecret.includes('your_razorpay')
    ) {
      const Razorpay = require('razorpay');
      const rzp = new Razorpay({
        key_id: this.razorpayConfig.keyId,
        key_secret: this.razorpayConfig.keySecret,
      });
      const order = await rzp.orders.create({
        amount: amountPaise,
        currency: 'INR',
        receipt: `dd_${params.userId}_${Date.now()}`.slice(0, 40),
        notes: {
          userId: params.userId,
          offerId: appliedOfferId ?? '',
        },
      });
      orderId = order.id;
    }

    await this.db.collection('razorpayOrders').doc(orderId).set({
      orderId,
      userId: params.userId,
      amountInr,
      amountPaise,
      appliedOfferId,
      previewBonusInr,
      status: 'created',
      createdAt: new Date().toISOString(),
    });

    return {
      orderId,
      amountPaise,
      currency: 'INR',
      keyId: this.razorpayConfig.keyId,
      previewBonusInr,
      appliedOfferId,
    };
  }

  async verifyAndCreditRazorpayPayment(params: {
    userId: string;
    orderId: string;
    paymentId: string;
    signature: string;
    skipSignatureCheckForWebhook?: boolean;
  }): Promise<{
    ok: boolean;
    alreadyProcessed: boolean;
    creditedAmount: number;
    bonusCredited: number;
    newBalance: number;
  }> {
    const isDemoPlaceholder =
      !this.razorpayConfig.keySecret ||
      this.razorpayConfig.keySecret.includes('your_razorpay');

    if (!params.skipSignatureCheckForWebhook && !isDemoPlaceholder) {
      const expected = crypto
        .createHmac('sha256', this.razorpayConfig.keySecret)
        .update(`${params.orderId}|${params.paymentId}`)
        .digest('hex');
      if (expected !== params.signature) {
        throw new Error('Invalid Razorpay payment signature.');
      }
    }

    const nowUtc = new Date();
    const istDate = toIstParts(nowUtc).dateStr;
    const nowIso = nowUtc.toISOString();

    return this.db.runTransaction(async (tx) => {
      const orderRef = this.db.collection('razorpayOrders').doc(params.orderId);
      const orderSnap = await tx.get(orderRef);
      if (!orderSnap.exists) throw new Error('Razorpay order not found.');
      const orderData = orderSnap.data()!;

      const creditKey = `rzp_${params.paymentId}`;
      const txRef = this.db.collection('walletTransactions').doc(creditKey);
      const existingTxSnap = await tx.get(txRef);

      const userRef = this.db.collection('users').doc(params.userId);
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) throw new Error('User not found.');
      const user = userSnap.data() as UserProfile;

      if (existingTxSnap.exists) {
        return {
          ok: true,
          alreadyProcessed: true,
          creditedAmount: 0,
          bonusCredited: 0,
          newBalance: user.walletBalance,
        };
      }

      const amountInr = orderData.amountInr as number;
      const creditPlan = planWalletCredit({
        userId: params.userId,
        currentBalance: user.walletBalance,
        amount: amountInr,
        type: 'credit',
        title: 'Wallet Credit',
        description: `Razorpay Recharge (${params.paymentId})`,
        referenceId: params.paymentId,
        idempotencyKey: creditKey,
        nowIso,
        istDate,
      });

      let runningBalance = creditPlan.plan!.newBalance;
      tx.set(txRef, creditPlan.plan!.transaction);

      let bonusCredited = 0;
      const offerId = orderData.appliedOfferId as string | null;
      if (offerId) {
        const offerRef = this.db.collection('offers').doc(offerId);
        const offerSnap = await tx.get(offerRef);
        if (offerSnap.exists) {
          const offer = offerSnap.data() as Offer;
          const evalRes = evaluateOfferForRecharge({
            offer,
            user,
            rechargeAmount: amountInr,
            istDate,
          });
          if (evalRes.eligible && evalRes.bonusAmount > 0) {
            const offerKey = `offer_${offer.id}_${params.paymentId}`;
            const offerTxRef = this.db.collection('walletTransactions').doc(offerKey);
            const offerPlan = planWalletCredit({
              userId: params.userId,
              currentBalance: runningBalance,
              amount: evalRes.bonusAmount,
              type: 'offer',
              title: 'Offer Credit',
              description: offer.title,
              referenceId: offer.id,
              idempotencyKey: offerKey,
              nowIso,
              istDate,
            });
            runningBalance = offerPlan.plan!.newBalance;
            bonusCredited = evalRes.bonusAmount;
            tx.set(offerTxRef, offerPlan.plan!.transaction);

            const prevUsed = user.usedOfferCounts[offer.id] ?? 0;
            tx.update(offerRef, {
              usedCount: (offer.usedCount ?? 0) + 1,
              totalDiscountGiven: (offer.totalDiscountGiven ?? 0) + evalRes.discountAmount,
            });
            tx.update(userRef, {
              [`usedOfferCounts.${offer.id}`]: prevUsed + 1,
            });
          }
        }
      }

      tx.update(userRef, { walletBalance: runningBalance });
      tx.update(orderRef, {
        status: 'paid',
        paymentId: params.paymentId,
        paidAt: nowIso,
      });

      return {
        ok: true,
        alreadyProcessed: false,
        creditedAmount: amountInr,
        bonusCredited,
        newBalance: runningBalance,
      };
    });
  }

  async markDeliveryStop(params: {
    riderId: string;
    deliveryId: string;
    status: 'delivered' | 'not_delivered';
    notDeliveredReason?: NotDeliveredReason;
    proofPhotoUrl?: string | null;
    proofLat?: number | null;
    proofLng?: number | null;
    bottlesCollected?: number;
    codCollected?: number;
    actionId: string;
    offlineCapturedAtIso?: string;
    nowUtc?: Date;
  }): Promise<{
    ok: boolean;
    status: 'processed' | 'duplicate' | 'rejected';
    reason?: string;
    acceptedViaOfflineGrace?: boolean;
  }> {
    const serverNowUtc = params.nowUtc ?? new Date();
    const settings = await this.getSettings();
    const ist = toIstParts(serverNowUtc);

    return this.db.runTransaction(async (tx) => {
      const deliveryRef = this.db.collection('deliveries').doc(params.deliveryId);
      const deliverySnap = await tx.get(deliveryRef);
      if (!deliverySnap.exists) {
        return { ok: false, status: 'rejected', reason: 'Delivery stop not found.' };
      }
      const delivery = deliverySnap.data() as DeliveryStop;

      // Idempotency guard: never double-charge or double-process same actionId / completed stop
      if (
        delivery.syncedActionId === params.actionId ||
        delivery.status === 'delivered' ||
        delivery.status === 'not_delivered'
      ) {
        return { ok: true, status: 'duplicate' };
      }

      if (delivery.riderId !== params.riderId) {
        return { ok: false, status: 'rejected', reason: 'Stop is not assigned to this rider.' };
      }

      const hasProof = Boolean(
        params.proofPhotoUrl ||
          (params.proofLat !== undefined &&
            params.proofLat !== null &&
            params.proofLng !== undefined &&
            params.proofLng !== null)
      );

      const lockoutCheck = validateRiderDeliveryAction({
        serverNowUtc,
        deliveryDateStr: delivery.deliveryDate,
        offlineCapturedAtIso: params.offlineCapturedAtIso,
        hasProof,
        settings,
      });

      if (!lockoutCheck.allowed) {
        return { ok: false, status: 'rejected', reason: lockoutCheck.reason };
      }

      const userRef = this.db.collection('users').doc(delivery.userId);
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        return { ok: false, status: 'rejected', reason: 'Customer account not found.' };
      }
      const user = userSnap.data() as UserProfile;

      if (params.status === 'not_delivered') {
        const reason = params.notDeliveredReason ?? 'customer_unavailable';
        const shouldResetStreak = reason !== 'missed_delivery_window';

        tx.update(deliveryRef, {
          status: 'not_delivered',
          notDeliveredReason: reason,
          syncedActionId: params.actionId,
          walletDebited: false,
          updatedAt: serverNowUtc.toISOString(),
        });

        if (shouldResetStreak) {
          tx.update(userRef, { streakCount: 0 });
        }

        const notifRef = this.db.collection('notifications').doc();
        tx.set(notifRef, {
          id: notifRef.id,
          userId: user.uid,
          title: 'Delivery Missed Today',
          body: `Your morning order could not be delivered (${reason.replace(/_/g, ' ')}). Your wallet was not charged.`,
          createdAt: serverNowUtc.toISOString(),
          read: false,
        });

        return {
          ok: true,
          status: 'processed',
          acceptedViaOfflineGrace: lockoutCheck.acceptedViaOfflineGrace,
        };
      }

      // Status === 'delivered': check proof requirement, new-sub offer, wallet debit, streak & milestones
      if (!hasProof) {
        return {
          ok: false,
          status: 'rejected',
          reason: 'Delivery proof (photo or GPS + timestamp) is required.',
        };
      }

      // Check new-subscriber discount offer server-side
      let chargeAmount = delivery.totalAmount;
      let appliedNewSubOffer: Offer | null = null;
      let totalOfferDiscount = 0;

      const activeOffersSnap = await tx.get(
        this.db
          .collection('offers')
          .where('isActive', '==', true)
          .where('type', '==', 'new_sub_discount')
      );

      if (!activeOffersSnap.empty && delivery.items.length > 0) {
        const deliveredHistorySnap = await tx.get(
          this.db
            .collection('deliveries')
            .where('userId', '==', user.uid)
            .where('status', '==', 'delivered')
        );
        const deliveredCount = deliveredHistorySnap.size;
        const candidateOffer = activeOffersSnap.docs[0].data() as Offer;
        const firstMilkItem = delivery.items.find((i) => !i.isAddon);
        if (firstMilkItem) {
          const evalNewSub = evaluateNewSubscriberOfferForDelivery({
            offer: candidateOffer,
            user,
            deliveredOrderCount: deliveredCount,
            baseItemPrice: firstMilkItem.unitPrice,
            istDate: ist.dateStr,
          });
          if (evalNewSub.eligible) {
            totalOfferDiscount = evalNewSub.discountGiven;
            chargeAmount = Math.max(0, chargeAmount - totalOfferDiscount);
            appliedNewSubOffer = candidateOffer;
          }
        }
      }

      const debitIdempotencyKey = `delivery_${delivery.id}`;
      const debitTxRef = this.db
        .collection('walletTransactions')
        .doc(debitIdempotencyKey);
      const existingDebit = await tx.get(debitTxRef);

      let runningBalance = user.walletBalance;
      let walletDebited = false;
      const codCollected = params.codCollected ?? 0;

      if (!existingDebit.exists && chargeAmount > 0 && codCollected < chargeAmount) {
        const debitPlan = planWalletDebit({
          userId: user.uid,
          currentBalance: runningBalance,
          amount: chargeAmount,
          title: 'Milk Purchase',
          description: delivery.items.map((i) => `${i.productName} x${i.quantity}`).join(', '),
          referenceId: delivery.id,
          idempotencyKey: debitIdempotencyKey,
          nowIso: serverNowUtc.toISOString(),
          istDate: ist.dateStr,
          allowNegative: false,
        });

        if (debitPlan.ok && debitPlan.plan) {
          runningBalance = debitPlan.plan.newBalance;
          walletDebited = true;
          tx.set(debitTxRef, debitPlan.plan.transaction);
        } else {
          // Failed payment resets streak; notify consumer
          tx.update(deliveryRef, {
            status: 'delivered',
            proofPhotoUrl: params.proofPhotoUrl ?? null,
            proofLat: params.proofLat ?? null,
            proofLng: params.proofLng ?? null,
            proofTimestampIst: `${ist.dateStr} ${String(ist.hour).padStart(2, '0')}:${String(ist.minute).padStart(2, '0')} IST`,
            bottlesCollected: params.bottlesCollected ?? 0,
            codCollected,
            syncedActionId: params.actionId,
            walletDebited: false,
            updatedAt: serverNowUtc.toISOString(),
          });
          tx.update(userRef, { streakCount: 0 });
          const notifRef = this.db.collection('notifications').doc();
          tx.set(notifRef, {
            id: notifRef.id,
            userId: user.uid,
            title: 'Wallet Payment Failed',
            body: 'Your order was delivered, but wallet balance was insufficient. Please recharge to keep your streak.',
            createdAt: serverNowUtc.toISOString(),
            read: false,
          });
          return {
            ok: true,
            status: 'processed',
            acceptedViaOfflineGrace: lockoutCheck.acceptedViaOfflineGrace,
          };
        }
      } else if (codCollected >= chargeAmount) {
        walletDebited = false;
      }

      // Streak & milestone rewards
      const newStreak = (user.streakCount ?? 0) + 1;
      const longestStreak = Math.max(user.longestStreak ?? 0, newStreak);
      const earnedBadges = [...(user.earnedBadges ?? [])];
      const newMilestones = computeNewMilestonesForStreak({
        newStreakCount: newStreak,
        earnedBadges,
      });

      for (const milestone of newMilestones) {
        earnedBadges.push(milestone.badgeId);
        const rewardKey = `milestone_${user.uid}_${milestone.badgeId}`;
        const rewardTxRef = this.db.collection('walletTransactions').doc(rewardKey);
        const rewardPlan = planWalletCredit({
          userId: user.uid,
          currentBalance: runningBalance,
          amount: milestone.walletCredit,
          type: 'offer',
          title: 'Milestone Reward',
          description: milestone.title,
          referenceId: milestone.badgeId,
          idempotencyKey: rewardKey,
          nowIso: serverNowUtc.toISOString(),
          istDate: ist.dateStr,
        });
        if (rewardPlan.ok && rewardPlan.plan) {
          runningBalance = rewardPlan.plan.newBalance;
          tx.set(rewardTxRef, rewardPlan.plan.transaction);
        }
      }

      if (appliedNewSubOffer && totalOfferDiscount > 0) {
        const offerRef = this.db.collection('offers').doc(appliedNewSubOffer.id);
        tx.update(offerRef, {
          usedCount: (appliedNewSubOffer.usedCount ?? 0) + 1,
          totalDiscountGiven:
            (appliedNewSubOffer.totalDiscountGiven ?? 0) + totalOfferDiscount,
        });
        tx.update(userRef, {
          [`usedOfferCounts.${appliedNewSubOffer.id}`]:
            (user.usedOfferCounts[appliedNewSubOffer.id] ?? 0) + 1,
        });
      }

      const milkUnits = delivery.items
        .filter((i) => i.productName.toLowerCase().includes('milk'))
        .reduce((acc, i) => acc + i.quantity, 0);
      const newBottlesDue = Math.max(
        0,
        (user.bottlesDueForReturn ?? 0) + milkUnits - (params.bottlesCollected ?? 0)
      );

      tx.update(userRef, {
        walletBalance: runningBalance,
        streakCount: newStreak,
        longestStreak,
        earnedBadges,
        bottlesDueForReturn: newBottlesDue,
      });

      tx.update(deliveryRef, {
        status: 'delivered',
        totalAmount: chargeAmount,
        proofPhotoUrl: params.proofPhotoUrl ?? null,
        proofLat: params.proofLat ?? null,
        proofLng: params.proofLng ?? null,
        proofTimestampIst: `${ist.dateStr} ${String(ist.hour).padStart(2, '0')}:${String(ist.minute).padStart(2, '0')} IST`,
        bottlesCollected: params.bottlesCollected ?? 0,
        codCollected,
        syncedActionId: params.actionId,
        walletDebited,
        updatedAt: serverNowUtc.toISOString(),
      });

      const notifRef = this.db.collection('notifications').doc();
      tx.set(notifRef, {
        id: notifRef.id,
        userId: user.uid,
        title: 'Fresh Milk Delivered! 🥛',
        body: `Delivered ${delivery.items.map((i) => `${i.productName} x${i.quantity}`).join(', ')}. Streak: ${newStreak} days!`,
        createdAt: serverNowUtc.toISOString(),
        read: false,
      });

      return {
        ok: true,
        status: 'processed',
        acceptedViaOfflineGrace: lockoutCheck.acceptedViaOfflineGrace,
      };
    });
  }

  async runLockoutSweep(dateStr?: string): Promise<{ lockedCount: number }> {
    const nowUtc = new Date();
    const targetDate = dateStr ?? toIstParts(nowUtc).dateStr;
    const pendingSnap = await this.db
      .collection('deliveries')
      .where('deliveryDate', '==', targetDate)
      .where('status', '==', 'pending')
      .get();

    const batch = this.db.batch();
    for (const doc of pendingSnap.docs) {
      const delivery = doc.data() as DeliveryStop;
      batch.update(doc.ref, {
        status: 'not_delivered',
        notDeliveredReason: 'missed_delivery_window',
        walletDebited: false,
        updatedAt: nowUtc.toISOString(),
      });
      const notifRef = this.db.collection('notifications').doc();
      batch.set(notifRef, {
        id: notifRef.id,
        userId: delivery.userId,
        title: 'Missed Delivery Window',
        body: 'Today’s 7:00 AM IST delivery window closed. Your wallet was not charged.',
        createdAt: nowUtc.toISOString(),
        read: false,
      });
    }
    await batch.commit();
    return { lockedCount: pendingSnap.size };
  }

  async manualWalletAdjustment(params: {
    userId: string;
    amount: number;
    type: 'credit' | 'debit';
    reason: string;
    adminUid: string;
  }): Promise<{ newBalance: number }> {
    if (!params.reason.trim()) {
      throw new Error('Reason is required for manual wallet adjustment.');
    }
    const nowUtc = new Date();
    const istDate = toIstParts(nowUtc).dateStr;
    const idempotencyKey = `admin_adj_${params.userId}_${Date.now()}`;

    return this.db.runTransaction(async (tx) => {
      const userRef = this.db.collection('users').doc(params.userId);
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) throw new Error('Customer not found.');
      const user = userSnap.data() as UserProfile;

      const planResult =
        params.type === 'credit'
          ? planWalletCredit({
              userId: params.userId,
              currentBalance: user.walletBalance,
              amount: params.amount,
              type: 'credit',
              title: 'Admin Wallet Credit',
              description: params.reason,
              referenceId: params.adminUid,
              idempotencyKey,
              nowIso: nowUtc.toISOString(),
              istDate,
            })
          : planWalletDebit({
              userId: params.userId,
              currentBalance: user.walletBalance,
              amount: params.amount,
              title: 'Admin Wallet Debit',
              description: params.reason,
              referenceId: params.adminUid,
              idempotencyKey,
              nowIso: nowUtc.toISOString(),
              istDate,
              allowNegative: true,
            });

      if (!planResult.ok || !planResult.plan) {
        throw new Error(planResult.error ?? 'Failed wallet adjustment.');
      }

      tx.update(userRef, { walletBalance: planResult.plan.newBalance });
      tx.set(
        this.db.collection('walletTransactions').doc(idempotencyKey),
        planResult.plan.transaction
      );

      return { newBalance: planResult.plan.newBalance };
    });
  }

  async resolveComplaint(params: {
    complaintId: string;
    action: 'resolve' | 'refund';
    refundAmount?: number;
    adminNote: string;
  }): Promise<{ ok: boolean }> {
    const nowUtc = new Date();
    const istDate = toIstParts(nowUtc).dateStr;

    return this.db.runTransaction(async (tx) => {
      const compRef = this.db.collection('complaints').doc(params.complaintId);
      const compSnap = await tx.get(compRef);
      if (!compSnap.exists) throw new Error('Complaint not found.');
      const comp = compSnap.data()!;

      if (params.action === 'refund' && (params.refundAmount ?? 0) > 0) {
        const refundKey = `complaint_refund_${params.complaintId}`;
        const existingTx = await tx.get(
          this.db.collection('walletTransactions').doc(refundKey)
        );
        if (!existingTx.exists) {
          const userRef = this.db.collection('users').doc(comp.userId);
          const userSnap = await tx.get(userRef);
          if (userSnap.exists) {
            const user = userSnap.data() as UserProfile;
            const plan = planWalletCredit({
              userId: user.uid,
              currentBalance: user.walletBalance,
              amount: params.refundAmount!,
              type: 'refund',
              title: 'Complaint Refund',
              description: params.adminNote || `Refund for ${comp.category}`,
              referenceId: params.complaintId,
              idempotencyKey: refundKey,
              nowIso: nowUtc.toISOString(),
              istDate,
            });
            if (plan.ok && plan.plan) {
              tx.update(userRef, { walletBalance: plan.plan.newBalance });
              tx.set(
                this.db.collection('walletTransactions').doc(refundKey),
                plan.plan.transaction
              );
            }
          }
        }
      }

      tx.update(compRef, {
        status: params.action === 'refund' ? 'refunded' : 'resolved',
        refundAmount: params.refundAmount ?? 0,
        adminNote: params.adminNote,
        resolvedAt: nowUtc.toISOString(),
      });

      return { ok: true };
    });
  }
}
