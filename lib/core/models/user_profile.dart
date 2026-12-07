import 'package:equatable/equatable.dart';

enum UserRole { consumer, rider, admin }

class UserProfile extends Equatable {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.phone,
    this.email,
    required this.role,
    this.address = '',
    this.neighborhood = '',
    this.lat = 12.9121,
    this.lng = 77.6446,
    this.deliveryInstructions = 'Leave at the door',
    this.walletBalance = 0,
    this.streakCount = 0,
    this.longestStreak = 0,
    this.earnedBadges = const [],
    this.bottlesDueForReturn = 0,
    this.assignedRiderId,
    this.stopOrder = 99,
    this.usedOfferCounts = const {},
    this.referralCode = '',
    this.createdAt = '',
  });

  final String uid;
  final String name;
  final String phone;
  final String? email;
  final UserRole role;
  final String address;
  final String neighborhood;
  final double lat;
  final double lng;
  final String deliveryInstructions;
  final double walletBalance;
  final int streakCount;
  final int longestStreak;
  final List<String> earnedBadges;
  final int bottlesDueForReturn;
  final String? assignedRiderId;
  final int stopOrder;
  final Map<String, int> usedOfferCounts;
  final String referralCode;
  final String createdAt;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final roleStr = (map['role'] as String?) ?? 'consumer';
    final role = UserRole.values.firstWhere(
      (r) => r.name == roleStr,
      orElse: () => UserRole.consumer,
    );
    final rawUsed = (map['usedOfferCounts'] as Map<String, dynamic>?) ?? {};
    return UserProfile(
      uid: map['uid'] as String? ?? '',
      name: map['name'] as String? ?? 'Dairy Delivery User',
      phone: map['phone'] as String? ?? '',
      email: map['email'] as String?,
      role: role,
      address: map['address'] as String? ?? '',
      neighborhood: map['neighborhood'] as String? ?? '',
      lat: (map['lat'] as num?)?.toDouble() ?? 12.9121,
      lng: (map['lng'] as num?)?.toDouble() ?? 77.6446,
      deliveryInstructions:
          map['deliveryInstructions'] as String? ?? 'Leave at the door',
      walletBalance: (map['walletBalance'] as num?)?.toDouble() ?? 0,
      streakCount: (map['streakCount'] as num?)?.toInt() ?? 0,
      longestStreak: (map['longestStreak'] as num?)?.toInt() ?? 0,
      earnedBadges: List<String>.from(map['earnedBadges'] ?? const []),
      bottlesDueForReturn: (map['bottlesDueForReturn'] as num?)?.toInt() ?? 0,
      assignedRiderId: map['assignedRiderId'] as String?,
      stopOrder: (map['stopOrder'] as num?)?.toInt() ?? 99,
      usedOfferCounts: rawUsed.map((k, v) => MapEntry(k, (v as num).toInt())),
      referralCode: map['referralCode'] as String? ?? '',
      createdAt: map['createdAt'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'name': name,
        'phone': phone,
        'email': email,
        'role': role.name,
        'address': address,
        'neighborhood': neighborhood,
        'lat': lat,
        'lng': lng,
        'deliveryInstructions': deliveryInstructions,
        'walletBalance': walletBalance,
        'streakCount': streakCount,
        'longestStreak': longestStreak,
        'earnedBadges': earnedBadges,
        'bottlesDueForReturn': bottlesDueForReturn,
        'assignedRiderId': assignedRiderId,
        'stopOrder': stopOrder,
        'usedOfferCounts': usedOfferCounts,
        'referralCode': referralCode,
        'createdAt': createdAt,
      };

  UserProfile copyWith({
    String? name,
    String? address,
    String? neighborhood,
    String? deliveryInstructions,
    double? walletBalance,
    int? streakCount,
    int? longestStreak,
    List<String>? earnedBadges,
    int? bottlesDueForReturn,
    String? assignedRiderId,
    int? stopOrder,
    Map<String, int>? usedOfferCounts,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      phone: phone,
      email: email,
      role: role,
      address: address ?? this.address,
      neighborhood: neighborhood ?? this.neighborhood,
      lat: lat,
      lng: lng,
      deliveryInstructions: deliveryInstructions ?? this.deliveryInstructions,
      walletBalance: walletBalance ?? this.walletBalance,
      streakCount: streakCount ?? this.streakCount,
      longestStreak: longestStreak ?? this.longestStreak,
      earnedBadges: earnedBadges ?? this.earnedBadges,
      bottlesDueForReturn: bottlesDueForReturn ?? this.bottlesDueForReturn,
      assignedRiderId: assignedRiderId ?? this.assignedRiderId,
      stopOrder: stopOrder ?? this.stopOrder,
      usedOfferCounts: usedOfferCounts ?? this.usedOfferCounts,
      referralCode: referralCode,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
        uid,
        name,
        phone,
        email,
        role,
        address,
        neighborhood,
        deliveryInstructions,
        walletBalance,
        streakCount,
        longestStreak,
        earnedBadges,
        bottlesDueForReturn,
        assignedRiderId,
        stopOrder,
        usedOfferCounts,
      ];
}
