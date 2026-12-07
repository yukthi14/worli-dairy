import { WalletTransaction, WalletTxType } from './types';

export interface WalletMutationPlan {
  newBalance: number;
  transaction: WalletTransaction;
}

export function planWalletDebit(params: {
  userId: string;
  currentBalance: number;
  amount: number;
  title: string;
  description: string;
  referenceId: string;
  idempotencyKey: string;
  nowIso: string;
  istDate: string;
  allowNegative?: boolean;
}): { ok: boolean; error?: string; plan?: WalletMutationPlan } {
  if (params.amount <= 0) {
    return { ok: false, error: 'Debit amount must be positive.' };
  }
  if (!params.allowNegative && params.currentBalance < params.amount) {
    return { ok: false, error: 'Insufficient wallet balance.' };
  }

  const newBalance = Math.round((params.currentBalance - params.amount) * 100) / 100;
  return {
    ok: true,
    plan: {
      newBalance,
      transaction: {
        id: params.idempotencyKey,
        userId: params.userId,
        type: 'debit',
        amount: params.amount,
        title: params.title,
        description: params.description,
        referenceId: params.referenceId,
        idempotencyKey: params.idempotencyKey,
        createdAt: params.nowIso,
        istDate: params.istDate,
      },
    },
  };
}

export function planWalletCredit(params: {
  userId: string;
  currentBalance: number;
  amount: number;
  type: Extract<WalletTxType, 'credit' | 'offer' | 'refund'>;
  title: string;
  description: string;
  referenceId: string;
  idempotencyKey: string;
  nowIso: string;
  istDate: string;
}): { ok: boolean; error?: string; plan?: WalletMutationPlan } {
  if (params.amount <= 0) {
    return { ok: false, error: 'Credit amount must be positive.' };
  }

  const newBalance = Math.round((params.currentBalance + params.amount) * 100) / 100;
  return {
    ok: true,
    plan: {
      newBalance,
      transaction: {
        id: params.idempotencyKey,
        userId: params.userId,
        type: params.type,
        amount: params.amount,
        title: params.title,
        description: params.description,
        referenceId: params.referenceId,
        idempotencyKey: params.idempotencyKey,
        createdAt: params.nowIso,
        istDate: params.istDate,
      },
    },
  };
}

export function isLowBalance(
  walletBalance: number,
  dailySubscriptionCost: number
): boolean {
  if (dailySubscriptionCost <= 0) return false;
  return walletBalance < dailySubscriptionCost * 2;
}
