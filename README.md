# DairyDelight — Daily Milk Subscription & Delivery Platform

A multi-role Flutter + Firebase application (**Consumer**, **Rider**, and **Admin Panel**) built with **BLoC architecture** (`flutter_bloc`), IST (`Asia/Kolkata`) server-side time enforcement, offline-first rider sync, and Razorpay Test Mode wallet recharges.

---

## Test Login Credentials

All test accounts use **Fixed Mock OTP: `123456`** (configurable in `lib/core/config/app_config.dart` and verified server-side via `/auth/verify-otp`). One-tap quick login buttons are also available on the login screen.

| Role | Account State | Login (phone or email) | Password or OTP |
| :--- | :--- | :--- | :--- |
| **Consumer** | Active subscription, wallet balance (`₹420`), 30-day streak, 7 days of history | `+919800000001` | `123456` |
| **Consumer** | New account with no subscription | `+919800000002` | `123456` |
| **Rider** | Has a route assigned for today (`rider_1`, 10 stops) | `+919900000002` | `123456` |
| **Admin** | Full access | `+919900000001` | `123456` |

> **Note:** A second rider (`+919900000003`, OTP `123456`) and 18 additional seeded customers (`+919800000003` .. `+919800000020`) are also included.

---

## Architecture Overview

### Frontend (Flutter — Android & Web, Clean BLoC)
- **State Management:** `flutter_bloc` + `equatable` (`AuthBloc`, `ConsumerBloc`, `RiderBloc`, `AdminBloc`).
- **Dual Repository Layer:**
  - `FirebaseDairyRepository` (`lib/core/repositories/firebase_dairy_repository.dart`): Connects to live Firestore streams, Firebase Auth custom tokens, Firebase Storage, and the hosted Node/Functions backend.
  - `LocalDairyRepository` (`lib/core/repositories/local_dairy_repository.dart`): Automatically activates when `firebase_options.dart` still holds placeholder keys so reviewers can evaluate all three roles seamlessly with one shared reactive source of truth.
- **Offline Queue:** `OfflineQueueService` persists rider delivery actions in `SharedPreferences` with deterministic `actionId` idempotency keys and auto-syncs via `connectivity_plus` (plus a built-in Offline Simulation toggle for demoing).
- **Theme:** Navy Blue (`#102D55`), White (`#FFFFFF`), and Light Blue (`#EAF0F8`).

### Backend (Firebase Cloud Functions + Express Fallback)
- `backend/shared/`: Pure, unit-tested TypeScript domain logic (`istTime.ts`, `demandLogic.ts`, `walletLogic.ts`, `offerLogic.ts`, `dairyService.ts`).
- `backend/functions/`: Firebase Cloud Functions v2 (`api` HTTPS + `morningLockoutSweep` scheduled at `0 7 * * *` `Asia/Kolkata`).
- `backend/server/`: Standalone Express server wrapping the exact same `DairyService` (for free-tier Node hosting on Render/Railway without requiring Firebase Blaze billing).
- `firestore.rules` & `storage.rules`: Role-based security rules blocking client tampering of `walletBalance`, `streakCount`, `earnedBadges`, `subscriptions`, and `deliveries`.

---

## Setup Instructions

### 1. Flutter App
```bash
flutter pub get
# Run in local/demo mode (works immediately without Firebase keys):
flutter run

# Run connected to your Firebase project + hosted backend:
flutterfire configure --project=<your-firebase-project-id>
flutter run --dart-define=USE_FIREBASE=true --dart-define=API_BASE_URL=https://<your-backend-url> --dart-define=RAZORPAY_KEY_ID=rzp_test_<your_key>

# Build Android APK & Admin Web build:
flutter build apk --release
flutter build web --release
```

### 2. Firebase & Backend (`backend/`)
```bash
cd backend
npm install
cp .env.example .env   # Fill FIREBASE_PROJECT_ID, RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET
npm run build
npm test               # Runs Vitest suite for cutoff, lockout, wallet & offers
npm run seed           # Seeds 6 products, 20 customers, 2 riders, 7 days history
npm run dev:express    # Starts standalone Express backend on :8080
```

---

## Assumptions & Scope Cuts

- **Vacation Pause & Streak Policy:** Pausing a subscription for a planned vacation **preserves** the customer's delivery streak (it pauses the counter rather than resetting it). Only missed deliveries due to failed wallet payment or customer unavailability reset the streak.
- **Cut on Purpose:**
  - Real SMS gateway (replaced by fixed mock OTP `123456` minting real Firebase Custom Tokens).
  - Real-time FCM push delivery (replaced by Firestore `notifications` collection surfaced in the in-app notification sheet).
  - Multi-stop turn-by-turn SDK inside the app (delegated to native Google Maps via `url_launcher`).
- **AI Tools Disclosure:** Built with AI-assisted code generation and architecture scaffolding; all IST time rules, Firestore transactions, BLoCs, and unit tests were reviewed and verified via automated test suites.

---

## Business Questions

### 1. A customer taps "skip tomorrow" at 8:05 PM, 5 minutes after cutoff. What should the app do, and why?
The app should **reject modifying tomorrow’s delivery** and clearly inform the customer that the **8:00 PM IST cutoff has passed**, offering to skip the **day after tomorrow** instead. By 8:05 PM, procurement quantities are locked, pasteurization/bottling batches are scheduled, and crates are assigned to morning routes. Allowing post-cutoff skips leaves the dairy with unsold perishable milk that spoils within hours. Server-side validation enforces this even if the device clock is changed.

### 2. A rider marks a stop Not delivered. What should happen to the customer's wallet, the unsold milk, and the customer's notifications?
- **Wallet:** **Zero deduction** — the customer is never charged for an undelivered order, and an idempotency guard prevents accidental billing.
- **Unsold milk:** Logged as **hub return inventory** at shift end (`customer_unavailable` / `gate_locked` / `address_not_found`) so operations can repurpose short-shelf-life milk into curd/paneer or staff sales rather than silent dumping.
- **Notifications:** Send an immediate notification stating the specific reason (e.g., *"Gate locked at 6:18 AM — your wallet was not charged"*), preserving trust and prompting the customer to update delivery instructions.

### 3. A rider marks a stop Delivered while offline at 6:55 AM, and the phone syncs at 7:20 AM, after the lockout. How does your system decide whether to accept it, without trusting the phone's clock blindly?
Our backend combines a **bounded post-lockout grace window (30 minutes, until 7:30 AM IST)** with **corroborating proof**:
1. The offline action must carry a `capturedAt` timestamp strictly before 7:00 AM IST on today’s date and not in the future relative to server UTC.
2. It must include corroborating **GPS coordinates or a doorstep photo** captured offline.
3. Syncs arriving within the 30-minute grace window (e.g., 7:20 AM) are accepted; syncs arriving hours later (e.g., 9:00 AM) or without proof are **rejected** to prevent riders from backdating the phone clock after the window closes.

### 4. Beyond adding up subscriptions, how would you estimate tomorrow's demand more accurately? Think about new sign-ups, vacations and festivals.
Combine deterministic subscription totals with a **historical adjustment factor**:
- **New sign-ups:** Forecast late-afternoon/pre-8 PM conversion velocity using a 7-day rolling sign-up curve.
- **Vacations & skips:** Apply day-of-week and seasonal skip rates (e.g., long weekends, school holidays show 12–18% higher skip rates).
- **Festivals:** Apply category-specific multipliers (e.g., *Diwali, Pongal, Ugadi* spike Milk, Ghee, and Paneer demand 1.4x–2.2x) using prior-year festival cohorts plus a small safety buffer for high-velocity add-ons.

### 5. Milk spoils within hours. Which feature in your app does most to reduce wastage?
The **8:00 PM IST Cutoff + One-Source-of-Truth Tomorrow's Demand Sheet**. Because skips and vacation pauses immediately remove units from the locked 8:00 PM procurement sheet before bottling and dispatch, the dairy procures and packs exact net demand rather than over-dispatching based on static subscriber counts.

### 6. Which single metric would you put at the top of the admin home screen, and why?
**Morning On-Time Fulfillment Rate (% of scheduled stops delivered before the 7:00 AM IST lockout)** alongside pending count. Fresh milk delivery is a habit-forming breakfast utility: if fulfillment drops before 7:00 AM, churn spikes and unsold milk spoils. Putting this single metric at the top immediately surfaces route delays, rider bottlenecks, and revenue at risk.

### 7. Which offer or game mechanic in your app will do most to keep customers subscribed, and how do you stop people abusing it, for example by creating many new accounts?
**Delivery Streaks paired with milestone rewards (7/30/90-day badges + free curd/credit)** drive the strongest retention because losing a 25-day streak creates loss aversion against switching brands, while wallet-funded streaks reinforce timely recharges.
To prevent multi-account abuse (especially on *"First 7 days at ₹1"*):
1. Enforce **server-side usage limits** per UID and **unique phone + delivery address/GPS clustering** (flagging multiple "new" accounts at the exact same flat/coordinates).
2. Gate referral/new-subscriber credits behind a **minimum paid recharge or first full-price delivery**.

### 8. What did you cut, and what would you build next with one more week?
**Cut purposefully:** Live SMS OTP provider (used fixed mock OTP `123456` minting real Firebase Custom Tokens), background FCM push delivery, and in-app turn-by-turn map SDK.
**With one more week:**
1. Route TSP optimization using delivery time windows and historical stop durations.
2. Automated hub-return conversion tracking (unsold milk → curd/paneer yield).
3. Real FCM push notifications for 5–7 AM doorstep delivery alerts and low-wallet nudges.
