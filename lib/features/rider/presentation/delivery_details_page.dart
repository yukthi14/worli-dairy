import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/delivery_stop.dart';
import '../../../core/services/ist_clock.dart';
import '../bloc/rider_bloc.dart';
import 'delivery_proof_page.dart';
import 'navigation_page.dart';

class DeliveryDetailsPage extends StatefulWidget {
  const DeliveryDetailsPage({super.key, required this.stopId});
  final String stopId;

  @override
  State<DeliveryDetailsPage> createState() => _DeliveryDetailsPageState();
}

class _DeliveryDetailsPageState extends State<DeliveryDetailsPage> {
  int _bottlesCollected = 0;
  final _codController = TextEditingController(text: '0');

  @override
  void dispose() {
    _codController.dispose();
    super.dispose();
  }

  Future<(double, double)> _resolveGps(DeliveryStop stop) async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            timeLimit: Duration(seconds: 3),
          ),
        );
        return (pos.latitude, pos.longitude);
      }
    } catch (_) {}
    return (stop.lat, stop.lng);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RiderBloc, RiderState>(
      listenWhen: (prev, curr) =>
          curr.lastProofStop != null && prev.lastProofStop != curr.lastProofStop,
      listener: (context, state) {
        final proof = state.lastProofStop;
        if (proof == null) return;
        final bloc = context.read<RiderBloc>();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => BlocProvider.value(
              value: bloc,
              child: DeliveryProofPage(stop: proof),
            ),
          ),
        );
      },
      builder: (context, state) {
        final stop = state.effectiveStops.firstWhere(
          (s) => s.id == widget.stopId,
          orElse: () => state.effectiveStops.first,
        );
        final isLocked = IstClock.isAfterLockout(state.settings);
        final isPending = stop.status == DeliveryStatus.pending;

        return Scaffold(
          appBar: AppBar(title: const Text('Delivery Details')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Doorstep photo / house card matching wireframe
              Container(
                height: 140,
                decoration: BoxDecoration(
                  color: AppColors.navyBlue,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.door_front_door_rounded,
                          size: 48, color: AppColors.white),
                      const SizedBox(height: 8),
                      Text(
                        stop.neighborhood,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stop.address,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${stop.customerName} • ${stop.customerPhone}',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const Divider(height: 24),
                      const Text(
                        'Items',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...stop.items.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${item.productName} ${item.productUnit}'),
                              Text(
                                'x${item.quantity}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navyBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 24),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.home_outlined,
                                color: AppColors.navyBlue),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Instructions',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    stop.deliveryInstructions,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navyBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => NavigationPage(stop: stop),
                            ),
                          );
                        },
                        icon: const Icon(Icons.navigation_rounded),
                        label: const Text('Navigate to Stop'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (isPending) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Empty Glass Bottles Collected',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            IconButton(
                              onPressed: _bottlesCollected > 0
                                  ? () => setState(() => _bottlesCollected--)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text(
                              '$_bottlesCollected',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16),
                            ),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _bottlesCollected++),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _codController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'COD Cash Collected (₹, optional)',
                            prefixText: '₹ ',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: (isLocked || state.isBusy)
                      ? null
                      : () async {
                          final bloc = context.read<RiderBloc>();
                          final coords = await _resolveGps(stop);
                          bloc.add(
                            RiderStopMarkedDelivered(
                              stop: stop,
                              proofLat: coords.$1,
                              proofLng: coords.$2,
                              bottlesCollected: _bottlesCollected,
                              codCollected:
                                  double.tryParse(_codController.text) ?? 0,
                            ),
                          );
                        },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    isLocked ? 'Locked After 7:00 AM IST' : 'Mark Delivered',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: (isLocked || state.isBusy)
                      ? null
                      : () => _showNotDeliveredReasons(context, stop),
                  icon: const Icon(Icons.close_rounded, color: AppColors.errorRed),
                  label: const Text(
                    'Not Delivered',
                    style: TextStyle(color: AppColors.errorRed),
                  ),
                ),
              ] else
                Card(
                  child: ListTile(
                    leading: Icon(
                      stop.status == DeliveryStatus.delivered
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: stop.status == DeliveryStatus.delivered
                          ? AppColors.successGreen
                          : AppColors.errorRed,
                    ),
                    title: Text('Status: ${stop.status.name.toUpperCase()}'),
                    subtitle: Text(
                      stop.proofTimestampIst ??
                          stop.notDeliveredReason?.label ??
                          '',
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showNotDeliveredReasons(BuildContext context, DeliveryStop stop) {
    final bloc = context.read<RiderBloc>();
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
              'Select Reason (Customer Not Charged)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.navyBlue,
              ),
            ),
            const SizedBox(height: 12),
            ...[
              NotDeliveredReason.customerUnavailable,
              NotDeliveredReason.gateLocked,
              NotDeliveredReason.addressNotFound,
            ].map(
              (r) => ListTile(
                leading: const Icon(Icons.report_gmailerrorred_rounded,
                    color: AppColors.errorRed),
                title: Text(r.label),
                onTap: () {
                  Navigator.pop(ctx);
                  bloc.add(
                    RiderStopMarkedNotDelivered(stop: stop, reason: r),
                  );
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
