import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/models.dart';
import '../bloc/admin_bloc.dart';

class AdminOffersReportsPage extends StatefulWidget {
  const AdminOffersReportsPage({super.key});

  @override
  State<AdminOffersReportsPage> createState() => _AdminOffersReportsPageState();
}

class _AdminOffersReportsPageState extends State<AdminOffersReportsPage> {
  bool _showReports = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Offers & Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Create Offer',
            onPressed: () => _openOfferDialog(context, null),
          ),
        ],
      ),
      body: BlocBuilder<AdminBloc, AdminState>(
        builder: (context, state) {
          final delivered = state.deliveries
              .where((d) => d.status == DeliveryStatus.delivered)
              .toList();
          final notDelivered = state.deliveries
              .where((d) => d.status == DeliveryStatus.notDelivered)
              .toList();
          final totalRevenue =
              delivered.fold<double>(0, (s, d) => s + d.totalAmount);
          final notDeliveredRate = state.deliveries.isEmpty
              ? 0.0
              : (notDelivered.length / state.deliveries.length) * 100;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => setState(() => _showReports = false),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            !_showReports ? AppColors.navyBlue : AppColors.white,
                        foregroundColor:
                            !_showReports ? AppColors.white : AppColors.navyBlue,
                      ),
                      child: const Text('Offers'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => setState(() => _showReports = true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            _showReports ? AppColors.navyBlue : AppColors.white,
                        foregroundColor:
                            _showReports ? AppColors.white : AppColors.navyBlue,
                      ),
                      child: const Text('Reports & Complaints'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (!_showReports) ...[
                ...state.offers.map(
                  (offer) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    offer.title,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navyBlue,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: offer.isActive,
                                  activeThumbColor: AppColors.navyBlue,
                                  onChanged: (v) =>
                                      context.read<AdminBloc>().add(
                                            AdminOfferSaved(
                                                offer.copyWith(isActive: v)),
                                          ),
                                ),
                              ],
                            ),
                            Text(
                              '${offer.isActive ? "Active" : "Paused"} • Ends ${offer.endDate} • Limit ${offer.usageLimitPerCustomer}/customer',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.lightBlue,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${offer.usedCount}',
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.navyBlue,
                                          ),
                                        ),
                                        const Text(
                                          'Used',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.lightBlue,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '₹${offer.totalDiscountGiven.toInt()}',
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.navyBlue,
                                          ),
                                        ),
                                        const Text(
                                          'Discount',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: () => _openOfferDialog(context, offer),
                              child: const Text('Edit Offer'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // Daily Revenue & Not Delivered Rate matching wireframe area chart
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Daily Revenue (7-Day Delivered)',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              '₹${totalRevenue.toInt()}',
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navyBlue,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              '↑ 12%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.successGreen,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Missed: ${notDeliveredRate.toStringAsFixed(1)}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.errorRed,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 76,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _RevenueSparkPainter(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Complaint Queue',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyBlue,
                  ),
                ),
                const SizedBox(height: 8),
                if (state.complaints.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No complaints submitted.'),
                    ),
                  )
                else
                  ...state.complaints.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${c.customerName} • ${c.category.toUpperCase()}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navyBlue,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    c.status.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.status == 'open'
                                          ? AppColors.errorRed
                                          : AppColors.successGreen,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(c.description),
                              if (c.photoUrl != null &&
                                  c.photoUrl!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    if (!kIsWeb &&
                                        !c.photoUrl!.startsWith('http') &&
                                        File(c.photoUrl!).existsSync())
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: Image.file(
                                          File(c.photoUrl!),
                                          width: 44,
                                          height: 44,
                                          fit: BoxFit.cover,
                                        ),
                                      )
                                    else
                                      const Icon(
                                        Icons.photo_camera_back_outlined,
                                        size: 18,
                                        color: AppColors.navyBlue,
                                      ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'Customer photo attached',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.navyBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (c.status == 'open') ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            context.read<AdminBloc>().add(
                                                  AdminComplaintResolved(
                                                    complaintId: c.id,
                                                    refund: false,
                                                    refundAmount: 0,
                                                    adminNote:
                                                        'Resolved by support',
                                                  ),
                                                ),
                                        child: const Text('Resolve'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: () =>
                                            context.read<AdminBloc>().add(
                                                  AdminComplaintResolved(
                                                    complaintId: c.id,
                                                    refund: true,
                                                    refundAmount: 60,
                                                    adminNote:
                                                        'Full pack refund',
                                                  ),
                                                ),
                                        child: const Text('Refund ₹60'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  void _openOfferDialog(BuildContext context, Offer? existing) {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final valueCtrl = TextEditingController(
        text: existing != null ? existing.value.toInt().toString() : '100');
    final minCtrl = TextEditingController(
        text: existing?.minRechargeAmount?.toInt().toString() ?? '2000');
    final limitCtrl = TextEditingController(
        text: existing?.usageLimitPerCustomer.toString() ?? '1');
    var type = existing?.type ?? OfferType.bonusCredit;
    final bloc = context.read<AdminBloc>();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Create Offer' : 'Edit Offer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Offer Title'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<OfferType>(
                  initialValue: type,
                  items: OfferType.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.apiValue),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => type = v);
                  },
                  decoration: const InputDecoration(labelText: 'Offer Type'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: valueCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Value (₹ or Days)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: minCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Min Recharge Amount (₹)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: limitCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Usage Limit Per Customer'),
                ),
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
                final offer = Offer(
                  id: existing?.id ??
                      'off_${DateTime.now().millisecondsSinceEpoch}',
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  type: type,
                  value: double.tryParse(valueCtrl.text) ?? 100,
                  minRechargeAmount: double.tryParse(minCtrl.text),
                  startDate: existing?.startDate ?? '2026-01-01',
                  endDate: existing?.endDate ?? '2027-12-31',
                  usageLimitPerCustomer: int.tryParse(limitCtrl.text) ?? 1,
                  isActive: existing?.isActive ?? true,
                  usedCount: existing?.usedCount ?? 0,
                  totalDiscountGiven: existing?.totalDiscountGiven ?? 0,
                );
                bloc.add(AdminOfferSaved(offer));
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RevenueSparkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final points = [
      Offset(0, size.height * 0.72),
      Offset(size.width * 0.18, size.height * 0.65),
      Offset(size.width * 0.35, size.height * 0.45),
      Offset(size.width * 0.52, size.height * 0.55),
      Offset(size.width * 0.72, size.height * 0.28),
      Offset(size.width * 0.88, size.height * 0.36),
      Offset(size.width, size.height * 0.14),
    ];

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.navyBlue.withValues(alpha: 0.25),
          AppColors.lightBlue.withValues(alpha: 0.05),
        ],
      ).createShader(Offset.zero & size);

    final linePaint = Paint()
      ..color = AppColors.navyBlue
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(linePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
