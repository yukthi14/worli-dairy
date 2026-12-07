import 'package:equatable/equatable.dart';

class AppSettings extends Equatable {
  const AppSettings({
    this.cutoffHourIst = 20,
    this.cutoffMinuteIst = 0,
    this.lockoutHourIst = 7,
    this.lockoutMinuteIst = 0,
    this.offlineGraceMinutes = 30,
  });

  final int cutoffHourIst;
  final int cutoffMinuteIst;
  final int lockoutHourIst;
  final int lockoutMinuteIst;
  final int offlineGraceMinutes;

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    return AppSettings(
      cutoffHourIst: (map['cutoffHourIst'] as num?)?.toInt() ?? 20,
      cutoffMinuteIst: (map['cutoffMinuteIst'] as num?)?.toInt() ?? 0,
      lockoutHourIst: (map['lockoutHourIst'] as num?)?.toInt() ?? 7,
      lockoutMinuteIst: (map['lockoutMinuteIst'] as num?)?.toInt() ?? 0,
      offlineGraceMinutes: (map['offlineGraceMinutes'] as num?)?.toInt() ?? 30,
    );
  }

  Map<String, dynamic> toMap() => {
        'cutoffHourIst': cutoffHourIst,
        'cutoffMinuteIst': cutoffMinuteIst,
        'lockoutHourIst': lockoutHourIst,
        'lockoutMinuteIst': lockoutMinuteIst,
        'offlineGraceMinutes': offlineGraceMinutes,
      };

  AppSettings copyWith({
    int? cutoffHourIst,
    int? cutoffMinuteIst,
    int? lockoutHourIst,
    int? lockoutMinuteIst,
    int? offlineGraceMinutes,
  }) {
    return AppSettings(
      cutoffHourIst: cutoffHourIst ?? this.cutoffHourIst,
      cutoffMinuteIst: cutoffMinuteIst ?? this.cutoffMinuteIst,
      lockoutHourIst: lockoutHourIst ?? this.lockoutHourIst,
      lockoutMinuteIst: lockoutMinuteIst ?? this.lockoutMinuteIst,
      offlineGraceMinutes: offlineGraceMinutes ?? this.offlineGraceMinutes,
    );
  }

  @override
  List<Object?> get props => [
        cutoffHourIst,
        cutoffMinuteIst,
        lockoutHourIst,
        lockoutMinuteIst,
        offlineGraceMinutes,
      ];
}
