import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/subscription.dart';
import '../../../core/models/user_profile.dart';
import '../bloc/admin_bloc.dart';

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.adminUid});
  final String adminUid;

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminBloc, AdminState>(
      builder: (context, state) {
        final filtered = state.customers.where((c) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return c.name.toLowerCase().contains(q) ||
              c.phone.contains(q) ||
              c.neighborhood.toLowerCase().contains(q);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search customers by name, phone, area...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                itemBuilder: (ctx, i) {
                  final customer = filtered[i];
                  final customerSubs = state.subscriptions
                      .where((s) =>
                          s.userId == customer.uid &&
                          s.status != SubscriptionStatus.cancelled)
                      .toList();
                  final subSummary = customerSubs.isEmpty
                      ? 'No active subscription'
                      : customerSubs
                          .map((s) =>
                              '${s.productName} ${s.productUnit} x${s.quantity} (${s.frequency.name}${s.status == SubscriptionStatus.paused ? ', paused' : ''})')
                          .join(', ');
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.lightBlue,
                          child: Text(
                            customer.name.substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.navyBlue,
                            ),
                          ),
                        ),
                        title: Text(
                          customer.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        subtitle: Text(
                          '${customer.phone} • ${customer.neighborhood}\n$subSummary\nStreak: ${customer.streakCount}d • Rider: ${customer.assignedRiderId ?? "Unassigned"}',
                        ),
                        isThreeLine: true,
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '₹${customer.walletBalance.toInt()}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navyBlue,
                              ),
                            ),
                            const Text(
                              'Adjust',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => _openWalletDialog(context, customer),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  void _openWalletDialog(BuildContext context, UserProfile customer) {
    bool isCredit = true;
    final amountCtrl = TextEditingController(text: '100');
    final reasonCtrl = TextEditingController();
    final bloc = context.read<AdminBloc>();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Wallet Adjustment: ${customer.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Credit (+)')),
                      selected: isCredit,
                      selectedColor: AppColors.successGreen,
                      labelStyle: TextStyle(
                        color: isCredit ? AppColors.white : AppColors.navyBlue,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => isCredit = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Debit (-)')),
                      selected: !isCredit,
                      selectedColor: AppColors.errorRed,
                      labelStyle: TextStyle(
                        color: !isCredit ? AppColors.white : AppColors.navyBlue,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => isCredit = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (₹)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Required Reason',
                  hintText: 'e.g. Goodwill credit for delayed delivery',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final amount = double.tryParse(amountCtrl.text) ?? 0;
                if (reasonCtrl.text.trim().isEmpty || amount <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Valid amount and reason are required.'),
                      backgroundColor: AppColors.errorRed,
                    ),
                  );
                  return;
                }
                bloc.add(
                  AdminWalletAdjusted(
                    userId: customer.uid,
                    amount: amount,
                    isCredit: isCredit,
                    reason: reasonCtrl.text.trim(),
                    adminUid: widget.adminUid,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
  }
}
