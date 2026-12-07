import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/services/ist_clock.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/admin_bloc.dart';

class TomorrowsDemandPage extends StatelessWidget {
  const TomorrowsDemandPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Tomorrow's Demand")),
      body: BlocBuilder<AdminBloc, AdminState>(
        builder: (context, state) {
          final demand = state.demandSheet;
          if (demand == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final cutoffLabel = IstClock.formatTimeLabel(
            state.settings.cutoffHourIst,
            state.settings.cutoffMinuteIst,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Date selector matching wireframe
              Card(
                child: ListTile(
                  leading: const Icon(Icons.calendar_today_rounded,
                      color: AppColors.navyBlue),
                  title: Text(
                    demand.targetDate,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navyBlue,
                    ),
                  ),
                  subtitle: const Text('Procurement & Packing Sheet'),
                  trailing: const Icon(Icons.edit_calendar_rounded),
                  onTap: () async {
                    final initial =
                        DateTime.parse('${demand.targetDate}T00:00:00');
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: initial,
                      firstDate:
                          DateTime.now().subtract(const Duration(days: 7)),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                    );
                    if (picked != null && context.mounted) {
                      context.read<AdminBloc>().add(
                            AdminDemandDateChanged(IstClock.formatDate(picked)),
                          );
                    }
                  },
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: demand.lines.isEmpty
                      ? const Text('No scheduled demand for this date.')
                      : Column(
                          children: demand.lines
                              .map(
                                (line) => Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              line.productName,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.navyBlue,
                                              ),
                                            ),
                                            Text(
                                              '${line.productUnit} • Est. ₹${line.estimatedRevenue.toInt()}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${line.totalQuantity} units',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.navyBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              InfoBanner(
                icon: demand.isLocked
                    ? Icons.lock_rounded
                    : Icons.lock_open_rounded,
                message: demand.isLocked
                    ? 'Locked (after $cutoffLabel cutoff)'
                    : 'Locked after $cutoffLabel today',
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {
                  final csv = StringBuffer(
                      'Date,Product,Unit,TotalUnits,EstimatedRevenueINR\n');
                  for (final line in demand.lines) {
                    csv.writeln(
                      '${demand.targetDate},"${line.productName}","${line.productUnit}",${line.totalQuantity},${line.estimatedRevenue.toInt()}',
                    );
                  }
                  Clipboard.setData(ClipboardData(text: csv.toString()));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Demand CSV copied to clipboard!'),
                      backgroundColor: AppColors.navyBlue,
                    ),
                  );
                },
                icon: const Icon(Icons.download_rounded),
                label: const Text('Export Demand Sheet (CSV)'),
              ),
            ],
          );
        },
      ),
    );
  }
}
