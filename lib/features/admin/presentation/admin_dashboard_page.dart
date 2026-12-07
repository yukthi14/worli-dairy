import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/delivery_stop.dart';
import '../../../core/services/ist_clock.dart';
import '../bloc/admin_bloc.dart';

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key, required this.onOpenDemand});
  final VoidCallback onOpenDemand;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminBloc, AdminState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        final today = state.todayDeliveries
            .where((d) => d.status != DeliveryStatus.skipped)
            .toList();
        final delivered =
            today.where((d) => d.status == DeliveryStatus.delivered).length;
        final notDelivered =
            today.where((d) => d.status == DeliveryStatus.notDelivered).length;
        final pending =
            today.where((d) => d.status == DeliveryStatus.pending).length;
        final total = today.length;
        final rate = total == 0 ? 100 : ((delivered / total) * 100).round();

        // Build 7-day bar chart data
        final todayStr = IstClock.todayDateStr();
        final chartDays = List.generate(7, (idx) {
          final dStr = IstClock.addDays(todayStr, idx - 6);
          final dayStops = state.deliveries
              .where((d) =>
                  d.deliveryDate == dStr && d.status != DeliveryStatus.skipped)
              .toList();
          final delCount = dayStops
              .where((d) => d.status == DeliveryStatus.delivered)
              .length;
          final pendCount =
              dayStops.where((d) => d.status == DeliveryStatus.pending).length;
          final dt = DateTime.parse('${dStr}T00:00:00Z');
          const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
          return (
            names[dt.weekday - 1],
            delCount,
            pendCount,
            dayStops.length
          );
        });

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Text(
                  'Dashboard',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyBlue,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onOpenDemand,
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: const Text("Tomorrow's Demand"),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Hero metric card at top
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.navyBlue,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Morning Fulfillment Rate (Before 7 AM IST)',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$rate% • $pending Pending',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.verified_rounded,
                      color: AppColors.white, size: 32),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // 3 KPI Cards matching wireframe (Total Orders, Delivered, Not Delivered)
            _KpiCard(
              icon: Icons.inventory_2_rounded,
              iconBg: AppColors.lightBlue,
              iconColor: AppColors.navyBlue,
              label: 'Total Orders Today',
              value: '$total',
              subLabel: '$pending pending',
            ),
            const SizedBox(height: 10),
            _KpiCard(
              icon: Icons.check_circle_rounded,
              iconBg: AppColors.successBg,
              iconColor: AppColors.successGreen,
              label: 'Delivered',
              value: '$delivered',
              subLabel: '$rate% complete',
            ),
            const SizedBox(height: 10),
            _KpiCard(
              icon: Icons.cancel_rounded,
              iconBg: AppColors.errorBg,
              iconColor: AppColors.errorRed,
              label: 'Not Delivered',
              value: '$notDelivered',
              subLabel: 'Zero wallet charge',
            ),
            const SizedBox(height: 14),
            // Delivery Trend Chart matching wireframe
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Delivery Trend',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: onOpenDemand,
                          child: const Text('Demand Sheet >'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 130,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: chartDays.map((d) {
                          final maxTotal = chartDays
                              .map((e) => e.$4)
                              .fold<int>(1, (a, b) => a > b ? a : b);
                          final barH = (d.$4 / maxTotal) * 86;
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                width: 22,
                                height: barH < 8 ? 8 : barH,
                                decoration: BoxDecoration(
                                  color: d.$2 > 0
                                      ? AppColors.navyBlue
                                      : AppColors.lightBlueBorder,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                d.$1,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Live Route Status per Rider
            const Text(
              "Today's Rider Route Status",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.navyBlue,
              ),
            ),
            const SizedBox(height: 8),
            ...state.riders.map((rider) {
              final rStops =
                  today.where((d) => d.riderId == rider.uid).toList();
              final rDel = rStops
                  .where((d) => d.status == DeliveryStatus.delivered)
                  .length;
              final rPend = rStops
                  .where((d) => d.status == DeliveryStatus.pending)
                  .length;
              final rMiss = rStops
                  .where((d) => d.status == DeliveryStatus.notDelivered)
                  .length;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.lightBlue,
                      child: Icon(Icons.delivery_dining_rounded,
                          color: AppColors.navyBlue),
                    ),
                    title: Text(
                      rider.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(rider.neighborhood),
                    trailing: Text(
                      '✓ $rDel  •  ⏳ $rPend  •  ✕ $rMiss',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: AppColors.navyBlue,
                      ),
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

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.subLabel,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String subLabel;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navyBlue,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              subLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: iconColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
