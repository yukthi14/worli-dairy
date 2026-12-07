import { diffIstDays, getIsoWeekday } from './istTime';
import { DayOverride, DeliveryItem, Subscription } from './types';

export function isSubscriptionActiveOnDate(
  sub: Subscription,
  targetDateStr: string
): boolean {
  if (sub.status !== 'active') return false;
  if (targetDateStr < sub.startDate) return false;
  if (targetDateStr < sub.effectiveFromDate) return false;

  if (
    sub.pauseStartDate &&
    sub.pauseEndDate &&
    targetDateStr >= sub.pauseStartDate &&
    targetDateStr <= sub.pauseEndDate
  ) {
    return false;
  }

  if (sub.frequency === 'daily') return true;
  if (sub.frequency === 'alternate') {
    const diff = diffIstDays(sub.startDate, targetDateStr);
    return diff >= 0 && diff % 2 === 0;
  }
  if (sub.frequency === 'weekdays') {
    const isoDay = getIsoWeekday(targetDateStr);
    return sub.weekdays.includes(isoDay);
  }
  return false;
}

export function buildItemsForUserOnDate(
  userSubs: Subscription[],
  override: DayOverride | undefined,
  targetDateStr: string
): { items: DeliveryItem[]; isSkipped: boolean; totalAmount: number } {
  const isSkipped = override?.isSkipped ?? false;
  const items: DeliveryItem[] = [];

  if (!isSkipped) {
    for (const sub of userSubs) {
      if (isSubscriptionActiveOnDate(sub, targetDateStr)) {
        items.push({
          productId: sub.productId,
          productName: sub.productName,
          productUnit: sub.productUnit,
          unitPrice: sub.unitPrice,
          quantity: sub.quantity,
          isAddon: false,
        });
      }
    }
  }

  if (override?.addons && override.addons.length > 0 && !isSkipped) {
    for (const addon of override.addons) {
      items.push({
        productId: addon.productId,
        productName: addon.productName,
        productUnit: addon.productUnit,
        unitPrice: addon.unitPrice,
        quantity: addon.quantity,
        isAddon: true,
      });
    }
  }

  const totalAmount = items.reduce(
    (sum, item) => sum + item.unitPrice * item.quantity,
    0
  );

  return { items, isSkipped, totalAmount };
}

export interface DemandLine {
  productId: string;
  productName: string;
  productUnit: string;
  totalQuantity: number;
  estimatedRevenue: number;
}

export function computeDemandForDate(
  subscriptions: Subscription[],
  overridesByUserId: Record<string, DayOverride | undefined>,
  targetDateStr: string
): DemandLine[] {
  const subsByUser = new Map<string, Subscription[]>();
  for (const sub of subscriptions) {
    const list = subsByUser.get(sub.userId) ?? [];
    list.push(sub);
    subsByUser.set(sub.userId, list);
  }

  const allUserIds = new Set<string>([
    ...subsByUser.keys(),
    ...Object.keys(overridesByUserId),
  ]);

  const demandMap = new Map<string, DemandLine>();

  for (const userId of allUserIds) {
    const userSubs = subsByUser.get(userId) ?? [];
    const override = overridesByUserId[userId];
    const { items } = buildItemsForUserOnDate(userSubs, override, targetDateStr);
    for (const item of items) {
      const existing = demandMap.get(item.productId);
      if (existing) {
        existing.totalQuantity += item.quantity;
        existing.estimatedRevenue += item.unitPrice * item.quantity;
      } else {
        demandMap.set(item.productId, {
          productId: item.productId,
          productName: item.productName,
          productUnit: item.productUnit,
          totalQuantity: item.quantity,
          estimatedRevenue: item.unitPrice * item.quantity,
        });
      }
    }
  }

  return Array.from(demandMap.values()).sort((a, b) =>
    a.productName.localeCompare(b.productName)
  );
}
