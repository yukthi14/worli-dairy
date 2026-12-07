import 'package:equatable/equatable.dart';

enum DeliveryStatus { pending, delivered, notDelivered, skipped }

enum NotDeliveredReason {
  customerUnavailable,
  gateLocked,
  addressNotFound,
  missedDeliveryWindow,
}

extension NotDeliveredReasonX on NotDeliveredReason {
  String get apiValue {
    switch (this) {
      case NotDeliveredReason.customerUnavailable:
        return 'customer_unavailable';
      case NotDeliveredReason.gateLocked:
        return 'gate_locked';
      case NotDeliveredReason.addressNotFound:
        return 'address_not_found';
      case NotDeliveredReason.missedDeliveryWindow:
        return 'missed_delivery_window';
    }
  }

  String get label {
    switch (this) {
      case NotDeliveredReason.customerUnavailable:
        return 'Customer unavailable';
      case NotDeliveredReason.gateLocked:
        return 'Gate locked';
      case NotDeliveredReason.addressNotFound:
        return 'Address not found';
      case NotDeliveredReason.missedDeliveryWindow:
        return 'Missed delivery window';
    }
  }

  static NotDeliveredReason fromApi(String? raw) {
    switch (raw) {
      case 'gate_locked':
        return NotDeliveredReason.gateLocked;
      case 'address_not_found':
        return NotDeliveredReason.addressNotFound;
      case 'missed_delivery_window':
        return NotDeliveredReason.missedDeliveryWindow;
      default:
        return NotDeliveredReason.customerUnavailable;
    }
  }
}

class DeliveryItem extends Equatable {
  const DeliveryItem({
    required this.productId,
    required this.productName,
    required this.productUnit,
    required this.unitPrice,
    required this.quantity,
    this.isAddon = false,
  });

  final String productId;
  final String productName;
  final String productUnit;
  final double unitPrice;
  final int quantity;
  final bool isAddon;

  factory DeliveryItem.fromMap(Map<String, dynamic> map) {
    return DeliveryItem(
      productId: map['productId'] as String? ?? '',
      productName: map['productName'] as String? ?? '',
      productUnit: map['productUnit'] as String? ?? '',
      unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? 0,
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      isAddon: map['isAddon'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'productName': productName,
        'productUnit': productUnit,
        'unitPrice': unitPrice,
        'quantity': quantity,
        'isAddon': isAddon,
      };

  @override
  List<Object?> get props => [productId, productName, quantity, unitPrice, isAddon];
}

class DeliveryStop extends Equatable {
  const DeliveryStop({
    required this.id,
    required this.userId,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.neighborhood,
    required this.lat,
    required this.lng,
    required this.riderId,
    required this.stopOrder,
    required this.deliveryDate,
    required this.items,
    required this.totalAmount,
    required this.deliveryInstructions,
    required this.status,
    this.notDeliveredReason,
    this.proofPhotoUrl,
    this.proofLat,
    this.proofLng,
    this.proofTimestampIst,
    this.bottlesCollected = 0,
    this.codCollected = 0,
    this.syncedActionId,
    this.walletDebited = false,
    this.updatedAt = '',
  });

  final String id;
  final String userId;
  final String customerName;
  final String customerPhone;
  final String address;
  final String neighborhood;
  final double lat;
  final double lng;
  final String riderId;
  final int stopOrder;
  final String deliveryDate;
  final List<DeliveryItem> items;
  final double totalAmount;
  final String deliveryInstructions;
  final DeliveryStatus status;
  final NotDeliveredReason? notDeliveredReason;
  final String? proofPhotoUrl;
  final double? proofLat;
  final double? proofLng;
  final String? proofTimestampIst;
  final int bottlesCollected;
  final double codCollected;
  final String? syncedActionId;
  final bool walletDebited;
  final String updatedAt;

  int get totalUnits => items.fold(0, (s, e) => s + e.quantity);

  factory DeliveryStop.fromMap(Map<String, dynamic> map) {
    final statusStr = (map['status'] as String?) ?? 'pending';
    DeliveryStatus status;
    switch (statusStr) {
      case 'delivered':
        status = DeliveryStatus.delivered;
        break;
      case 'not_delivered':
        status = DeliveryStatus.notDelivered;
        break;
      case 'skipped':
        status = DeliveryStatus.skipped;
        break;
      default:
        status = DeliveryStatus.pending;
    }

    final rawItems = (map['items'] as List<dynamic>?) ?? const [];
    return DeliveryStop(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      customerName: map['customerName'] as String? ?? '',
      customerPhone: map['customerPhone'] as String? ?? '',
      address: map['address'] as String? ?? '',
      neighborhood: map['neighborhood'] as String? ?? '',
      lat: (map['lat'] as num?)?.toDouble() ?? 12.9121,
      lng: (map['lng'] as num?)?.toDouble() ?? 77.6446,
      riderId: map['riderId'] as String? ?? 'rider_1',
      stopOrder: (map['stopOrder'] as num?)?.toInt() ?? 99,
      deliveryDate: map['deliveryDate'] as String? ?? '',
      items: rawItems
          .map((e) => DeliveryItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      totalAmount: (map['totalAmount'] as num?)?.toDouble() ?? 0,
      deliveryInstructions:
          map['deliveryInstructions'] as String? ?? 'Leave at the door',
      status: status,
      notDeliveredReason: map['notDeliveredReason'] != null
          ? NotDeliveredReasonX.fromApi(map['notDeliveredReason'] as String)
          : null,
      proofPhotoUrl: map['proofPhotoUrl'] as String?,
      proofLat: (map['proofLat'] as num?)?.toDouble(),
      proofLng: (map['proofLng'] as num?)?.toDouble(),
      proofTimestampIst: map['proofTimestampIst'] as String?,
      bottlesCollected: (map['bottlesCollected'] as num?)?.toInt() ?? 0,
      codCollected: (map['codCollected'] as num?)?.toDouble() ?? 0,
      syncedActionId: map['syncedActionId'] as String?,
      walletDebited: map['walletDebited'] as bool? ?? false,
      updatedAt: map['updatedAt'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'address': address,
        'neighborhood': neighborhood,
        'lat': lat,
        'lng': lng,
        'riderId': riderId,
        'stopOrder': stopOrder,
        'deliveryDate': deliveryDate,
        'items': items.map((i) => i.toMap()).toList(),
        'totalAmount': totalAmount,
        'deliveryInstructions': deliveryInstructions,
        'status': status == DeliveryStatus.notDelivered
            ? 'not_delivered'
            : status.name,
        'notDeliveredReason': notDeliveredReason?.apiValue,
        'proofPhotoUrl': proofPhotoUrl,
        'proofLat': proofLat,
        'proofLng': proofLng,
        'proofTimestampIst': proofTimestampIst,
        'bottlesCollected': bottlesCollected,
        'codCollected': codCollected,
        'syncedActionId': syncedActionId,
        'walletDebited': walletDebited,
        'updatedAt': updatedAt,
      };

  DeliveryStop copyWith({
    int? stopOrder,
    DeliveryStatus? status,
    NotDeliveredReason? notDeliveredReason,
    String? proofPhotoUrl,
    double? proofLat,
    double? proofLng,
    String? proofTimestampIst,
    int? bottlesCollected,
    double? codCollected,
    String? syncedActionId,
    bool? walletDebited,
    String? updatedAt,
  }) {
    return DeliveryStop(
      id: id,
      userId: userId,
      customerName: customerName,
      customerPhone: customerPhone,
      address: address,
      neighborhood: neighborhood,
      lat: lat,
      lng: lng,
      riderId: riderId,
      stopOrder: stopOrder ?? this.stopOrder,
      deliveryDate: deliveryDate,
      items: items,
      totalAmount: totalAmount,
      deliveryInstructions: deliveryInstructions,
      status: status ?? this.status,
      notDeliveredReason: notDeliveredReason ?? this.notDeliveredReason,
      proofPhotoUrl: proofPhotoUrl ?? this.proofPhotoUrl,
      proofLat: proofLat ?? this.proofLat,
      proofLng: proofLng ?? this.proofLng,
      proofTimestampIst: proofTimestampIst ?? this.proofTimestampIst,
      bottlesCollected: bottlesCollected ?? this.bottlesCollected,
      codCollected: codCollected ?? this.codCollected,
      syncedActionId: syncedActionId ?? this.syncedActionId,
      walletDebited: walletDebited ?? this.walletDebited,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        stopOrder,
        deliveryDate,
        items,
        totalAmount,
        status,
        notDeliveredReason,
        proofTimestampIst,
        walletDebited,
      ];
}
