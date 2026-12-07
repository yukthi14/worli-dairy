import '../models/models.dart';
import '../services/ist_clock.dart';

class SeedDataBundle {
  const SeedDataBundle({
    required this.settings,
    required this.products,
    required this.users,
    required this.subscriptions,
    required this.deliveries,
    required this.transactions,
    required this.offers,
    required this.complaints,
  });

  final AppSettings settings;
  final List<Product> products;
  final List<UserProfile> users;
  final List<Subscription> subscriptions;
  final List<DeliveryStop> deliveries;
  final List<WalletTransaction> transactions;
  final List<Offer> offers;
  final List<Complaint> complaints;
}

class SeedDataFactory {
  static SeedDataBundle create({DateTime? nowUtc}) {
    final now = nowUtc ?? DateTime.now().toUtc();
    final todayIst = IstClock.todayDateStr(now);

    const settings = AppSettings();

    const products = <Product>[
      Product(
        id: 'prod_cow_milk',
        name: 'Cow Milk',
        unit: '500 ml',
        price: 60,
        category: ProductCategory.milk,
      ),
      Product(
        id: 'prod_buffalo_milk',
        name: 'Buffalo Milk',
        unit: '500 ml',
        price: 70,
        category: ProductCategory.milk,
      ),
      Product(
        id: 'prod_curd',
        name: 'Fresh Curd',
        unit: '200 g',
        price: 30,
        category: ProductCategory.curd,
      ),
      Product(
        id: 'prod_paneer',
        name: 'Malai Paneer',
        unit: '200 g',
        price: 95,
        category: ProductCategory.paneer,
      ),
      Product(
        id: 'prod_ghee',
        name: 'A2 Cultured Ghee',
        unit: '250 ml',
        price: 340,
        category: ProductCategory.ghee,
      ),
      Product(
        id: 'prod_butter',
        name: 'Farm Butter',
        unit: '100 g',
        price: 65,
        category: ProductCategory.butter,
      ),
    ];

    const offers = <Offer>[
      Offer(
        id: 'off_2000_bonus',
        title: '₹100 Bonus Credit on ₹2000 Recharge',
        description:
            'Get ₹100 bonus wallet credit on recharges of ₹2,000 or more.',
        type: OfferType.bonusCredit,
        value: 100,
        minRechargeAmount: 2000,
        eligibility: 'all',
        startDate: '2026-01-01',
        endDate: '2027-12-31',
        usageLimitPerCustomer: 3,
        isActive: true,
        usedCount: 1200,
        totalDiscountGiven: 120000,
      ),
      Offer(
        id: 'off_1rs_new_sub',
        title: 'First 7 Days Milk at ₹1',
        description: 'New subscribers pay just ₹1/day for their first 7 milk deliveries.',
        type: OfferType.newSubDiscount,
        value: 1,
        eligibility: 'new_subscribers',
        startDate: '2026-01-01',
        endDate: '2027-12-31',
        usageLimitPerCustomer: 7,
        isActive: true,
        usedCount: 340,
        totalDiscountGiven: 20060,
      ),
      Offer(
        id: 'off_30day_2free',
        title: '2 Free Days on 30-Day Plan',
        description:
            'Recharge ₹1,800+ on a 30-day prepaid plan and receive ₹120 bonus credit.',
        type: OfferType.freeDays,
        value: 2,
        minRechargeAmount: 1800,
        eligibility: 'prepaid_30_day',
        startDate: '2026-01-01',
        endDate: '2027-12-31',
        usageLimitPerCustomer: 2,
        isActive: true,
        usedCount: 85,
        totalDiscountGiven: 10200,
      ),
    ];

    final users = <UserProfile>[
      UserProfile(
        uid: 'admin_1',
        name: 'Operations Admin',
        phone: '+919900000001',
        email: 'admin@dairydelight.app',
        role: UserRole.admin,
        createdAt: now.toIso8601String(),
      ),
      UserProfile(
        uid: 'rider_1',
        name: 'Ramesh Kumar',
        phone: '+919900000002',
        email: 'rider1@dairydelight.app',
        role: UserRole.rider,
        neighborhood: 'JP Nagar & Koramangala',
        streakCount: 14,
        longestStreak: 21,
        createdAt: now.toIso8601String(),
      ),
      UserProfile(
        uid: 'rider_2',
        name: 'Suresh Gowda',
        phone: '+919900000003',
        email: 'rider2@dairydelight.app',
        role: UserRole.rider,
        neighborhood: 'HSR Layout & Indiranagar',
        streakCount: 9,
        longestStreak: 15,
        createdAt: now.toIso8601String(),
      ),
    ];

    const names = [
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

    const areas = [
      ('JP Nagar', '5th Cross, JP Nagar', 12.9063, 77.5857),
      ('Koramangala', '8th Main, Koramangala', 12.9352, 77.6245),
      ('HSR Layout', '12th Cross, HSR Layout', 12.9121, 77.6446),
      ('Jayanagar', '4th Block, Jayanagar', 12.9299, 77.5838),
      ('Indiranagar', '100 Ft Rd, Indiranagar', 12.9784, 77.6408),
    ];

    final subs = <Subscription>[];
    final deliveries = <DeliveryStop>[];
    final txs = <WalletTransaction>[];

    for (var i = 0; i < 20; i++) {
      final idx = i + 1;
      final uid = 'cust_$idx';
      final isNewAccount = idx == 2;
      final isPrimary = idx == 1;
      final area = areas[i % areas.length];
      final riderId = i < 10 ? 'rider_1' : 'rider_2';
      final stopOrder = i < 10 ? i + 1 : i - 9;
      final instr = i % 3 == 0
          ? 'Leave at the door'
          : (i % 3 == 1 ? 'Hang the bag on the gate' : 'Ring the bell');

      final user = UserProfile(
        uid: uid,
        name: names[i],
        phone: '+9198000000${idx.toString().padLeft(2, '0')}',
        role: UserRole.consumer,
        address: '#${128 + i * 17}, ${area.$2}, Bengaluru',
        neighborhood: area.$1,
        lat: area.$3 + i * 0.0008,
        lng: area.$4 + i * 0.0008,
        deliveryInstructions: instr,
        walletBalance: isNewAccount ? 0 : (isPrimary ? 420 : 280.0 + idx * 35),
        streakCount: isNewAccount ? 0 : (isPrimary ? 30 : (idx % 12) + 3),
        longestStreak: isNewAccount ? 0 : (isPrimary ? 30 : 18),
        earnedBadges: isNewAccount
            ? const []
            : (isPrimary ? const ['streak_7', 'streak_30'] : const ['streak_7']),
        bottlesDueForReturn: isNewAccount ? 0 : (idx % 3) + 1,
        assignedRiderId: riderId,
        stopOrder: stopOrder,
        usedOfferCounts: isPrimary ? const {'off_2000_bonus': 1} : const {},
        referralCode: 'DAIRY$idx',
        createdAt: now.toIso8601String(),
      );
      users.add(user);

      if (!isNewAccount) {
        final product = products[i % 2];
        final qty = (!isPrimary && i % 4 == 0) ? 2 : 1;
        final sub = Subscription(
          id: 'sub_${uid}_${product.id}',
          userId: uid,
          productId: product.id,
          productName: product.name,
          productUnit: product.unit,
          unitPrice: product.price,
          quantity: qty,
          frequency:
              i % 5 == 0 ? SubscriptionFrequency.alternate : SubscriptionFrequency.daily,
          startDate: IstClock.addDays(todayIst, -30),
          effectiveFromDate: IstClock.addDays(todayIst, -30),
          deliveryInstructions: instr,
          updatedAt: now.toIso8601String(),
        );
        subs.add(sub);

        for (var offset = -7; offset <= 1; offset++) {
          final dStr = IstClock.addDays(todayIst, offset);
          final delId = '${uid}_$dStr';
          final DeliveryStatus status;
          if (offset >= 0) {
            status = DeliveryStatus.pending;
          } else if (offset == -3 && idx % 3 == 0) {
            status = DeliveryStatus.skipped;
          } else if (offset == -2 && idx % 7 == 0) {
            status = DeliveryStatus.notDelivered;
          } else {
            status = DeliveryStatus.delivered;
          }

          final stopItems = status == DeliveryStatus.skipped
              ? const <DeliveryItem>[]
              : <DeliveryItem>[
                  DeliveryItem(
                    productId: product.id,
                    productName: product.name,
                    productUnit: product.unit,
                    unitPrice: product.price,
                    quantity: qty,
                  ),
                  if (idx == 1 && offset >= 0)
                    const DeliveryItem(
                      productId: 'prod_curd',
                      productName: 'Fresh Curd',
                      productUnit: '200 g',
                      unitPrice: 30,
                      quantity: 1,
                      isAddon: true,
                    ),
                ];

          final total = stopItems.fold<double>(
              0, (sum, item) => sum + item.unitPrice * item.quantity);

          deliveries.add(
            DeliveryStop(
              id: delId,
              userId: uid,
              customerName: user.name,
              customerPhone: user.phone,
              address: user.address,
              neighborhood: user.neighborhood,
              lat: user.lat,
              lng: user.lng,
              riderId: riderId,
              stopOrder: stopOrder,
              deliveryDate: dStr,
              items: stopItems,
              totalAmount: total,
              deliveryInstructions: instr,
              status: status,
              notDeliveredReason: status == DeliveryStatus.notDelivered
                  ? NotDeliveredReason.gateLocked
                  : null,
              proofTimestampIst:
                  status == DeliveryStatus.delivered ? '$dStr 06:15 IST' : null,
              proofLat: status == DeliveryStatus.delivered ? user.lat : null,
              proofLng: status == DeliveryStatus.delivered ? user.lng : null,
              walletDebited: status == DeliveryStatus.delivered,
              updatedAt: now.toIso8601String(),
            ),
          );

          if (status == DeliveryStatus.delivered && isPrimary) {
            txs.add(
              WalletTransaction(
                id: 'delivery_$delId',
                userId: uid,
                type: WalletTxType.debit,
                amount: total,
                title: 'Milk Purchase',
                description: '${product.name} ${product.unit} x$qty',
                referenceId: delId,
                idempotencyKey: 'delivery_$delId',
                createdAt: now.add(Duration(days: offset)).toIso8601String(),
                istDate: dStr,
              ),
            );
          }
        }

        if (isPrimary) {
          txs.addAll([
            WalletTransaction(
              id: 'seed_credit_cust_1',
              userId: uid,
              type: WalletTxType.credit,
              amount: 500,
              title: 'Wallet Credit',
              description: 'Razorpay UPI Recharge',
              referenceId: 'pay_seed_001',
              idempotencyKey: 'seed_credit_cust_1',
              createdAt: now.subtract(const Duration(days: 1)).toIso8601String(),
              istDate: IstClock.addDays(todayIst, -1),
            ),
            WalletTransaction(
              id: 'seed_offer_cust_1',
              userId: uid,
              type: WalletTxType.offer,
              amount: 100,
              title: 'Offer Credit',
              description: '₹100 Bonus Credit on ₹2000 Recharge',
              referenceId: 'off_2000_bonus',
              idempotencyKey: 'seed_offer_cust_1',
              createdAt: now.subtract(const Duration(days: 5)).toIso8601String(),
              istDate: IstClock.addDays(todayIst, -5),
            ),
          ]);
        }
      }
    }

    final complaints = <Complaint>[
      Complaint(
        id: 'comp_1',
        userId: 'cust_3',
        customerName: 'Karthik Hegde',
        deliveryId: 'cust_3_${IstClock.addDays(todayIst, -1)}',
        deliveryDate: IstClock.addDays(todayIst, -1),
        category: 'leaked',
        description: 'Milk pouch had a small leak at the corner seal.',
        status: 'open',
        createdAt: now.toIso8601String(),
      ),
    ];

    return SeedDataBundle(
      settings: settings,
      products: products,
      users: users,
      subscriptions: subs,
      deliveries: deliveries,
      transactions: txs,
      offers: offers,
      complaints: complaints,
    );
  }
}
