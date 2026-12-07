import { AppSettings, DEFAULT_SETTINGS } from './types';

const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;

export interface IstParts {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second: number;
  weekday: number; // 1 = Mon .. 7 = Sun
  dateStr: string; // YYYY-MM-DD
}

export function toIstParts(utcDate: Date): IstParts {
  const istMs = utcDate.getTime() + IST_OFFSET_MS;
  const d = new Date(istMs);
  const year = d.getUTCFullYear();
  const month = d.getUTCMonth() + 1;
  const day = d.getUTCDate();
  const hour = d.getUTCHours();
  const minute = d.getUTCMinutes();
  const second = d.getUTCSeconds();
  const jsDay = d.getUTCDay(); // 0 = Sun .. 6 = Sat
  const weekday = jsDay === 0 ? 7 : jsDay;

  const pad = (n: number) => String(n).padStart(2, '0');
  const dateStr = `${year}-${pad(month)}-${pad(day)}`;

  return { year, month, day, hour, minute, second, weekday, dateStr };
}

export function addDaysToIstDateStr(dateStr: string, days: number): string {
  const [y, m, d] = dateStr.split('-').map(Number);
  const utcMidnight = Date.UTC(y, m - 1, d + days);
  const dt = new Date(utcMidnight);
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${dt.getUTCFullYear()}-${pad(dt.getUTCMonth() + 1)}-${pad(dt.getUTCDate())}`;
}

export function diffIstDays(fromDateStr: string, toDateStr: string): number {
  const [y1, m1, d1] = fromDateStr.split('-').map(Number);
  const [y2, m2, d2] = toDateStr.split('-').map(Number);
  const ms1 = Date.UTC(y1, m1 - 1, d1);
  const ms2 = Date.UTC(y2, m2 - 1, d2);
  return Math.round((ms2 - ms1) / (24 * 60 * 60 * 1000));
}

export function getIsoWeekday(dateStr: string): number {
  const [y, m, d] = dateStr.split('-').map(Number);
  const jsDay = new Date(Date.UTC(y, m - 1, d)).getUTCDay();
  return jsDay === 0 ? 7 : jsDay;
}

export function isAfterOrderCutoffIst(
  nowUtc: Date,
  settings: AppSettings = DEFAULT_SETTINGS
): boolean {
  const ist = toIstParts(nowUtc);
  const nowMinutes = ist.hour * 60 + ist.minute;
  const cutoffMinutes = settings.cutoffHourIst * 60 + settings.cutoffMinuteIst;
  return nowMinutes >= cutoffMinutes;
}

/**
 * Before 8:00 PM IST -> tomorrow (today + 1).
 * At/after 8:00 PM IST -> day after tomorrow (today + 2).
 */
export function getEarliestEffectiveDeliveryDate(
  nowUtc: Date,
  settings: AppSettings = DEFAULT_SETTINGS
): string {
  const ist = toIstParts(nowUtc);
  const offsetDays = isAfterOrderCutoffIst(nowUtc, settings) ? 2 : 1;
  return addDaysToIstDateStr(ist.dateStr, offsetDays);
}

export function canModifyDeliveryDate(
  nowUtc: Date,
  targetDateStr: string,
  settings: AppSettings = DEFAULT_SETTINGS
): { allowed: boolean; earliestAllowedDate: string; reason?: string } {
  const earliest = getEarliestEffectiveDeliveryDate(nowUtc, settings);
  if (targetDateStr >= earliest) {
    return { allowed: true, earliestAllowedDate: earliest };
  }
  return {
    allowed: false,
    earliestAllowedDate: earliest,
    reason: `Order cutoff (${String(settings.cutoffHourIst).padStart(2, '0')}:${String(
      settings.cutoffMinuteIst
    ).padStart(2, '0')} IST) has passed. Changes apply from ${earliest} onward.`,
  };
}

export function isAfterRiderLockoutIst(
  nowUtc: Date,
  settings: AppSettings = DEFAULT_SETTINGS
): boolean {
  const ist = toIstParts(nowUtc);
  const nowMinutes = ist.hour * 60 + ist.minute;
  const lockoutMinutes = settings.lockoutHourIst * 60 + settings.lockoutMinuteIst;
  return nowMinutes >= lockoutMinutes;
}

export interface LockoutValidationResult {
  allowed: boolean;
  reason?: string;
  acceptedViaOfflineGrace?: boolean;
}

/**
 * Validates whether a rider action (Delivered / Not Delivered) is permitted.
 * - Online actions after 7:00 AM IST are always rejected.
 * - Offline actions captured before 7:00 AM IST can sync within the configured
 *   grace window (default 30 min, i.e., up to 7:30 AM IST) ONLY if they include
 *   corroborating proof (GPS or photo) and are not in the future.
 */
export function validateRiderDeliveryAction(params: {
  serverNowUtc: Date;
  deliveryDateStr: string;
  offlineCapturedAtIso?: string;
  hasProof: boolean;
  settings?: AppSettings;
}): LockoutValidationResult {
  const settings = params.settings ?? DEFAULT_SETTINGS;
  const serverIst = toIstParts(params.serverNowUtc);

  if (params.deliveryDateStr !== serverIst.dateStr) {
    return {
      allowed: false,
      reason: `Cannot mark deliveries for ${params.deliveryDateStr} on ${serverIst.dateStr} IST.`,
    };
  }

  const serverMinutes = serverIst.hour * 60 + serverIst.minute;
  const lockoutMinutes = settings.lockoutHourIst * 60 + settings.lockoutMinuteIst;

  if (serverMinutes < lockoutMinutes) {
    return { allowed: true, acceptedViaOfflineGrace: false };
  }

  // Server clock is at or past 7:00 AM IST lockout
  if (!params.offlineCapturedAtIso) {
    return {
      allowed: false,
      reason: 'Rider delivery window locked at 07:00 IST.',
    };
  }

  const capturedDate = new Date(params.offlineCapturedAtIso);
  if (Number.isNaN(capturedDate.getTime())) {
    return { allowed: false, reason: 'Invalid offline capture timestamp.' };
  }

  // Reject future-dated client clocks (>2 min skew)
  if (capturedDate.getTime() > params.serverNowUtc.getTime() + 2 * 60 * 1000) {
    return { allowed: false, reason: 'Client timestamp is ahead of server time.' };
  }

  const capturedIst = toIstParts(capturedDate);
  if (capturedIst.dateStr !== serverIst.dateStr) {
    return { allowed: false, reason: 'Offline capture date does not match today IST.' };
  }

  const capturedMinutes = capturedIst.hour * 60 + capturedIst.minute;
  if (capturedMinutes >= lockoutMinutes) {
    return {
      allowed: false,
      reason: 'Action was recorded after the 07:00 IST lockout.',
    };
  }

  const graceEndMinutes = lockoutMinutes + settings.offlineGraceMinutes;
  if (serverMinutes > graceEndMinutes) {
    return {
      allowed: false,
      reason: `Offline sync grace window (${settings.offlineGraceMinutes} mins past lockout) has expired.`,
    };
  }

  if (!params.hasProof) {
    return {
      allowed: false,
      reason: 'Offline post-lockout sync requires GPS or photo proof captured before lockout.',
    };
  }

  return { allowed: true, acceptedViaOfflineGrace: true };
}
