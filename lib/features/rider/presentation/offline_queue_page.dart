import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../bloc/rider_bloc.dart';

class OfflineQueuePage extends StatelessWidget {
  const OfflineQueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navyBlue,
      appBar: AppBar(
        title: const Text('Offline Support'),
        backgroundColor: AppColors.navyBlueDark,
      ),
      body: BlocBuilder<RiderBloc, RiderState>(
        builder: (context, state) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      state.isOffline
                          ? Icons.wifi_off_rounded
                          : Icons.cloud_done_rounded,
                      size: 56,
                      color: AppColors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  state.isOffline ? "You're Offline" : "Connection Online",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Actions will sync once connection is back without duplicate charges.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13.5),
                ),
                const SizedBox(height: 20),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.schedule_rounded,
                        color: AppColors.navyBlue),
                    title: const Text(
                      'Queued Actions',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${state.queuedActions.length} pending'),
                    trailing: Switch(
                      value: state.simulatedOffline,
                      onChanged: (_) => context
                          .read<RiderBloc>()
                          .add(const RiderSimulatedOfflineToggled()),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: state.queuedActions.isEmpty
                      ? const Center(
                          child: Text(
                            'No pending offline actions in queue.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        )
                      : ListView.builder(
                          itemCount: state.queuedActions.length,
                          itemBuilder: (ctx, i) {
                            final act = state.queuedActions[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Card(
                                child: ListTile(
                                  title: Text(act.customerName),
                                  subtitle: Text(
                                    '${act.status.name.toUpperCase()} • ${act.capturedAtIso}\nKey: ${act.actionId}',
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                ElevatedButton.icon(
                  onPressed: (state.queuedActions.isEmpty ||
                          state.isOffline ||
                          state.isBusy)
                      ? null
                      : () => context
                          .read<RiderBloc>()
                          .add(const RiderSyncQueuedRequested()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.navyBlue,
                  ),
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sync Queued Actions Now'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
