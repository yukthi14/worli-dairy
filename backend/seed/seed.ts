import 'dotenv/config';
import * as admin from 'firebase-admin';
import { addDaysToIstDateStr, toIstParts } from '../shared/istTime';
import {
  AppSettings,
  Complaint,
  DeliveryStop,
  Offer,
  Product,
  Subscription,
  UserProfile,
  WalletTransaction,
} from '../shared/types';

if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

const PRODUCTS: Product[] = [
  {
    id: 'prod_cow_milk',
    name: 'Cow Milk',
    unit: '500 ml',
    price: 60,
    category: 'milk',
    isActive: true,
  },
  {
    id: 'prod_buffalo_milk',
    name: 'Buffalo Milk',
    unit: '500 ml',
    price: 70,
    category: 'milk',
    isActive: true,
  },
  {
    id: 'prod_curd',
    name: 'Fresh Curd',
    unit: '200 g',
    price: 30,
    category: 'curd',
    isActive: true,
  },
  {
    id: 'prod_paneer',
    name: 'Malai Paneer',
    unit: '200 g',
    price: 95,
    category: 'paneer',
    isActive: true,
  },
  {
    id: 'prod_ghee',
    name: 'A2 Cultured Ghee',
    unit: '250 ml',
    price: 340,
    category: 'ghee',
    isActive: true,
  },
  {
    id: 'prod_butter',
    name: 'Farm Butter',
    unit: '100 g',
    price: 65,
    category: 'butter',
    isActive: true,
  },
];

const OFFERS: Offer[] = [
  {
    id: 'off_2000_bonus',
    title: '₹100 Bonus Credit on ₹2000 Recharge',
    description: 'Get ₹100 extra wallet credit when you recharge ₹2,000 or more.',
    type: 'bonus_credit',
    value: 100,
    minRechargeAmount: 2000,
    eligibility: 'all',
    startDate: '2026-01-01',
    endDate: '2027-12-31',
    usageLimitPerCustomer: 3,
    isActive: true,
    usedCount: 12,
    totalDiscountGiven: 1200,
  },
  {
    id: 'off_1rs_new_sub',
    title: 'First 7 Days Milk at ₹1',
    description: 'New subscribers enjoy Cow Milk 500 ml at ₹1/day for their first 7 deliveries.',
    type: 'new_sub_discount',
    value: 1,
    eligibility: 'new_subscribers',
    startDate: '2026-01-01',
    endDate: '2027-12-31',
    usageLimitPerCustomer: 7,
    isActive: true,
    usedCount: 28,
    totalDiscountGiven: 1652,
  },
  {
    id: 'off_30day_2free',
    title: '2 Free Days on 30-Day Prepaid Plan',
    description: 'Recharge ₹1,800+ and receive ₹120 (2 days of Cow Milk) bonus credit.',
    type: 'free_days',
    value: 2,
    minRechargeAmount: 1800,
    eligibility: 'prepaid_30_day',
    startDate: '2026-01-01',
    endDate: '2027-12-31',
    usageLimitPerCustomer: 2,
    isActive: true,
    usedCount: 5,
    totalDiscountGiven: 600,
  },
];

const BENGALURU_AREAS = [
  { neighborhood: 'JP Nagar', addressPrefix: '5th Cross, JP Nagar Phase 2', lat: 12.9063, lng: 77.5857 },
  { neighborhood: 'Koramangala', addressPrefix: '8th Main, Koramangala 4th Block', lat: 12.9352, lng: 77.6245 },
  { neighborhood: 'HSR Layout', addressPrefix: '12th Cross, HSR Layout Sector 2', lat: 12.9121, lng: 77.6446 },
  { neighborhood: 'Jayanagar', addressPrefix: '4th Block, Jayanagar', lat: 12.9299, lng: 77.5838 },
  { neighborhood: 'Indiranagar', addressPrefix: '100 Feet Rd, Indiranagar', lat: 12.9784, lng: 77.6408 },
];

export async function runSeed(): Promise<void> {
  const nowUtc = new Date();
  const todayIst = toIstParts(nowUtc).dateStr;
  const tomorrowIst = addDaysToIstDateStr(todayIst, 1);

  const settings: AppSettings = {
    cutoffHourIst: 20,
    cutoffMinuteIst: 0,
    lockoutHourIst: 7,
    lockoutMinuteIst: 0,
    offlineGraceMinutes: 30,
  };
  await db.collection('settings').doc('app').set(settings);

  const batch = db.batch();

  for (const prod of PRODUCTS) {
    batch.set(db.collection('products').doc(prod.id), prod);
  }
  for (const offer of OFFERS) {
    batch.set(db.collection('offers').doc(offer.id), offer);
  }

  // Riders & Admin
  const adminUser: UserProfile = {
    uid: 'admin_1',
    name: 'Operations Admin',
    phone: '+919900000001',
    email: 'admin@dairydelight.app',
    role: 'admin',
    walletBalance: 0,
    streakCount: 0,
    longestStreak: 0,
    earnedBadges: [],
    bottlesDueForReturn: 0,
    usedOfferCounts: {},
    createdAt: nowUtc.toISOString(),
  };

  const riders: UserProfile[] = [
    {
      uid: 'rider_1',
      name: 'Ramesh Kumar',
      phone: '+919900000002',
      email: 'rider1@dairydelight.app',
      role: 'rider',
      neighborhood: 'JP Nagar & Koramangala',
      walletBalance: 0,
      streakCount: 14,
      longestStreak: 21,
      earnedBadges: [],
      bottlesDueForReturn: 0,
      usedOfferCounts: {},
      createdAt: nowUtc.toISOString(),
    },
    {
      uid: 'rider_2',
      name: 'Suresh Gowda',
      phone: '+919900000003',
      email: 'rider2@dairydelight.app',
      role: 'rider',
      neighborhood: 'HSR & Indiranagar',
      walletBalance: 0,
      streakCount: 9,
      longestStreak: 15,
      earnedBadges: [],
      bottlesDueForReturn: 0,
      usedOfferCounts: {},
      createdAt: nowUtc.toISOString(),
    },
  ];

  batch.set(db.collection('users').doc(adminUser.uid), adminUser);
  for (const r of riders) {
    batch.set(db.collection('users').doc(r.uid), r);
  }

  // 20 Consumers: cust_1 (Active test account), cust_2 (New test account), cust_3..cust_20
  const customerNames = [
    'Yukthi Achar',
    'Ananya Rao',
    'Karthik Hegde',
    'Meera Nair',
    'Rohan Kulkarni',
    'Divya Shetty',
    'Vikram Joshi',
    'Priya Menon',
    'Siddharth Verma',
    'Neha Deshmukh',
    'Arjun Reddy',
    'Kavya Bhat',
    'Nikhil Pai',
    'Sneha Kamath',
    'Aditya Iyer',
    'Pooja Sharma',
    'Rahul Murthy',
    'Asha Krishnan',
    'Varun Shenoy',
    'Lakshmi Prasad',
  ];

  for (let i = 0; i < 20; i++) {
    const idx = i + 1;
    const uid = `cust_${idx}`;
    const isNewAccount = idx === 2;
    const isPrimaryTest = idx === 1;
    const area = BENGALURU_AREAS[i % BENGALURU_AREAS.length];
    const riderId = i < 10 ? 'rider_1' : 'rider_2';
    const stopOrder = i < 10 ? i + 1 : i - 9;

    const user: UserProfile = {
      uid,
      name: customerNames[i],
      phone: `+9198000000${String(idx).padStart(2, '0')}`,
      role: 'consumer',
      address: `#${120 + idx * 7}, ${area.addressPrefix}, Bengaluru`,
      neighborhood: area.neighborhood,
      lat: area.lat + i * 0.001,
      lng: area.lng + i * 0.001,
      deliveryInstructions:
        i % 3 === 0 ? 'Leave at the door' : i % 3 === 1 ? 'Hang the bag on the gate' : 'Ring the bell',
      walletBalance: isNewAccount ? 0 : isPrimaryTest ? 420 : 300 + idx * 45,
      streakCount: isNewAccount ? 0 : isPrimaryTest ? 30 : (idx % 12) + 3,
      longestStreak: isNewAccount ? 0 : isPrimaryTest ? 30 : 18,
      earnedBadges: isNewAccount ? [] : isPrimaryTest ? ['streak_7', 'streak_30'] : ['streak_7'],
      bottlesDueForReturn: isNewAccount ? 0 : (idx % 3) + 1,
      assignedRiderId: riderId,
      stopOrder,
      usedOfferCounts: isPrimaryTest ? { off_2000_bonus: 1 } : {},
      referralCode: `DAIRY${idx}0`,
      createdAt: nowUtc.toISOString(),
    };
    batch.set(db.collection('users').doc(uid), user);

    if (!isNewAccount) {
      const primaryProduct = PRODUCTS[i % 2]; // Cow Milk or Buffalo Milk
      const sub: Subscription = {
        id: `sub_${uid}_${primaryProduct.id}`,
        userId: uid,
        productId: primaryProduct.id,
        productName: primaryProduct.name,
        productUnit: primaryProduct.unit,
        unitPrice: primaryProduct.price,
        quantity: i % 4 === 0 ? 2 : 1,
        frequency: i % 5 === 0 ? 'alternate' : 'daily',
        weekdays: [1, 2, 3, 4, 5, 6, 7],
        startDate: addDaysToIstDateStr(todayIst, -30),
        effectiveFromDate: addDaysToIstDateStr(todayIst, -30),
        status: 'active',
        deliveryInstructions: user.deliveryInstructions!,
        updatedAt: nowUtc.toISOString(),
      };
      batch.set(db.collection('subscriptions').doc(sub.id), sub);

      // 7 days of delivery history (-7 to -1) + today (pending) + tomorrow (pending)
      for (let offset = -7; offset <= 1; offset++) {
        const dStr = addDaysToIstDateStr(todayIst, offset);
        const delId = `${uid}_${dStr}`;
        const status =
          offset >= 0
            ? 'pending'
            : offset === -3 && idx % 3 === 0
            ? 'skipped'
            : offset === -2 && idx % 7 === 0
            ? 'not_delivered'
            : 'delivered';

        const stop: DeliveryStop = {
          id: delId,
          userId: uid,
          customerName: user.name,
          customerPhone: user.phone,
          address: user.address!,
          neighborhood: user.neighborhood!,
          lat: user.lat!,
          lng: user.lng!,
          riderId,
          stopOrder,
          deliveryDate: dStr,
          items:
            status === 'skipped'
              ? []
              : [
                  {
                    productId: primaryProduct.id,
                    productName: primaryProduct.name,
                    productUnit: primaryProduct.unit,
                    unitPrice: primaryProduct.price,
                    quantity: sub.quantity,
                  },
                ],
          totalAmount: status === 'skipped' ? 0 : primaryProduct.price * sub.quantity,
          deliveryInstructions: user.deliveryInstructions!,
          status,
          notDeliveredReason: status === 'not_delivered' ? 'gate_locked' : null,
          proofTimestampIst: status === 'delivered' ? `${dStr} 06:15 IST` : null,
          proofLat: status === 'delivered' ? user.lat! : null,
          proofLng: status === 'delivered' ? user.lng! : null,
          walletDebited: status === 'delivered',
          updatedAt: nowUtc.toISOString(),
        };
        batch.set(db.collection('deliveries').doc(delId), stop);

        if (status === 'delivered' && isPrimaryTest) {
          const tx: WalletTransaction = {
            id: `delivery_${delId}`,
            userId: uid,
            type: 'debit',
            amount: stop.totalAmount,
            title: 'Milk Purchase',
            description: `${primaryProduct.name} x${sub.quantity}`,
            referenceId: delId,
            idempotencyKey: `delivery_${delId}`,
            createdAt: new Date(nowUtc.getTime() + offset * 86400000).toISOString(),
            istDate: dStr,
          };
          batch.set(db.collection('walletTransactions').doc(tx.id), tx);
        }
      }

      if (isPrimaryTest) {
        const creditTx: WalletTransaction = {
          id: 'seed_credit_cust_1',
          userId: uid,
          type: 'credit',
          amount: 500,
          title: 'Wallet Credit',
          description: 'Razorpay UPI Recharge',
          referenceId: 'pay_seed_001',
          idempotencyKey: 'seed_credit_cust_1',
          createdAt: new Date(nowUtc.getTime() - 2 * 86400000).toISOString(),
          istDate: addDaysToIstDateStr(todayIst, -2),
        };
        const offerTx: WalletTransaction = {
          id: 'seed_offer_cust_1',
          userId: uid,
          type: 'offer',
          amount: 100,
          title: 'Offer Credit',
          description: '₹100 Bonus Credit on ₹2000 Recharge',
          referenceId: 'off_2000_bonus',
          idempotencyKey: 'seed_offer_cust_1',
          createdAt: new Date(nowUtc.getTime() - 6 * 86400000).toISOString(),
          istDate: addDaysToIstDateStr(todayIst, -6),
        };
        batch.set(db.collection('walletTransactions').doc(creditTx.id), creditTx);
        batch.set(db.collection('walletTransactions').doc(offerTx.id), offerTx);
      }
    }
  }

  // Sample complaint for Admin queue
  const sampleComplaint: Complaint = {
    id: 'comp_1',
    userId: 'cust_3',
    customerName: 'Karthik Hegde',
    deliveryId: `cust_3_${addDaysToIstDateStr(todayIst, -1)}`,
    deliveryDate: addDaysToIstDateStr(todayIst, -1),
    category: 'leaked',
    description: 'Milk pouch had a small leak at the corner seal.',
    status: 'open',
    createdAt: nowUtc.toISOString(),
  };
  batch.set(db.collection('complaints').doc(sampleComplaint.id), sampleComplaint);

  await batch.commit();
  console.log(`Seeded DairyDelight Firestore for ${todayIst} and ${tomorrowIst} IST.`);
}

if (require.main === module) {
  runSeed()
    .then(() => process.exit(0))
    .catch((err) => {
      console.error(err);
      process.exit(1);
    });
}
