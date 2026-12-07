import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/repositories/dairy_repository.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/admin_bloc.dart';
import 'admin_dashboard_page.dart';
import 'admin_more_page.dart';
import 'customers_page.dart';
import 'manage_products_page.dart';
import 'tomorrows_demand_page.dart';

class AdminShellPage extends StatefulWidget {
  const AdminShellPage({super.key, required this.user});
  final UserProfile user;

  @override
  State<AdminShellPage> createState() => _AdminShellPageState();
}

class _AdminShellPageState extends State<AdminShellPage> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          AdminBloc(context.read<DairyRepository>())..add(const AdminStarted()),
      child: BlocListener<AdminBloc, AdminState>(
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
            context.read<AdminBloc>().add(const AdminClearFeedback());
          }
        },
        child: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Logout',
              onPressed: () => showLogoutConfirmationDialog(context),
            ),
            title: Text(
              ['Admin Panel', 'Manage Products', 'Customers', 'Operations'][_tabIndex],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.inventory_rounded),
                tooltip: "Tomorrow's Demand",
                onPressed: () {
                  final bloc = context.read<AdminBloc>();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlocProvider.value(
                        value: bloc,
                        child: const TomorrowsDemandPage(),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              AdminDashboardPage(
                onOpenDemand: () {
                  final bloc = context.read<AdminBloc>();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlocProvider.value(
                        value: bloc,
                        child: const TomorrowsDemandPage(),
                      ),
                    ),
                  );
                },
              ),
              const ManageProductsPage(),
              CustomersPage(adminUid: widget.user.uid),
              const AdminMorePage(),
            ],
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _tabIndex,
            onTap: (idx) => setState(() => _tabIndex = idx),
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.dashboard_rounded),
                label: 'Dashboard',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.local_drink_outlined),
                label: 'Products',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.people_outline_rounded),
                label: 'Customers',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.tune_rounded),
                label: 'More',
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
