import 'package:equatable/equatable.dart';

class Complaint extends Equatable {
  const Complaint({
    required this.id,
    required this.userId,
    required this.customerName,
    required this.deliveryId,
    required this.deliveryDate,
    required this.category,
    required this.description,
    this.photoUrl,
    this.status = 'open',
    this.refundAmount = 0,
    this.adminNote,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String customerName;
  final String deliveryId;
  final String deliveryDate;
  final String category; // spoilt | leaked | missed_delivery | other
  final String description;
  final String? photoUrl;
  final String status; // open | resolved | refunded
  final double refundAmount;
  final String? adminNote;
  final String createdAt;

  factory Complaint.fromMap(Map<String, dynamic> map) {
    return Complaint(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      customerName: map['customerName'] as String? ?? '',
      deliveryId: map['deliveryId'] as String? ?? '',
      deliveryDate: map['deliveryDate'] as String? ?? '',
      category: map['category'] as String? ?? 'other',
      description: map['description'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      status: map['status'] as String? ?? 'open',
      refundAmount: (map['refundAmount'] as num?)?.toDouble() ?? 0,
      adminNote: map['adminNote'] as String?,
      createdAt: map['createdAt'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'customerName': customerName,
        'deliveryId': deliveryId,
        'deliveryDate': deliveryDate,
        'category': category,
        'description': description,
        'photoUrl': photoUrl,
        'status': status,
        'refundAmount': refundAmount,
        'adminNote': adminNote,
        'createdAt': createdAt,
      };

  Complaint copyWith({
    String? status,
    double? refundAmount,
    String? adminNote,
  }) {
    return Complaint(
      id: id,
      userId: userId,
      customerName: customerName,
      deliveryId: deliveryId,
      deliveryDate: deliveryDate,
      category: category,
      description: description,
      photoUrl: photoUrl,
      status: status ?? this.status,
      refundAmount: refundAmount ?? this.refundAmount,
      adminNote: adminNote ?? this.adminNote,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, userId, deliveryId, category, status, refundAmount];
}
