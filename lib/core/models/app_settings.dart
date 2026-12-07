import 'package:equatable/equatable.dart';

class AppSettings extends Equatable {
  const AppSettings({
    this.cutoffHourIst = 20,
    this.cutoffMinuteIst = 0,
    this.lockoutHourIst = 7,
    this.lockoutMinuteIst = 0,
    this.offlineGraceMinutes = 30,
    this.razorpayKeyId = '',
  });

  final int cutoffHourIst;
  final int cutoffMinuteIst;
  final int lockoutHourIst;
  final int lockoutMinuteIst;
  final int offlineGraceMinutes;
  final String razorpayKeyId;

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    return AppSettings(
      cutoffHourIst: (map['cutoffHourIst'] as num?)?.toInt() ?? 20,
      cutoffMinuteIst: (map['cutoffMinuteIst'] as num?)?.toInt() ?? 0,
      lockoutHourIst: (map['lockoutHourIst'] as num?)?.toInt() ?? 7,
      lockoutMinuteIst: (map['lockoutMinuteIst'] as num?)?.toInt() ?? 0,
      offlineGraceMinutes: (map['offlineGraceMinutes'] as num?)?.toInt() ?? 30,
      razorpayKeyId: map['razorpayKeyId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'cutoffHourIst': cutoffHourIst,
        'cutoffMinuteIst': cutoffMinuteIst,
        'lockoutHourIst': lockoutHourIst,
        'lockoutMinuteIst': lockoutMinuteIst,
        'offlineGraceMinutes': offlineGraceMinutes,
        'razorpayKeyId': razorpayKeyId,
      };

  AppSettings copyWith({
    int? cutoffHourIst,
    int? cutoffMinuteIst,
    int? lockoutHourIst,
    int? lockoutMinuteIst,
    int? offlineGraceMinutes,
    String? razorpayKeyId,
  }) {
    return AppSettings(
      cutoffHourIst: cutoffHourIst ?? this.cutoffHourIst,
      cutoffMinuteIst: cutoffMinuteIst ?? this.cutoffMinuteIst,
      lockoutHourIst: lockoutHourIst ?? this.lockoutHourIst,
      lockoutMinuteIst: lockoutMinuteIst ?? this.lockoutMinuteIst,
      offlineGraceMinutes: offlineGraceMinutes ?? this.offlineGraceMinutes,
      razorpayKeyId: razorpayKeyId ?? this.razorpayKeyId,
    );
  }

  @override
  List<Object?> get props => [
        cutoffHourIst,
        cutoffMinuteIst,
        lockoutHourIst,
        lockoutMinuteIst,
        offlineGraceMinutes,
        razorpayKeyId,
      ];
}
