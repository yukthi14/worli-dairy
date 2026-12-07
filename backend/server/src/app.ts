import * as crypto from 'crypto';
import cors from 'cors';
import express, { Request, Response, NextFunction } from 'express';
import * as admin from 'firebase-admin';
import { DairyService } from '../../shared/dairyService';
import { AppSettings, UserProfile } from '../../shared/types';

if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();
const service = new DairyService(db, {
  keyId: process.env.RAZORPAY_KEY_ID ?? 'rzp_test_demo_key',
  keySecret: process.env.RAZORPAY_KEY_SECRET ?? '',
  webhookSecret: process.env.RAZORPAY_WEBHOOK_SECRET ?? '',
});

export const app = express();
app.use(cors({ origin: true }));
app.use(express.json());

interface AuthedRequest extends Request {
  authUser?: { uid: string; role: string };
}

async function requireAuth(
  req: AuthedRequest,
  res: Response,
  next: NextFunction
): Promise<void> {
  const header = req.headers.authorization;
  if (!header?.startsWith('Bearer ')) {
    res.status(401).json({ error: 'Missing Authorization bearer token.' });
    return;
  }
  const token = header.slice('Bearer '.length);
  try {
    const decoded = await admin.auth().verifyIdToken(token);
    const userSnap = await db.collection('users').doc(decoded.uid).get();
    const role = userSnap.exists
      ? ((userSnap.data() as UserProfile).role ?? 'consumer')
      : (decoded.role as string) ?? 'consumer';
    req.authUser = { uid: decoded.uid, role };
    next();
  } catch (err) {
    res.status(401).json({ error: 'Invalid auth token.' });
  }
}

app.get('/health', (_req, res) => {
  res.json({ ok: true, service: 'dairydelight-backend', timezone: 'Asia/Kolkata' });
});

/**
 * Fixed Mock OTP login -> mints a real Firebase Custom Token with role claims
 * so Firestore security rules and backend routes work seamlessly.
 */
app.post('/auth/verify-otp', async (req, res) => {
  try {
    const { phone, otp, name } = req.body as {
      phone: string;
      otp: string;
      name?: string;
    };
    if (!phone || otp !== '123456') {
      res.status(400).json({ error: 'Invalid phone or OTP. Use fixed test OTP 123456.' });
      return;
    }

    const normalizedPhone = phone.startsWith('+') ? phone : `+91${phone.replace(/\D/g, '').slice(-10)}`;
    const existingSnap = await db
      .collection('users')
      .where('phone', '==', normalizedPhone)
      .limit(1)
      .get();

    let user: UserProfile;
    if (!existingSnap.empty) {
      user = existingSnap.docs[0].data() as UserProfile;
    } else {
      const uid = `user_${normalizedPhone.replace(/\D/g, '')}`;
      user = {
        uid,
        name: name?.trim() || 'New Customer',
        phone: normalizedPhone,
        role: 'consumer',
        address: 'HSR Layout, Bengaluru',
        neighborhood: 'HSR Layout',
        lat: 12.9121,
        lng: 77.6446,
        deliveryInstructions: 'Leave at the door',
        walletBalance: 0,
        streakCount: 0,
        longestStreak: 0,
        earnedBadges: [],
        bottlesDueForReturn: 0,
        assignedRiderId: 'rider_1',
        stopOrder: 25,
        usedOfferCounts: {},
        referralCode: `DAIRY${uid.slice(-4)}`,
        createdAt: new Date().toISOString(),
      };
      await db.collection('users').doc(uid).set(user);
    }

    try {
      await admin.auth().getUser(user.uid);
    } catch {
      await admin.auth().createUser({
        uid: user.uid,
        phoneNumber: normalizedPhone,
        displayName: user.name,
      });
    }

    await admin.auth().setCustomUserClaims(user.uid, { role: user.role });
    const customToken = await admin.auth().createCustomToken(user.uid, { role: user.role });

    res.json({ customToken, user });
  } catch (err: any) {
    res.status(500).json({ error: err.message });
  }
});

// Consumer endpoints
app.post('/subscriptions/upsert', requireAuth, async (req: AuthedRequest, res) => {
  try {
    const result = await service.upsertSubscription({
      ...req.body,
      userId: req.authUser!.uid,
    });
    res.json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/deliveries/skip', requireAuth, async (req: AuthedRequest, res) => {
  try {
    const result = await service.setSkipForDate({
      userId: req.authUser!.uid,
      targetDate: req.body.targetDate,
      isSkipped: Boolean(req.body.isSkipped),
    });
    res.status(result.ok ? 200 : 400).json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/deliveries/addon', requireAuth, async (req: AuthedRequest, res) => {
  try {
    const result = await service.addOneTimeAddon({
      userId: req.authUser!.uid,
      targetDate: req.body.targetDate,
      productId: req.body.productId,
      quantity: Number(req.body.quantity ?? 1),
    });
    res.status(result.ok ? 200 : 400).json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

// Razorpay wallet recharge
app.post('/wallet/razorpay/create-order', requireAuth, async (req: AuthedRequest, res) => {
  try {
    const result = await service.createRazorpayOrder({
      userId: req.authUser!.uid,
      amountInr: Number(req.body.amountInr),
      offerId: req.body.offerId,
    });
    res.json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/wallet/razorpay/verify', requireAuth, async (req: AuthedRequest, res) => {
  try {
    const result = await service.verifyAndCreditRazorpayPayment({
      userId: req.authUser!.uid,
      orderId: req.body.orderId,
      paymentId: req.body.paymentId,
      signature: req.body.signature,
    });
    res.json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/wallet/razorpay/webhook', async (req, res) => {
  try {
    const webhookSecret = process.env.RAZORPAY_WEBHOOK_SECRET ?? '';
    const signature = req.headers['x-razorpay-signature'] as string | undefined;
    if (webhookSecret && signature) {
      const expected = crypto
        .createHmac('sha256', webhookSecret)
        .update(JSON.stringify(req.body))
        .digest('hex');
      if (expected !== signature) {
        res.status(400).json({ error: 'Invalid webhook signature.' });
        return;
      }
    }

    const event = req.body;
    if (event.event === 'payment.captured') {
      const payment = event.payload.payment.entity;
      const orderSnap = await db.collection('razorpayOrders').doc(payment.order_id).get();
      if (orderSnap.exists) {
        const order = orderSnap.data()!;
        await service.verifyAndCreditRazorpayPayment({
          userId: order.userId,
          orderId: payment.order_id,
          paymentId: payment.id,
          signature: 'webhook',
          skipSignatureCheckForWebhook: true,
        });
      }
    }
    res.json({ received: true });
  } catch (err: any) {
    res.status(500).json({ error: err.message });
  }
});

// Rider endpoints
app.post('/rider/deliveries/mark', requireAuth, async (req: AuthedRequest, res) => {
  try {
    if (req.authUser!.role !== 'rider' && req.authUser!.role !== 'admin') {
      res.status(403).json({ error: 'Rider access required.' });
      return;
    }
    const result = await service.markDeliveryStop({
      ...req.body,
      riderId: req.authUser!.uid,
    });
    res.status(result.ok ? 200 : 400).json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/rider/deliveries/sync-batch', requireAuth, async (req: AuthedRequest, res) => {
  try {
    if (req.authUser!.role !== 'rider' && req.authUser!.role !== 'admin') {
      res.status(403).json({ error: 'Rider access required.' });
      return;
    }
    const actions = (req.body.actions ?? []) as any[];
    const results = [];
    for (const act of actions) {
      const r = await service.markDeliveryStop({
        ...act,
        riderId: req.authUser!.uid,
      });
      results.push({ actionId: act.actionId, ...r });
    }
    res.json({ results });
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

// Admin endpoints
app.get('/admin/demand', requireAuth, async (req: AuthedRequest, res) => {
  try {
    if (req.authUser!.role !== 'admin') {
      res.status(403).json({ error: 'Admin access required.' });
      return;
    }
    const targetDate = req.query.date as string | undefined;
    const demand = await service.getTomorrowsDemand(targetDate);
    res.json(demand);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/admin/wallet-adjustment', requireAuth, async (req: AuthedRequest, res) => {
  try {
    if (req.authUser!.role !== 'admin') {
      res.status(403).json({ error: 'Admin access required.' });
      return;
    }
    const result = await service.manualWalletAdjustment({
      userId: req.body.userId,
      amount: Number(req.body.amount),
      type: req.body.type,
      reason: req.body.reason,
      adminUid: req.authUser!.uid,
    });
    res.json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/admin/complaints/resolve', requireAuth, async (req: AuthedRequest, res) => {
  try {
    if (req.authUser!.role !== 'admin') {
      res.status(403).json({ error: 'Admin access required.' });
      return;
    }
    const result = await service.resolveComplaint(req.body);
    res.json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/admin/settings', requireAuth, async (req: AuthedRequest, res) => {
  try {
    if (req.authUser!.role !== 'admin') {
      res.status(403).json({ error: 'Admin access required.' });
      return;
    }
    const settings: Partial<AppSettings> = req.body;
    await db.collection('settings').doc('app').set(settings, { merge: true });
    res.json({ ok: true });
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/admin/lockout-sweep', requireAuth, async (req: AuthedRequest, res) => {
  try {
    if (req.authUser!.role !== 'admin') {
      res.status(403).json({ error: 'Admin access required.' });
      return;
    }
    const result = await service.runLockoutSweep(req.body.date);
    res.json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});
