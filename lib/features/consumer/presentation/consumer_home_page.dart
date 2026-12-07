import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/models.dart';
import '../../../core/services/ist_clock.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/consumer_bloc.dart';
import 'subscription_page.dart';

class ConsumerHomePage extends StatelessWidget {
  const ConsumerHomePage({
    super.key,
    required this.onOpenWallet,
    required this.onOpenOffersTab,
  });

  final VoidCallback onOpenWallet;
  final VoidCallback onOpenOffersTab;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConsumerBloc, ConsumerState>(
      builder: (context, state) {
        if (state.isLoading || state.user == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final user = state.user!;
        final firstName = user.name.split(' ').first;
        final tomorrowStr = IstClock.tomorrowDateStr();
        final tomorrowStop = state.tomorrowDelivery;
        final activeSubs = state.subscriptions
            .where((s) => s.status == SubscriptionStatus.active)
            .toList();
        final afterCutoff = IstClock.isAfterCutoff(state.settings);
        final activeOffer = state.offers.where((o) => o.isActive).isNotEmpty
            ? state.offers.firstWhere((o) => o.isActive)
            : null;

        return RefreshIndicator(
          onRefresh: () async {},
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Good Morning, $firstName! 👋',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyBlue,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Have a fresh day!',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (state.isLowBalance) ...[
                const SizedBox(height: 12),
                InfoBanner(
                  message:
                      'Low wallet balance! Your ₹${user.walletBalance.toInt()} covers less than 2 days of your ₹${state.dailySubscriptionCost.toInt()}/day subscription. Recharge now to avoid missed deliveries.',
                  icon: Icons.warning_amber_rounded,
                  backgroundColor: AppColors.warningBg,
                  textColor: const Color(0xFFB45309),
                ),
              ],
              const SizedBox(height: 14),
              // Delivery Streak Card (matches wireframe)
              InkWell(
                onTap: onOpenOffersTab,
                borderRadius: BorderRadius.circular(16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Delivery Streak',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${user.streakCount} Days 🔥',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navyBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.warningBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: AppColors.warningAmber,
                            size: 28,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Wallet Balance Navy Card (matches wireframe)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.navyBlue,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Wallet Balance',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '₹${user.walletBalance.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: onOpenWallet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.white,
                        foregroundColor: AppColors.navyBlue,
                        minimumSize: const Size(104, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Recharge',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              if (activeOffer != null) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: onOpenOffersTab,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.offerLavender,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.lightBlueBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(12),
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
                              const Text(
                                'Special Offer',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                activeOffer.title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navyBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppColors.navyBlue),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              // Upcoming Delivery Card (matches wireframe)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Upcoming Delivery',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navyBlue,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              final bloc = context.read<ConsumerBloc>();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => BlocProvider.value(
                                    value: bloc,
                                    child: SubscriptionPage(
                                      existingSubscription: activeSubs.isNotEmpty
                                          ? activeSubs.first
                                          : null,
                                    ),
                                  ),
                                ),
                              );
                            },
                            child: const Text('View Details >'),
                          ),
                        ],
                      ),
                      Text(
                        'Tomorrow ($tomorrowStr) • 5:00 - 7:00 AM',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (tomorrowStop == null ||
                          tomorrowStop.status == DeliveryStatus.skipped)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.event_busy_rounded,
                                  color: AppColors.navyBlue, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  tomorrowStop?.status == DeliveryStatus.skipped
                                      ? 'Tomorrow’s delivery is skipped.'
                                      : 'No active subscription scheduled for tomorrow.',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navyBlue,
                                  ),
                                ),
                              ),
                              if (tomorrowStop?.status == DeliveryStatus.skipped)
                                TextButton(
                                  onPressed: () => context
                                      .read<ConsumerBloc>()
                                      .add(ConsumerSkipDateToggled(
                                        targetDate: tomorrowStr,
                                        isSkipped: false,
                                      )),
                                  child: const Text('Restore'),
                                ),
                            ],
                          ),
                        )
                      else ...[
                        ...tomorrowStop.items.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_rounded,
                                    color: AppColors.successGreen, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${item.productName} (${item.productUnit}) x${item.quantity}${item.isAddon ? " • Add-on" : ""}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.navyBlue,
                                    ),
                                  ),
                                ),
                                Text(
                                  '₹${(item.unitPrice * item.quantity).toInt()}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navyBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => context
                                    .read<ConsumerBloc>()
                                    .add(ConsumerSkipDateToggled(
                                      targetDate: tomorrowStr,
                                      isSkipped: true,
                                    )),
                                child: const Text('Skip Tomorrow'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () =>
                                    _showAddonPicker(context, state, tomorrowStr),
                                child: const Text('+ Add Extra'),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      InfoBanner(
                        message: afterCutoff
                            ? 'Past ${IstClock.formatTimeLabel(state.settings.cutoffHourIst, state.settings.cutoffMinuteIst)} cutoff. Changes apply from day after tomorrow.'
                            : 'Cutoff is ${IstClock.formatTimeLabel(state.settings.cutoffHourIst, state.settings.cutoffMinuteIst)}. Edit before cutoff for tomorrow.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (user.bottlesDueForReturn > 0) ...[
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.lightBlue,
                      child: Icon(Icons.recycling_rounded,
                          color: AppColors.navyBlue),
                    ),
                    title: const Text(
                      'Empty Glass Bottles Due',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                        'Please leave outside for your morning rider'),
                    trailing: Text(
                      '${user.bottlesDueForReturn}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyBlue,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              const Text(
                'Dairy Catalogue',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyBlue,
                ),
              ),
              const SizedBox(height: 10),
              ...state.products.where((p) => p.isActive).map(
                    (product) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ProductAvatar(category: product.category),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: AppColors.navyBlue,
                                      ),
                                    ),
                                    Text(
                                      '${product.unit} • ₹${product.price.toInt()}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () => context
                                    .read<ConsumerBloc>()
                                    .add(ConsumerAddonAdded(
                                      targetDate: tomorrowStr,
                                      productId: product.id,
                                      quantity: 1,
                                    )),
                                child: const Text('+ Tomorrow'),
                              ),
                              const SizedBox(width: 4),
                              ElevatedButton(
                                onPressed: () {
                                  final bloc = context.read<ConsumerBloc>();
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => BlocProvider.value(
                                        value: bloc,
                                        child: SubscriptionPage(
                                          initialProduct: product,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(86, 36),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                ),
                                child: const Text('Subscribe'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }

  void _showAddonPicker(
      BuildContext context, ConsumerState state, String tomorrowStr) {
    final bloc = context.read<ConsumerBloc>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'One-time Add-on for $tomorrowStr',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.navyBlue,
              ),
            ),
            const SizedBox(height: 12),
            ...state.products.where((p) => p.isActive).take(5).map(
                  (p) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ProductAvatar(category: p.category, size: 40),
                    title: Text('${p.name} (${p.unit})'),
                    subtitle: Text('₹${p.price.toInt()}'),
                    trailing: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        bloc.add(ConsumerAddonAdded(
                          targetDate: tomorrowStr,
                          productId: p.id,
                          quantity: 1,
                        ));
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(70, 36),
                      ),
                      child: const Text('Add 1'),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
