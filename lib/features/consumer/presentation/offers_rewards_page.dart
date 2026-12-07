import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../bloc/consumer_bloc.dart';

class OffersRewardsPage extends StatelessWidget {
  const OffersRewardsPage({super.key, required this.onOpenWallet});
  final VoidCallback onOpenWallet;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConsumerBloc, ConsumerState>(
      builder: (context, state) {
        final user = state.user;
        if (user == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final activeOffers = state.offers.where((o) => o.isActive).toList();
        const milestones = [
          ('streak_7', 7, '7-Day Streak', '₹25 Bonus Credit'),
          ('streak_30', 30, '30-Day Streak', 'Get 1 Free Curd (₹60 Credit)'),
          ('streak_90', 90, '90-Day Champion', '₹250 Bonus Credit'),
        ];

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Streak & Reward Banner (matches wireframe)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.navyBlue,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.star_rounded,
                          color: AppColors.warningAmber,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "You're on a ${user.streakCount} Day Streak! 🎉",
                              style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.streakCount >= 30
                                  ? '30-Day Reward Unlocked: Free Curd!'
                                  : 'Keep delivering daily to reach 30 Days & get 1 Free Curd!',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        backgroundColor: AppColors.white,
                        shape: const RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (ctx) => Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Milestone Rewards',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navyBlue,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ...milestones.map((m) {
                                final earned = user.earnedBadges.contains(m.$1);
                                return ListTile(
                                  leading: Icon(
                                    earned
                                        ? Icons.verified_rounded
                                        : Icons.lock_clock_outlined,
                                    color: earned
                                        ? AppColors.successGreen
                                        : AppColors.textSecondary,
                                  ),
                                  title: Text(m.$3),
                                  subtitle: Text(m.$4),
                                  trailing: Text(
                                    earned ? 'Earned' : '${m.$2} Days',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: earned
                                          ? AppColors.successGreen
                                          : AppColors.navyBlue,
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.navyBlue,
                    ),
                    child: const Text('View Rewards >'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text(
                  'Available Offers',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyBlue,
                  ),
                ),
                const Spacer(),
                Text(
                  '${activeOffers.length} active',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...activeOffers.map((offer) {
              final used = user.usedOfferCounts[offer.id] ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlue,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.card_giftcard_rounded,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                offer.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: AppColors.navyBlue,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                offer.description,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Used $used / ${offer.usageLimitPerCustomer} times',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.navyBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: onOpenWallet,
                          child: const Text('Use'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
