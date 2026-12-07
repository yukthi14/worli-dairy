import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/models.dart';
import '../../../core/repositories/dairy_repository.dart';
import '../../../core/services/ist_clock.dart';
import '../../../core/services/offline_queue_service.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/rider_bloc.dart';
import 'delivery_details_page.dart';
import 'navigation_page.dart';
import 'offline_queue_page.dart';

class RiderHomePage extends StatefulWidget {
  const RiderHomePage({super.key, required this.user});
  final UserProfile user;

  @override
  State<RiderHomePage> createState() => _RiderHomePageState();
}

class _RiderHomePageState extends State<RiderHomePage> {
  bool _showLoadSummary = false;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => RiderBloc(
        context.read<DairyRepository>(),
        context.read<OfflineQueueService>(),
      )..add(RiderStarted(widget.user.uid, initialRider: widget.user)),
      child: BlocConsumer<RiderBloc, RiderState>(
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
            context.read<RiderBloc>().add(const RiderClearFeedback());
          }
        },
        builder: (context, state) {
          final stops = state.effectiveStops;
          final isLocked = IstClock.isAfterLockout(state.settings);
          final pendingCount =
              stops.where((s) => s.status == DeliveryStatus.pending).length;

          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.logout_rounded),
                tooltip: 'Logout',
                onPressed: () => showLogoutConfirmationDialog(context),
              ),
              title: const Text("Today's Route"),
              actions: [
                GestureDetector(
                  onTap: () {
                    final bloc = context.read<RiderBloc>();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => BlocProvider.value(
                          value: bloc,
                          child: const OfflineQueuePage(),
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Center(
                      child: StatusPill(
                        label: state.isOffline
                            ? 'Offline (${state.queuedActions.length})'
                            : 'Online',
                        backgroundColor: state.isOffline
                            ? AppColors.warningBg
                            : AppColors.successBg,
                        textColor: state.isOffline
                            ? const Color(0xFFB45309)
                            : AppColors.successGreen,
                        icon: state.isOffline
                            ? Icons.wifi_off_rounded
                            : Icons.circle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            // Top Metrics Bar (matches wireframe: Stops, Units, Est. Time)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 16, horizontal: 12),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _MetricCol(
                                      value: '${stops.length}',
                                      label: 'Stops',
                                    ),
                                    _MetricCol(
                                      value: '${state.totalUnits}',
                                      label: 'Units',
                                    ),
                                    _MetricCol(
                                      value: '~${stops.length * 4} min',
                                      label: 'Est. Time',
                                    ),
                                    _MetricCol(
                                      value: '${state.rider?.streakCount ?? 0}d',
                                      label: 'Streak',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            InfoBanner(
                              message: isLocked
                                  ? 'Delivery window locked (${IstClock.formatTimeLabel(state.settings.lockoutHourIst, state.settings.lockoutMinuteIst)}). Unmarked stops cannot be marked Delivered.'
                                  : 'Morning window open ($pendingCount pending). Locks at ${IstClock.formatTimeLabel(state.settings.lockoutHourIst, state.settings.lockoutMinuteIst)}.',
                              icon: isLocked
                                  ? Icons.lock_clock_rounded
                                  : Icons.schedule_rounded,
                              backgroundColor: isLocked
                                  ? AppColors.errorBg
                                  : AppColors.lightBlue,
                              textColor: isLocked
                                  ? AppColors.errorRed
                                  : AppColors.navyBlue,
                            ),
                            const SizedBox(height: 12),
                            // Map preview for the active / next stop
                            if (stops.isNotEmpty) ...[
                              Builder(
                                builder: (ctx) {
                                  final focusStop = stops.firstWhere(
                                    (s) => s.status == DeliveryStatus.pending,
                                    orElse: () => stops.first,
                                  );
                                  return RouteMapPreviewCard(
                                    stop: focusStop,
                                    height: 165,
                                    onTap: () => Navigator.of(ctx).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            NavigationPage(stop: focusStop),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                            ],
                            // Load summary at shift start
                            Card(
                              child: Column(
                                children: [
                                  ListTile(
                                    leading: const Icon(
                                      Icons.inventory_2_rounded,
                                      color: AppColors.navyBlue,
                                    ),
                                    title: const Text(
                                      'Hub Load Summary',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                    subtitle: Text(
                                      '${state.totalUnits} total units to pick up',
                                    ),
                                    trailing: Icon(
                                      _showLoadSummary
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                    ),
                                    onTap: () => setState(() =>
                                        _showLoadSummary = !_showLoadSummary),
                                  ),
                                  if (_showLoadSummary)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 0, 16, 14),
                                      child: Column(
                                        children: state.loadSummary.entries
                                            .map(
                                              (e) => Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 4),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(e.key),
                                                    Text(
                                                      'x${e.value}',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color:
                                                            AppColors.navyBlue,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (stops.isEmpty)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                    'No active stops assigned for today.',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              )
                            else
                              ...List.generate(stops.length, (i) {
                                final stop = stops[i];
                                final isDone =
                                    stop.status == DeliveryStatus.delivered;
                                final isMissed =
                                    stop.status == DeliveryStatus.notDelivered;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Card(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () {
                                        final bloc = context.read<RiderBloc>();
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => BlocProvider.value(
                                              value: bloc,
                                              child: DeliveryDetailsPage(
                                                stopId: stop.id,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor: isDone
                                                  ? AppColors.successGreen
                                                  : (isMissed
                                                      ? AppColors.errorRed
                                                      : AppColors.navyBlue),
                                              radius: 16,
                                              child: Text(
                                                '${i + 1}',
                                                style: const TextStyle(
                                                  color: AppColors.white,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    stop.address,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: AppColors.navyBlue,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${stop.customerName} • ${stop.items.map((it) => '${it.productName} x${it.quantity}').join(', ')}',
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                      color: AppColors
                                                          .textSecondary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      StatusPill(
                                                        label: isDone
                                                            ? 'Delivered'
                                                            : (isMissed
                                                                ? 'Not Delivered'
                                                                : 'Pending'),
                                                        backgroundColor: isDone
                                                            ? AppColors
                                                                .successBg
                                                            : (isMissed
                                                                ? AppColors
                                                                    .errorBg
                                                                : AppColors
                                                                    .lightBlue),
                                                        textColor: isDone
                                                            ? AppColors
                                                                .successGreen
                                                            : (isMissed
                                                                ? AppColors
                                                                    .errorRed
                                                                : AppColors
                                                                    .navyBlue),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Flexible(
                                                        child: Text(
                                                          stop.deliveryInstructions,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 11,
                                                            color: AppColors
                                                                .textSecondary,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            // Quick Google Maps button
                                            IconButton(
                                              icon: const Icon(
                                                Icons.directions_rounded,
                                                color: AppColors.navyBlue,
                                                size: 20,
                                              ),
                                              tooltip: 'Open in Google Maps',
                                              onPressed: () =>
                                                  openStopInMaps(context, stop),
                                            ),
                                            // Quick reorder up button
                                            if (i > 0)
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.arrow_upward_rounded,
                                                  size: 18,
                                                ),
                                                tooltip: 'Move stop up',
                                                onPressed: () {
                                                  final ids = stops
                                                      .map((s) => s.id)
                                                      .toList();
                                                  final moved = ids.removeAt(i);
                                                  ids.insert(i - 1, moved);
                                                  context
                                                      .read<RiderBloc>()
                                                      .add(RiderStopsReordered(
                                                          ids));
                                                },
                                              ),
                                            const Icon(
                                              Icons.chevron_right_rounded,
                                              color: AppColors.navyBlue,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                      // Bottom CTA bar
                      Container(
                        color: AppColors.white,
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                        child: Row(
                          children: [
                            if (state.queuedActions.isNotEmpty) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    final bloc = context.read<RiderBloc>();
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => BlocProvider.value(
                                          value: bloc,
                                          child: const OfflineQueuePage(),
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.sync_rounded),
                                  label: Text(
                                      'Queue (${state.queuedActions.length})'),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              flex: 2,
                              child: ElevatedButton(
                                onPressed: stops.isEmpty
                                    ? null
                                    : () {
                                        final nextStop = stops.firstWhere(
                                          (s) =>
                                              s.status ==
                                              DeliveryStatus.pending,
                                          orElse: () => stops.first,
                                        );
                                        final bloc = context.read<RiderBloc>();
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => BlocProvider.value(
                                              value: bloc,
                                              child: DeliveryDetailsPage(
                                                stopId: nextStop.id,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                child: const Text('Start Route'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _MetricCol extends StatelessWidget {
  const _MetricCol({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.navyBlue,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
