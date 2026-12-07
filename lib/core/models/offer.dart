import 'package:equatable/equatable.dart';

enum OfferType { bonusCredit, newSubDiscount, freeDays }

extension OfferTypeX on OfferType {
  String get apiValue {
    switch (this) {
      case OfferType.bonusCredit:
        return 'bonus_credit';
      case OfferType.newSubDiscount:
        return 'new_sub_discount';
      case OfferType.freeDays:
        return 'free_days';
    }
  }

  static OfferType fromApi(String? raw) {
    switch (raw) {
      case 'new_sub_discount':
        return OfferType.newSubDiscount;
      case 'free_days':
        return OfferType.freeDays;
      default:
        return OfferType.bonusCredit;
    }
  }
}

class Offer extends Equatable {
  const Offer({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.value,
    this.minRechargeAmount,
    this.eligibility = 'all',
    required this.startDate,
    required this.endDate,
    this.usageLimitPerCustomer = 1,
    this.isActive = true,
    this.usedCount = 0,
    this.totalDiscountGiven = 0,
  });

  final String id;
  final String title;
  final String description;
  final OfferType type;
  final double value;
  final double? minRechargeAmount;
  final String eligibility;
  final String startDate;
  final String endDate;
  final int usageLimitPerCustomer;
  final bool isActive;
  final int usedCount;
  final double totalDiscountGiven;

  factory Offer.fromMap(Map<String, dynamic> map) {
    return Offer(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      type: OfferTypeX.fromApi(map['type'] as String?),
      value: (map['value'] as num?)?.toDouble() ?? 0,
      minRechargeAmount: (map['minRechargeAmount'] as num?)?.toDouble(),
      eligibility: map['eligibility'] as String? ?? 'all',
      startDate: map['startDate'] as String? ?? '',
      endDate: map['endDate'] as String? ?? '',
      usageLimitPerCustomer:
          (map['usageLimitPerCustomer'] as num?)?.toInt() ?? 1,
      isActive: map['isActive'] as bool? ?? true,
      usedCount: (map['usedCount'] as num?)?.toInt() ?? 0,
      totalDiscountGiven:
          (map['totalDiscountGiven'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'type': type.apiValue,
        'value': value,
        'minRechargeAmount': minRechargeAmount,
        'eligibility': eligibility,
        'startDate': startDate,
        'endDate': endDate,
        'usageLimitPerCustomer': usageLimitPerCustomer,
        'isActive': isActive,
        'usedCount': usedCount,
        'totalDiscountGiven': totalDiscountGiven,
      };

  Offer copyWith({
    String? title,
    String? description,
    OfferType? type,
    double? value,
    double? minRechargeAmount,
    String? eligibility,
    String? startDate,
    String? endDate,
    int? usageLimitPerCustomer,
    bool? isActive,
    int? usedCount,
    double? totalDiscountGiven,
  }) {
    return Offer(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      value: value ?? this.value,
      minRechargeAmount: minRechargeAmount ?? this.minRechargeAmount,
      eligibility: eligibility ?? this.eligibility,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      usageLimitPerCustomer:
          usageLimitPerCustomer ?? this.usageLimitPerCustomer,
      isActive: isActive ?? this.isActive,
      usedCount: usedCount ?? this.usedCount,
      totalDiscountGiven: totalDiscountGiven ?? this.totalDiscountGiven,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        type,
        value,
        minRechargeAmount,
        eligibility,
        startDate,
        endDate,
        usageLimitPerCustomer,
        isActive,
        usedCount,
        totalDiscountGiven,
      ];
}
