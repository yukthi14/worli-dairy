import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../bloc/admin_bloc.dart';
import 'admin_settings_page.dart';
import 'offers_reports_page.dart';
import 'riders_routes_page.dart';
import 'tomorrows_demand_page.dart';

class AdminMorePage extends StatelessWidget {
  const AdminMorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<AdminBloc>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _AdminNavCard(
          icon: Icons.inventory_2_rounded,
          title: "Tomorrow's Demand",
          subtitle: 'Procurement & packing sheet locked after 8 PM IST',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => BlocProvider.value(
                value: bloc,
                child: const TomorrowsDemandPage(),
              ),
            ),
          ),
        ),
        _AdminNavCard(
          icon: Icons.local_offer_rounded,
          title: 'Offers, Reports & Complaints',
          subtitle: 'Create offers, view revenue, resolve & refund complaints',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => BlocProvider.value(
                value: bloc,
                child: const AdminOffersReportsPage(),
              ),
            ),
          ),
        ),
        _AdminNavCard(
          icon: Icons.delivery_dining_rounded,
          title: 'Riders & Route Assignment',
          subtitle: 'Add riders and assign customers to morning routes',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => BlocProvider.value(
                value: bloc,
                child: const RidersRoutesPage(),
              ),
            ),
          ),
        ),
        _AdminNavCard(
          icon: Icons.settings_rounded,
          title: 'Cutoff & Lockout Settings',
          subtitle: 'Configure 8:00 PM IST cutoff & 7:00 AM IST rider lockout',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => BlocProvider.value(
                value: bloc,
                child: const AdminSettingsPage(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AdminNavCard extends StatelessWidget {
  const _AdminNavCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(14),
          leading: CircleAvatar(
            backgroundColor: AppColors.lightBlue,
            child: Icon(icon, color: AppColors.navyBlue),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.navyBlue,
            ),
          ),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right_rounded,
              color: AppColors.navyBlue),
          onTap: onTap,
        ),
      ),
    );
  }
}
