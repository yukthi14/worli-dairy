import * as admin from 'firebase-admin';
import { onRequest } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { app } from '../../server/src/app';
import { DairyService } from '../../shared/dairyService';

if (!admin.apps.length) {
  admin.initializeApp();
}

export const api = onRequest({ cors: true, region: 'asia-south1' }, app);

/**
 * Scheduled daily at 07:00 IST (01:30 UTC) to lock out any uncompleted morning stops
 * with reason "missed_delivery_window" without charging customers.
 */
export const morningLockoutSweep = onSchedule(
  {
    schedule: '0 7 * * *',
    timeZone: 'Asia/Kolkata',
    region: 'asia-south1',
  },
  async () => {
    const service = new DairyService(admin.firestore(), {
      keyId: process.env.RAZORPAY_KEY_ID ?? 'rzp_test_demo',
      keySecret: process.env.RAZORPAY_KEY_SECRET ?? '',
      webhookSecret: process.env.RAZORPAY_WEBHOOK_SECRET ?? '',
    });
    await service.runLockoutSweep();
  }
);
