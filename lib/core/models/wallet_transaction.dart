import 'package:equatable/equatable.dart';

enum WalletTxType { credit, debit, offer, refund }

class WalletTransaction extends Equatable {
  const WalletTransaction({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    required this.title,
    required this.description,
    required this.idempotencyKey,
    required this.createdAt,
    required this.istDate,
    this.referenceId,
  });

  final String id;
  final String userId;
  final WalletTxType type;
  final double amount;
  final String title;
  final String description;
  final String idempotencyKey;
  final String createdAt;
  final String istDate;
  final String? referenceId;

  bool get isPositive => type != WalletTxType.debit;

  factory WalletTransaction.fromMap(Map<String, dynamic> map) {
    final typeStr = (map['type'] as String?) ?? 'debit';
    return WalletTransaction(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      type: WalletTxType.values.firstWhere(
        (t) => t.name == typeStr,
        orElse: () => WalletTxType.debit,
      ),
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      idempotencyKey: map['idempotencyKey'] as String? ?? '',
      createdAt: map['createdAt'] as String? ?? '',
      istDate: map['istDate'] as String? ?? '',
      referenceId: map['referenceId'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'type': type.name,
        'amount': amount,
        'title': title,
        'description': description,
        'idempotencyKey': idempotencyKey,
        'createdAt': createdAt,
        'istDate': istDate,
        'referenceId': referenceId,
      };

  @override
  List<Object?> get props => [id, userId, type, amount, istDate, idempotencyKey];
}
