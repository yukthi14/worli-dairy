import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/repositories/dairy_repository.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/consumer_bloc.dart';
import 'consumer_home_page.dart';
import 'consumer_profile_page.dart';
import 'delivery_calendar_page.dart';
import 'offers_rewards_page.dart';
import 'wallet_page.dart';

class ConsumerShellPage extends StatefulWidget {
  const ConsumerShellPage({super.key, required this.user});
  final UserProfile user;

  @override
  State<ConsumerShellPage> createState() => _ConsumerShellPageState();
}

class _ConsumerShellPageState extends State<ConsumerShellPage> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ConsumerBloc(context.read<DairyRepository>())
        ..add(ConsumerStarted(widget.user.uid, initialUser: widget.user)),
      child: BlocListener<ConsumerBloc, ConsumerState>(
        listenWhen: (prev, curr) => curr.feedbackMessage != null,
        listener: (context, state) {
          if (state.feedbackMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.feedbackMessage!),
                backgroundColor:
                    state.isError ? AppColors.errorRed : AppColors.navyBlue,
              ),
            );
            context.read<ConsumerBloc>().add(const ConsumerClearTransient());
          }
        },
        child: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.menu_rounded),
              onPressed: () => _showQuickMenu(context),
            ),
            title: Text(
              ['Home', 'Delivery Calendar', 'Offers & Rewards', 'Profile'][_tabIndex],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.account_balance_wallet_outlined),
                tooltip: 'Wallet',
                onPressed: () {
                  final bloc = context.read<ConsumerBloc>();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlocProvider.value(
                        value: bloc,
                        child: const WalletPage(),
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded),
                onPressed: () => _showNotificationsSheet(context),
              ),
              IconButton(
                icon: const Icon(Icons.logout_rounded),
                tooltip: 'Logout',
                onPressed: () => showLogoutConfirmationDialog(context),
              ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              ConsumerHomePage(
                onOpenWallet: () {
                  final bloc = context.read<ConsumerBloc>();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlocProvider.value(
                        value: bloc,
                        child: const WalletPage(),
                      ),
                    ),
                  );
                },
                onOpenOffersTab: () => setState(() => _tabIndex = 2),
              ),
              const DeliveryCalendarPage(),
              OffersRewardsPage(
                onOpenWallet: () {
                  final bloc = context.read<ConsumerBloc>();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlocProvider.value(
                        value: bloc,
                        child: const WalletPage(),
                      ),
                    ),
                  );
                },
              ),
              const ConsumerProfilePage(),
            ],
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _tabIndex,
            onTap: (idx) => setState(() => _tabIndex = idx),
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.calendar_month_rounded),
                label: 'Calendar',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.local_offer_rounded),
                label: 'Offers',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_outline_rounded),
                label: 'Profile',
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  void _showQuickMenu(BuildContext context) {
    final bloc = context.read<ConsumerBloc>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_rounded,
                  color: AppColors.navyBlue),
              title: const Text('Wallet & Razorpay Recharge'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BlocProvider.value(
                      value: bloc,
                      child: const WalletPage(),
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppColors.errorRed),
              title: const Text('Logout'),
              onTap: () {
                Navigator.pop(ctx);
                showLogoutConfirmationDialog(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationsSheet(BuildContext context) {
    final deliveries = context.read<ConsumerBloc>().state.deliveries.take(4).toList();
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
            const Text(
              'Recent Delivery Updates',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.navyBlue,
              ),
            ),
            const SizedBox(height: 12),
            if (deliveries.isEmpty)
              const Text('No notifications yet.')
            else
              ...deliveries.map(
                (d) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.notifications_active_rounded,
                    color: AppColors.navyBlue,
                  ),
                  title: Text('${d.deliveryDate} • ${d.status.name.toUpperCase()}'),
                  subtitle: Text(
                    d.items.isEmpty
                        ? 'Delivery skipped'
                        : d.items
                            .map((i) => '${i.productName} x${i.quantity}')
                            .join(', '),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
