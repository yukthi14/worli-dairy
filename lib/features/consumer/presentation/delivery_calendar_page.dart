import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/models.dart';
import '../../../core/services/ist_clock.dart';
import '../bloc/consumer_bloc.dart';

class DeliveryCalendarPage extends StatefulWidget {
  const DeliveryCalendarPage({super.key});

  @override
  State<DeliveryCalendarPage> createState() => _DeliveryCalendarPageState();
}

class _DeliveryCalendarPageState extends State<DeliveryCalendarPage> {
  late DateTime _visibleMonth;
  late String _selectedDateStr;

  @override
  void initState() {
    super.initState();
    final nowIst = IstClock.nowIst();
    _visibleMonth = DateTime(nowIst.year, nowIst.month, 1);
    _selectedDateStr = IstClock.formatDate(nowIst);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConsumerBloc, ConsumerState>(
      builder: (context, state) {
        final byDate = <String, DeliveryStop>{
          for (final d in state.deliveries) d.deliveryDate: d,
        };
        final daysInMonth =
            DateUtils.getDaysInMonth(_visibleMonth.year, _visibleMonth.month);
        final firstWeekdayOffset = _visibleMonth.weekday % 7; // Sun = 0 .. Sat = 6
        final selectedDelivery = byDate[_selectedDateStr];
        final canModifySelected =
            IstClock.canModifyDate(_selectedDateStr, state.settings);

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () => setState(() {
                            _visibleMonth = DateTime(
                                _visibleMonth.year, _visibleMonth.month - 1, 1);
                          }),
                        ),
                        Text(
                          DateFormat('MMMM yyyy').format(_visibleMonth),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: () => setState(() {
                            _visibleMonth = DateTime(
                                _visibleMonth.year, _visibleMonth.month + 1, 1);
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                          .map((d) => SizedBox(
                                width: 38,
                                child: Text(
                                  d,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 4,
                      ),
                      itemCount: firstWeekdayOffset + daysInMonth,
                      itemBuilder: (context, index) {
                        if (index < firstWeekdayOffset) {
                          return const SizedBox.shrink();
                        }
                        final day = index - firstWeekdayOffset + 1;
                        final dateStr =
                            '${_visibleMonth.year.toString().padLeft(4, '0')}-${_visibleMonth.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                        final stop = byDate[dateStr];
                        final isSelected = _selectedDateStr == dateStr;

                        Color? fillColor;
                        Color textColor = AppColors.navyBlue;
                        if (isSelected) {
                          fillColor = AppColors.navyBlue;
                          textColor = AppColors.white;
                        } else if (stop != null) {
                          switch (stop.status) {
                            case DeliveryStatus.delivered:
                              fillColor = AppColors.successGreen;
                              textColor = AppColors.white;
                              break;
                            case DeliveryStatus.skipped:
                              fillColor = AppColors.warningAmber;
                              textColor = AppColors.white;
                              break;
                            case DeliveryStatus.notDelivered:
                              fillColor = AppColors.errorRed;
                              textColor = AppColors.white;
                              break;
                            case DeliveryStatus.pending:
                              fillColor = AppColors.lightBlue;
                              break;
                          }
                        }

                        return GestureDetector(
                          onTap: () =>
                              setState(() => _selectedDateStr = dateStr),
                          child: Center(
                            child: Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: fillColor,
                                shape: BoxShape.circle,
                                border: isSelected
                                    ? Border.all(
                                        color: AppColors.navyBlue, width: 2)
                                    : null,
                              ),
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _LegendDot(
                            color: AppColors.successGreen, label: 'Delivered'),
                        _LegendDot(
                            color: AppColors.warningAmber, label: 'Skipped'),
                        _LegendDot(
                            color: AppColors.errorRed, label: 'Not Delivered'),
                      ],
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
                      'Details for $_selectedDateStr',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyBlue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (selectedDelivery == null)
                      const Text('No scheduled delivery on this date.')
                    else ...[
                      Text(
                        'Status: ${selectedDelivery.status.name.toUpperCase()}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      if (selectedDelivery.items.isNotEmpty)
                        ...selectedDelivery.items.map(
                          (item) => Text(
                              '• ${item.productName} (${item.productUnit}) x${item.quantity} — ₹${(item.unitPrice * item.quantity).toInt()}'),
                        ),
                      if (selectedDelivery.notDeliveredReason != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Reason: ${selectedDelivery.notDeliveredReason!.label}',
                            style: const TextStyle(color: AppColors.errorRed),
                          ),
                        ),
                      if (selectedDelivery.proofTimestampIst != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Proof: ${selectedDelivery.proofTimestampIst}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (canModifySelected)
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => context
                                    .read<ConsumerBloc>()
                                    .add(ConsumerSkipDateToggled(
                                      targetDate: _selectedDateStr,
                                      isSkipped: selectedDelivery.status !=
                                          DeliveryStatus.skipped,
                                    )),
                                child: Text(
                                  selectedDelivery.status ==
                                          DeliveryStatus.skipped
                                      ? 'Restore Delivery'
                                      : 'Skip This Day',
                                ),
                              ),
                            ),
                          if (selectedDelivery.status ==
                                  DeliveryStatus.delivered ||
                              selectedDelivery.status ==
                                  DeliveryStatus.notDelivered) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _showComplaintDialog(
                                    context, selectedDelivery),
                                icon: const Icon(Icons.report_problem_outlined,
                                    size: 18),
                                label: const Text('Raise Complaint'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showComplaintDialog(BuildContext context, DeliveryStop stop) {
    String category = 'spoilt';
    String? photoPath;
    final descController = TextEditingController();
    final bloc = context.read<ConsumerBloc>();
    final picker = ImagePicker();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> pickPhoto(ImageSource source) async {
            final picked = await picker.pickImage(
              source: source,
              imageQuality: 70,
              maxWidth: 1200,
            );
            if (picked != null && ctx.mounted) {
              setState(() => photoPath = picked.path);
            }
          }

          return AlertDialog(
            title: const Text('Raise Delivery Complaint'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    items: const [
                      DropdownMenuItem(
                          value: 'spoilt', child: Text('Spoilt Milk')),
                      DropdownMenuItem(
                          value: 'leaked', child: Text('Leaked Pack')),
                      DropdownMenuItem(
                          value: 'missed_delivery',
                          child: Text('Missed Delivery')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => category = v);
                    },
                    decoration: const InputDecoration(labelText: 'Issue Type'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Describe the issue',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Attach Photo (optional)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined, size: 18),
                          label: const Text('Camera'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => pickPhoto(ImageSource.gallery),
                          icon:
                              const Icon(Icons.photo_library_outlined, size: 18),
                          label: const Text('Gallery'),
                        ),
                      ),
                    ],
                  ),
                  if (photoPath != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.lightBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          if (!kIsWeb)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.file(
                                File(photoPath!),
                                width: 36,
                                height: 36,
                                fit: BoxFit.cover,
                              ),
                            )
                          else
                            const Icon(Icons.image_outlined,
                                color: AppColors.navyBlue),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Photo attached',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navyBlue,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setState(() => photoPath = null),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  bloc.add(
                    ConsumerComplaintSubmitted(
                      deliveryId: stop.id,
                      deliveryDate: stop.deliveryDate,
                      category: category,
                      description: descController.text.trim().isEmpty
                          ? 'Quality issue reported by customer.'
                          : descController.text.trim(),
                      photoUrl: photoPath,
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Submit'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
