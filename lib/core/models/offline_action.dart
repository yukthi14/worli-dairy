import 'package:equatable/equatable.dart';
import 'delivery_stop.dart';

class OfflineDeliveryAction extends Equatable {
  const OfflineDeliveryAction({
    required this.actionId,
    required this.riderId,
    required this.deliveryId,
    required this.customerName,
    required this.address,
    required this.status,
    this.notDeliveredReason,
    this.proofPhotoUrl,
    this.proofLat,
    this.proofLng,
    this.bottlesCollected = 0,
    this.codCollected = 0,
    required this.capturedAtIso,
  });

  final String actionId;
  final String riderId;
  final String deliveryId;
  final String customerName;
  final String address;
  final DeliveryStatus status; // delivered | notDelivered
  final NotDeliveredReason? notDeliveredReason;
  final String? proofPhotoUrl;
  final double? proofLat;
  final double? proofLng;
  final int bottlesCollected;
  final double codCollected;
  final String capturedAtIso;

  factory OfflineDeliveryAction.fromMap(Map<String, dynamic> map) {
    return OfflineDeliveryAction(
      actionId: map['actionId'] as String,
      riderId: map['riderId'] as String,
      deliveryId: map['deliveryId'] as String,
      customerName: map['customerName'] as String? ?? '',
      address: map['address'] as String? ?? '',
      status: map['status'] == 'delivered'
          ? DeliveryStatus.delivered
          : DeliveryStatus.notDelivered,
      notDeliveredReason: map['notDeliveredReason'] != null
          ? NotDeliveredReasonX.fromApi(map['notDeliveredReason'] as String)
          : null,
      proofPhotoUrl: map['proofPhotoUrl'] as String?,
      proofLat: (map['proofLat'] as num?)?.toDouble(),
      proofLng: (map['proofLng'] as num?)?.toDouble(),
      bottlesCollected: (map['bottlesCollected'] as num?)?.toInt() ?? 0,
      codCollected: (map['codCollected'] as num?)?.toDouble() ?? 0,
      capturedAtIso: map['capturedAtIso'] as String,
    );
  }

  Map<String, dynamic> toMap() => {
        'actionId': actionId,
        'riderId': riderId,
        'deliveryId': deliveryId,
        'customerName': customerName,
        'address': address,
        'status':
            status == DeliveryStatus.delivered ? 'delivered' : 'not_delivered',
        'notDeliveredReason': notDeliveredReason?.apiValue,
        'proofPhotoUrl': proofPhotoUrl,
        'proofLat': proofLat,
        'proofLng': proofLng,
        'bottlesCollected': bottlesCollected,
        'codCollected': codCollected,
        'capturedAtIso': capturedAtIso,
        'offlineCapturedAtIso': capturedAtIso,
      };

  @override
  List<Object?> get props => [actionId, deliveryId, status, capturedAtIso];
}
