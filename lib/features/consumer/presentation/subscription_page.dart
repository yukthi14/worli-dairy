import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/models.dart';
import '../../../core/services/ist_clock.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/consumer_bloc.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({
    super.key,
    this.existingSubscription,
    this.initialProduct,
  });

  final Subscription? existingSubscription;
  final Product? initialProduct;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  late String _productId;
  late int _quantity;
  late SubscriptionFrequency _frequency;
  late List<int> _weekdays;
  late String _startDate;
  String? _pauseStartDate;
  String? _pauseEndDate;
  late TextEditingController _instructionsController;

  static const _presetInstructions = [
    'Ring the bell',
    'Leave at the door',
    'Hang the bag on the gate',
  ];

  @override
  void initState() {
    super.initState();
    final sub = widget.existingSubscription;
    _productId = widget.initialProduct?.id ?? sub?.productId ?? 'prod_cow_milk';
    _quantity = sub?.quantity ?? 1;
    _frequency = sub?.frequency ?? SubscriptionFrequency.daily;
    _weekdays = List<int>.from(sub?.weekdays ?? const [1, 2, 3, 4, 5]);
    _startDate = sub?.startDate ?? IstClock.tomorrowDateStr();
    _pauseStartDate = sub?.pauseStartDate;
    _pauseEndDate = sub?.pauseEndDate;
    _instructionsController = TextEditingController(
      text: sub?.deliveryInstructions ?? 'Leave at the door',
    );
  }

  @override
  void dispose() {
    _instructionsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Subscription')),
      body: BlocConsumer<ConsumerBloc, ConsumerState>(
        listenWhen: (p, c) => !c.isBusy && p.isBusy && !c.isError,
        listener: (context, state) {
          Navigator.of(context).pop();
        },
        builder: (context, state) {
          final activeProducts =
              state.products.where((p) => p.isActive).toList();
          final selectedProduct = activeProducts.firstWhere(
            (p) => p.id == _productId,
            orElse: () => activeProducts.first,
          );
          final earliest = IstClock.earliestEffectiveDate(state.settings);
          final cutoffLabel = IstClock.formatTimeLabel(
            state.settings.cutoffHourIst,
            state.settings.cutoffMinuteIst,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Product Card (matches wireframe)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      ProductAvatar(
                        category: selectedProduct.category,
                        size: 64,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DropdownButton<String>(
                              value: selectedProduct.id,
                              underline: const SizedBox.shrink(),
                              isExpanded: true,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navyBlue,
                              ),
                              items: activeProducts
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p.id,
                                      child: Text(p.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _productId = v);
                              },
                            ),
                            Text(
                              selectedProduct.unit,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '₹${selectedProduct.price.toInt()}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navyBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Quantity stepper (matches wireframe)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Quantity',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navyBlue,
                            ),
                          ),
                          const Spacer(),
                          IconButton.filledTonal(
                            onPressed: _quantity > 1
                                ? () => setState(() => _quantity--)
                                : null,
                            icon: const Icon(Icons.remove),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              '$_quantity',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navyBlue,
                              ),
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: () => setState(() => _quantity++),
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Frequency',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _FreqChip(
                            label: 'Daily',
                            selected:
                                _frequency == SubscriptionFrequency.daily,
                            onTap: () => setState(
                                () => _frequency = SubscriptionFrequency.daily),
                          ),
                          const SizedBox(width: 8),
                          _FreqChip(
                            label: 'Alternate Days',
                            selected:
                                _frequency == SubscriptionFrequency.alternate,
                            onTap: () => setState(() =>
                                _frequency = SubscriptionFrequency.alternate),
                          ),
                          const SizedBox(width: 8),
                          _FreqChip(
                            label: 'Weekdays',
                            selected:
                                _frequency == SubscriptionFrequency.weekdays,
                            onTap: () => setState(() =>
                                _frequency = SubscriptionFrequency.weekdays),
                          ),
                        ],
                      ),
                      if (_frequency == SubscriptionFrequency.weekdays) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          children: const [
                            (1, 'M'),
                            (2, 'T'),
                            (3, 'W'),
                            (4, 'T'),
                            (5, 'F'),
                            (6, 'S'),
                            (7, 'S'),
                          ].map((entry) {
                            final isOn = _weekdays.contains(entry.$1);
                            return FilterChip(
                              label: Text(entry.$2),
                              selected: isOn,
                              selectedColor: AppColors.navyBlue,
                              labelStyle: TextStyle(
                                color:
                                    isOn ? AppColors.white : AppColors.navyBlue,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (v) {
                                setState(() {
                                  if (v) {
                                    _weekdays.add(entry.$1);
                                  } else if (_weekdays.length > 1) {
                                    _weekdays.remove(entry.$1);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Text(
                        'Start Date',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () async {
                          final initial = DateTime.parse('${_startDate}T00:00:00');
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: initial,
                            firstDate: DateTime.parse('${earliest}T00:00:00'),
                            lastDate:
                                DateTime.now().add(const Duration(days: 90)),
                          );
                          if (picked != null) {
                            setState(() {
                              _startDate = IstClock.formatDate(picked);
                            });
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlue,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.lightBlueBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded,
                                  size: 18, color: AppColors.navyBlue),
                              const SizedBox(width: 10),
                              Text(
                                _startDate,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navyBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Vacation / Pause range
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final range = await showDateRangePicker(
                                  context: context,
                                  firstDate:
                                      DateTime.parse('${earliest}T00:00:00'),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 120)),
                                );
                                if (range != null) {
                                  setState(() {
                                    _pauseStartDate =
                                        IstClock.formatDate(range.start);
                                    _pauseEndDate =
                                        IstClock.formatDate(range.end);
                                  });
                                }
                              },
                              icon: const Icon(Icons.beach_access_rounded),
                              label: Text(
                                _pauseStartDate != null
                                    ? 'Paused: $_pauseStartDate → $_pauseEndDate'
                                    : 'Pause for Vacation',
                              ),
                            ),
                          ),
                          if (_pauseStartDate != null)
                            IconButton(
                              onPressed: () => setState(() {
                                _pauseStartDate = null;
                                _pauseEndDate = null;
                              }),
                              icon: const Icon(Icons.close_rounded,
                                  color: AppColors.errorRed),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Delivery instructions
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Delivery Instructions',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _presetInstructions.map((preset) {
                          final active =
                              _instructionsController.text == preset;
                          return ChoiceChip(
                            label: Text(preset),
                            selected: active,
                            selectedColor: AppColors.navyBlue,
                            labelStyle: TextStyle(
                              color:
                                  active ? AppColors.white : AppColors.navyBlue,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                            onSelected: (_) => setState(
                                () => _instructionsController.text = preset),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _instructionsController,
                        decoration: const InputDecoration(
                          labelText: 'Custom note for rider',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              InfoBanner(
                message:
                    'Changes made after $cutoffLabel apply from the day after tomorrow ($earliest).',
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: state.isBusy
                    ? null
                    : () {
                        context.read<ConsumerBloc>().add(
                              ConsumerSubscriptionSaved(
                                subscriptionId: widget.existingSubscription?.id,
                                productId: selectedProduct.id,
                                quantity: _quantity,
                                frequency: _frequency,
                                weekdays: _weekdays,
                                startDate: _startDate,
                                deliveryInstructions:
                                    _instructionsController.text.trim(),
                                pauseStartDate: _pauseStartDate,
                                pauseEndDate: _pauseEndDate,
                              ),
                            );
                      },
                child: Text(
                  widget.existingSubscription != null
                      ? 'Update Subscription'
                      : 'Create Subscription',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FreqChip extends StatelessWidget {
  const _FreqChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.navyBlue : AppColors.lightBlue,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? AppColors.white : AppColors.navyBlue,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
