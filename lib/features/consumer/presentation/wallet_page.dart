import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/models.dart';
import '../../../core/services/razorpay_service.dart';
import '../bloc/consumer_bloc.dart';

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  bool _showTransactionsTab = false;
  bool _isRedirectingToRazorpay = false;
  double _selectedAmount = 2000;
  String? _selectedOfferId = 'off_2000_bonus';
  final _amountController = TextEditingController(text: '2000');
  final _razorpayService = RazorpayService();

  @override
  void dispose() {
    _amountController.dispose();
    _razorpayService.dispose();
    super.dispose();
  }

  double _previewSaving(List<Offer> offers, UserProfile? user) {
    if (_selectedOfferId == null || user == null) return 0;
    final matches = offers.where((o) => o.id == _selectedOfferId && o.isActive);
    if (matches.isEmpty) return 0;
    final offer = matches.first;
    final used = user.usedOfferCounts[offer.id] ?? 0;
    if (used >= offer.usageLimitPerCustomer) return 0;
    if (offer.type == OfferType.bonusCredit &&
        _selectedAmount >= (offer.minRechargeAmount ?? 0)) {
      return offer.value;
    }
    if (offer.type == OfferType.freeDays &&
        _selectedAmount >= (offer.minRechargeAmount ?? 1800)) {
      return offer.value * 60;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: BlocConsumer<ConsumerBloc, ConsumerState>(
        listenWhen: (prev, curr) =>
            (curr.pendingRazorpayOrder != null &&
                prev.pendingRazorpayOrder != curr.pendingRazorpayOrder) ||
            (curr.feedbackMessage != null &&
                curr.feedbackMessage != prev.feedbackMessage),
        listener: (context, state) {
          if (state.feedbackMessage != null) {
            if (_isRedirectingToRazorpay) {
              setState(() => _isRedirectingToRazorpay = false);
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.feedbackMessage!),
                backgroundColor:
                    state.isError ? AppColors.errorRed : AppColors.successGreen,
              ),
            );
          }
          final order = state.pendingRazorpayOrder;
          final user = state.user;
          if (order == null || user == null) return;
          final bloc = context.read<ConsumerBloc>();
          _razorpayService.openCheckout(
            context: context,
            keyId: order.keyId,
            orderId: order.orderId,
            amountPaise: order.amountPaise,
            userName: user.name,
            userPhone: user.phone,
            description: order.previewBonusInr > 0
                ? 'Wallet Recharge + ₹${order.previewBonusInr.toInt()} Offer Bonus'
                : 'Dairy Delivery App Wallet Recharge',
            onCompleted: (result) {
              if (mounted) {
                setState(() => _isRedirectingToRazorpay = false);
              }
              if (result.success) {
                bloc.add(
                  ConsumerRazorpayPaymentVerified(
                    orderId: result.orderId!,
                    paymentId: result.paymentId!,
                    signature: result.signature!,
                  ),
                );
              } else {
                bloc.add(const ConsumerClearTransient());
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(result.errorMessage ?? 'Payment failed.'),
                    backgroundColor: AppColors.errorRed,
                  ),
                );
              }
            },
          );
        },
        builder: (context, state) {
          final user = state.user;
          if (user == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final rechargeOffers = state.offers
              .where((o) =>
                  o.isActive &&
                  (o.type == OfferType.bonusCredit ||
                      o.type == OfferType.freeDays))
              .toList();
          final previewBonus = _previewSaving(rechargeOffers, user);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Available balance card (matches wireframe)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.navyBlue,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: AppColors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '₹${user.walletBalance.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          'Available Balance',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Recharge / Transactions segmented toggle
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () =>
                          setState(() => _showTransactionsTab = false),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: !_showTransactionsTab
                            ? AppColors.navyBlue
                            : AppColors.white,
                        foregroundColor: !_showTransactionsTab
                            ? AppColors.white
                            : AppColors.navyBlue,
                      ),
                      child: const Text('Recharge'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () =>
                          setState(() => _showTransactionsTab = true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _showTransactionsTab
                            ? AppColors.navyBlue
                            : AppColors.white,
                        foregroundColor: _showTransactionsTab
                            ? AppColors.white
                            : AppColors.navyBlue,
                      ),
                      child: const Text('Transactions'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (!_showTransactionsTab) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Select Recharge Amount',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [500.0, 1000.0, 2000.0, 3000.0].map((amt) {
                            final active = _selectedAmount == amt;
                            return ChoiceChip(
                              label: Text('₹${amt.toInt()}'),
                              selected: active,
                              selectedColor: AppColors.navyBlue,
                              labelStyle: TextStyle(
                                color:
                                    active ? AppColors.white : AppColors.navyBlue,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) {
                                setState(() {
                                  _selectedAmount = amt;
                                  _amountController.text =
                                      amt.toInt().toString();
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _amountController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Custom Amount (₹)',
                            prefixText: '₹ ',
                          ),
                          onChanged: (v) {
                            final parsed = double.tryParse(v);
                            if (parsed != null) {
                              setState(() => _selectedAmount = parsed);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Apply Offer',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...rechargeOffers.map((offer) {
                          final selected = _selectedOfferId == offer.id;
                          final used = user.usedOfferCounts[offer.id] ?? 0;
                          final maxed = used >= offer.usageLimitPerCustomer;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: maxed
                                  ? null
                                  : () => setState(() => _selectedOfferId =
                                      selected ? null : offer.id),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.offerLavender
                                      : AppColors.lightBlue,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.navyBlue
                                        : AppColors.lightBlueBorder,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      selected
                                          ? Icons.check_circle_rounded
                                          : Icons.local_offer_outlined,
                                      color: maxed
                                          ? AppColors.textSecondary
                                          : AppColors.navyBlue,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            offer.title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.navyBlue,
                                            ),
                                          ),
                                          Text(
                                            maxed
                                                ? 'Usage limit reached ($used/${offer.usageLimitPerCustomer})'
                                                : offer.description,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        if (previewBonus > 0) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.successBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.savings_rounded,
                                    color: AppColors.successGreen),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Total Wallet Credit: ₹${(_selectedAmount + previewBonus).toInt()} (includes ₹${previewBonus.toInt()} offer saving!)',
                                    style: const TextStyle(
                                      color: AppColors.successGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: (state.isBusy || _isRedirectingToRazorpay)
                              ? null
                              : () {
                                  setState(
                                      () => _isRedirectingToRazorpay = true);
                                  context.read<ConsumerBloc>().add(
                                        ConsumerRazorpayOrderRequested(
                                          amountInr: _selectedAmount,
                                          offerId: _selectedOfferId,
                                        ),
                                      );
                                },
                          child: (state.isBusy || _isRedirectingToRazorpay)
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AppColors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.payment_rounded),
                                    const SizedBox(width: 8),
                                    Text('Pay ₹${_selectedAmount.toInt()}'),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              const Text(
                'Recent Transactions',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyBlue,
                ),
              ),
              const SizedBox(height: 10),
              if (state.transactions.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No wallet transactions yet.'),
                  ),
                )
              else
                ...state.transactions.map((tx) {
                  final isOffer = tx.type == WalletTxType.offer;
                  final isPositive = tx.isPositive;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isOffer
                              ? AppColors.offerLavender
                              : (isPositive
                                  ? AppColors.successBg
                                  : AppColors.errorBg),
                          child: Icon(
                            isOffer
                                ? Icons.card_giftcard_rounded
                                : (isPositive
                                    ? Icons.arrow_upward_rounded
                                    : Icons.arrow_downward_rounded),
                            color: isOffer
                                ? AppColors.navyBlue
                                : (isPositive
                                    ? AppColors.successGreen
                                    : AppColors.errorRed),
                          ),
                        ),
                        title: Text(
                          tx.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        subtitle: Text('${tx.istDate} • ${tx.description}'),
                        trailing: Text(
                          '${isPositive ? "+" : "-"} ₹${tx.amount.toInt()}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: isOffer
                                ? AppColors.navyBlue
                                : (isPositive
                                    ? AppColors.successGreen
                                    : AppColors.errorRed),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
