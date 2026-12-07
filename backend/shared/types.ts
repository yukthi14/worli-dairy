export type UserRole = 'consumer' | 'rider' | 'admin';

export type SubscriptionFrequency = 'daily' | 'alternate' | 'weekdays';

export type SubscriptionStatus = 'active' | 'paused' | 'cancelled';

export type DeliveryStatus = 'pending' | 'delivered' | 'not_delivered' | 'skipped';

export type NotDeliveredReason =
  | 'customer_unavailable'
  | 'gate_locked'
  | 'address_not_found'
  | 'missed_delivery_window';

export type OfferType = 'bonus_credit' | 'new_sub_discount' | 'free_days';

export type WalletTxType = 'credit' | 'debit' | 'offer' | 'refund';

export interface AppSettings {
  cutoffHourIst: number; // Default 20 (8:00 PM)
  cutoffMinuteIst: number; // Default 0
  lockoutHourIst: number; // Default 7 (7:00 AM)
  lockoutMinuteIst: number; // Default 0
  offlineGraceMinutes: number; // Default 30 mins after 7:00 AM for genuine 6:xx offline actions
}

export interface Product {
  id: string;
  name: string;
  unit: string; // e.g. "500 ml", "200 g"
  price: number; // INR
  category: 'milk' | 'curd' | 'paneer' | 'ghee' | 'butter' | 'other';
  isActive: boolean;
  imageUrl?: string;
}

export interface UserProfile {
  uid: string;
  name: string;
  phone: string;
  email?: string;
  role: UserRole;
  address?: string;
  neighborhood?: string;
  lat?: number;
  lng?: number;
  deliveryInstructions?: string;
  walletBalance: number;
  streakCount: number;
  longestStreak: number;
  vacationPreservesStreak?: boolean;
  earnedBadges: string[]; // e.g. ['streak_7', 'streak_30']
  bottlesDueForReturn: number;
  assignedRiderId?: string;
  stopOrder?: number;
  usedOfferCounts: Record<string, number>;
  referralCode?: string;
  referredBy?: string;
  createdAt: string;
}

export interface Subscription {
  id: string;
  userId: string;
  productId: string;
  productName: string;
  productUnit: string;
  unitPrice: number;
  quantity: number;
  frequency: SubscriptionFrequency;
  weekdays: number[]; // 1=Mon .. 7=Sun (ISO weekday)
  startDate: string; // YYYY-MM-DD in IST
  effectiveFromDate: string; // YYYY-MM-DD in IST (enforces 8 PM cutoff)
  pauseStartDate?: string | null;
  pauseEndDate?: string | null;
  status: SubscriptionStatus;
  deliveryInstructions: string;
  updatedAt: string;
}

export interface DayOverride {
  id: string; // `${userId}_${date}`
  userId: string;
  date: string; // YYYY-MM-DD IST
  isSkipped: boolean;
  addons: Array<{
    productId: string;
    productName: string;
    productUnit: string;
    unitPrice: number;
    quantity: number;
  }>;
  updatedAt: string;
}

export interface DeliveryItem {
  productId: string;
  productName: string;
  productUnit: string;
  unitPrice: number;
  quantity: number;
  isAddon?: boolean;
}

export interface DeliveryStop {
  id: string; // `${userId}_${deliveryDate}`
  userId: string;
  customerName: string;
  customerPhone: string;
  address: string;
  neighborhood: string;
  lat: number;
  lng: number;
  riderId: string;
  stopOrder: number;
  deliveryDate: string; // YYYY-MM-DD IST
  items: DeliveryItem[];
  totalAmount: number;
  deliveryInstructions: string;
  status: DeliveryStatus;
  notDeliveredReason?: NotDeliveredReason | null;
  proofPhotoUrl?: string | null;
  proofLat?: number | null;
  proofLng?: number | null;
  proofTimestampIst?: string | null;
  bottlesCollected?: number;
  codCollected?: number;
  syncedActionId?: string | null;
  walletDebited: boolean;
  updatedAt: string;
}

export interface Offer {
  id: string;
  title: string;
  description: string;
  type: OfferType;
  value: number; // e.g., 100 INR bonus, or 1 INR milk price, or 2 free days
  minRechargeAmount?: number; // e.g., 2000 for ₹100 bonus
  eligibility: 'all' | 'new_subscribers' | 'prepaid_30_day';
  startDate: string; // YYYY-MM-DD IST
  endDate: string; // YYYY-MM-DD IST
  usageLimitPerCustomer: number;
  isActive: boolean;
  usedCount: number;
  totalDiscountGiven: number;
}

export interface WalletTransaction {
  id: string;
  userId: string;
  type: WalletTxType;
  amount: number;
  title: string;
  description: string;
  referenceId?: string; // deliveryId, razorpay_payment_id, offerId, or complaintId
  idempotencyKey: string;
  createdAt: string; // ISO string
  istDate: string; // YYYY-MM-DD
}

export interface Complaint {
  id: string;
  userId: string;
  customerName: string;
  deliveryId: string;
  deliveryDate: string;
  category: 'spoilt' | 'leaked' | 'missed_delivery' | 'other';
  description: string;
  photoUrl?: string | null;
  status: 'open' | 'resolved' | 'refunded';
  refundAmount?: number;
  adminNote?: string;
  createdAt: string;
  resolvedAt?: string | null;
}

export const DEFAULT_SETTINGS: AppSettings = {
  cutoffHourIst: 20,
  cutoffMinuteIst: 0,
  lockoutHourIst: 7,
  lockoutMinuteIst: 0,
  offlineGraceMinutes: 30,
};
