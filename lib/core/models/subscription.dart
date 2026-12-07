import 'package:equatable/equatable.dart';

enum SubscriptionFrequency { daily, alternate, weekdays }

enum SubscriptionStatus { active, paused, cancelled }

class Subscription extends Equatable {
  const Subscription({
    required this.id,
    required this.userId,
    required this.productId,
    required this.productName,
    required this.productUnit,
    required this.unitPrice,
    required this.quantity,
    required this.frequency,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
    required this.startDate,
    required this.effectiveFromDate,
    this.pauseStartDate,
    this.pauseEndDate,
    this.status = SubscriptionStatus.active,
    this.deliveryInstructions = 'Leave at the door',
    this.updatedAt = '',
  });

  final String id;
  final String userId;
  final String productId;
  final String productName;
  final String productUnit;
  final double unitPrice;
  final int quantity;
  final SubscriptionFrequency frequency;
  final List<int> weekdays;
  final String startDate;
  final String effectiveFromDate;
  final String? pauseStartDate;
  final String? pauseEndDate;
  final SubscriptionStatus status;
  final String deliveryInstructions;
  final String updatedAt;

  double get dailyCost => unitPrice * quantity;

  factory Subscription.fromMap(Map<String, dynamic> map) {
    final freqStr = (map['frequency'] as String?) ?? 'daily';
    final statusStr = (map['status'] as String?) ?? 'active';
    return Subscription(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      productId: map['productId'] as String? ?? '',
      productName: map['productName'] as String? ?? '',
      productUnit: map['productUnit'] as String? ?? '',
      unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? 0,
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      frequency: SubscriptionFrequency.values.firstWhere(
        (f) => f.name == freqStr,
        orElse: () => SubscriptionFrequency.daily,
      ),
      weekdays: List<int>.from(map['weekdays'] ?? const [1, 2, 3, 4, 5, 6, 7]),
      startDate: map['startDate'] as String? ?? '',
      effectiveFromDate: map['effectiveFromDate'] as String? ?? '',
      pauseStartDate: map['pauseStartDate'] as String?,
      pauseEndDate: map['pauseEndDate'] as String?,
      status: SubscriptionStatus.values.firstWhere(
        (s) => s.name == statusStr,
        orElse: () => SubscriptionStatus.active,
      ),
      deliveryInstructions:
          map['deliveryInstructions'] as String? ?? 'Leave at the door',
      updatedAt: map['updatedAt'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'productId': productId,
        'productName': productName,
        'productUnit': productUnit,
        'unitPrice': unitPrice,
        'quantity': quantity,
        'frequency': frequency.name,
        'weekdays': weekdays,
        'startDate': startDate,
        'effectiveFromDate': effectiveFromDate,
        'pauseStartDate': pauseStartDate,
        'pauseEndDate': pauseEndDate,
        'status': status.name,
        'deliveryInstructions': deliveryInstructions,
        'updatedAt': updatedAt,
      };

  bool isActiveOnDate(String dateStr) {
    if (status != SubscriptionStatus.active) return false;
    if (dateStr.compareTo(startDate) < 0) return false;
    if (dateStr.compareTo(effectiveFromDate) < 0) return false;
    if (pauseStartDate != null &&
        pauseEndDate != null &&
        dateStr.compareTo(pauseStartDate!) >= 0 &&
        dateStr.compareTo(pauseEndDate!) <= 0) {
      return false;
    }
    if (frequency == SubscriptionFrequency.daily) return true;
    if (frequency == SubscriptionFrequency.alternate) {
      final start = DateTime.parse('${startDate}T00:00:00Z');
      final target = DateTime.parse('${dateStr}T00:00:00Z');
      final diff = target.difference(start).inDays;
      return diff >= 0 && diff % 2 == 0;
    }
    final target = DateTime.parse('${dateStr}T00:00:00Z');
    return weekdays.contains(target.weekday);
  }

  Subscription copyWith({
    int? quantity,
    SubscriptionFrequency? frequency,
    List<int>? weekdays,
    String? startDate,
    String? effectiveFromDate,
    String? pauseStartDate,
    String? pauseEndDate,
    bool clearPause = false,
    SubscriptionStatus? status,
    String? deliveryInstructions,
    String? updatedAt,
  }) {
    return Subscription(
      id: id,
      userId: userId,
      productId: productId,
      productName: productName,
      productUnit: productUnit,
      unitPrice: unitPrice,
      quantity: quantity ?? this.quantity,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays ?? this.weekdays,
      startDate: startDate ?? this.startDate,
      effectiveFromDate: effectiveFromDate ?? this.effectiveFromDate,
      pauseStartDate: clearPause ? null : (pauseStartDate ?? this.pauseStartDate),
      pauseEndDate: clearPause ? null : (pauseEndDate ?? this.pauseEndDate),
      status: status ?? this.status,
      deliveryInstructions: deliveryInstructions ?? this.deliveryInstructions,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        userId,
        productId,
        quantity,
        frequency,
        weekdays,
        startDate,
        effectiveFromDate,
        pauseStartDate,
        pauseEndDate,
        status,
        deliveryInstructions,
      ];
}
