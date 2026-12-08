import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/app_settings.dart';
import '../bloc/admin_bloc.dart';

class AdminSettingsPage extends StatefulWidget {
  const AdminSettingsPage({super.key});

  @override
  State<AdminSettingsPage> createState() => _AdminSettingsPageState();
}

class _AdminSettingsPageState extends State<AdminSettingsPage> {
  late int _cutoffHour = 20;
  late int _cutoffMinute = 0;
  late int _lockoutHour = 7;
  late int _lockoutMinute = 0;
  late int _graceMins = 30;
  final TextEditingController _razorpayKeyController = TextEditingController();
  AppSettings? _syncedSettings;
  bool _dirty = false;

  @override
  void dispose() {
    _razorpayKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cutoff & Lockout Settings')),
      body: BlocBuilder<AdminBloc, AdminState>(
        builder: (context, state) {
          if (!_dirty && _syncedSettings != state.settings) {
            _cutoffHour = state.settings.cutoffHourIst;
            _cutoffMinute = state.settings.cutoffMinuteIst;
            _lockoutHour = state.settings.lockoutHourIst;
            _lockoutMinute = state.settings.lockoutMinuteIst;
            _graceMins = state.settings.offlineGraceMinutes;
            _razorpayKeyController.text = state.settings.razorpayKeyId;
            _syncedSettings = state.settings;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Operational Windows (IST)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Nightly Order Cutoff (IST)'),
                        subtitle: const Text(
                            'Changes after this time apply from day after tomorrow'),
                        trailing: Text(
                          '${_cutoffHour.toString().padLeft(2, '0')}:${_cutoffMinute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                                hour: _cutoffHour, minute: _cutoffMinute),
                          );
                          if (picked != null) {
                            setState(() {
                              _dirty = true;
                              _cutoffHour = picked.hour;
                              _cutoffMinute = picked.minute;
                            });
                          }
                        },
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Morning Rider Lockout (IST)'),
                        subtitle: const Text(
                            'Riders cannot mark deliveries after this time'),
                        trailing: Text(
                          '${_lockoutHour.toString().padLeft(2, '0')}:${_lockoutMinute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyBlue,
                          ),
                        ),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                                hour: _lockoutHour, minute: _lockoutMinute),
                          );
                          if (picked != null) {
                            setState(() {
                              _dirty = true;
                              _lockoutHour = picked.hour;
                              _lockoutMinute = picked.minute;
                            });
                          }
                        },
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Offline Sync Grace Window'),
                        subtitle: const Text(
                            'Max minutes past lockout for pre-lockout offline proof'),
                        trailing: Text(
                          '$_graceMins min',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyBlue,
                          ),
                        ),
                      ),
                      Slider(
                        value: _graceMins.toDouble(),
                        min: 10,
                        max: 60,
                        divisions: 5,
                        label: '$_graceMins min',
                        activeColor: AppColors.navyBlue,
                        onChanged: (v) => setState(() {
                          _dirty = true;
                          _graceMins = v.round();
                        }),
                      ),
                      const Divider(),
                      TextField(
                        controller: _razorpayKeyController,
                        onChanged: (_) => _dirty = true,
                        decoration: const InputDecoration(
                          labelText: 'Razorpay Key ID (e.g. rzp_test_...)',
                          hintText: 'Enter Razorpay Key ID for checkout',
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          final updated = AppSettings(
                            cutoffHourIst: _cutoffHour,
                            cutoffMinuteIst: _cutoffMinute,
                            lockoutHourIst: _lockoutHour,
                            lockoutMinuteIst: _lockoutMinute,
                            offlineGraceMinutes: _graceMins,
                            razorpayKeyId: _razorpayKeyController.text.trim(),
                          );
                          setState(() {
                            _dirty = false;
                            _syncedSettings = updated;
                          });
                          context.read<AdminBloc>().add(
                                AdminSettingsUpdated(updated),
                              );
                        },
                        child: const Text('Save Operational Settings'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => context
                    .read<AdminBloc>()
                    .add(const AdminLockoutSweepTriggered()),
                icon: const Icon(Icons.lock_clock_rounded,
                    color: AppColors.errorRed),
                label: const Text(
                  'Run Morning Lockout Sweep Now',
                  style: TextStyle(color: AppColors.errorRed),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => context
                    .read<AdminBloc>()
                    .add(const AdminReseedDemoRequested()),
                icon: const Icon(Icons.cloud_upload_rounded,
                    color: AppColors.navyBlue),
                label: const Text('Seed / Reset Demo Data in Firebase'),
              ),
            ],
          );
        },
      ),
    );
  }
}
