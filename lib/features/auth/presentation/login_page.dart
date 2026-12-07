import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/config/app_config.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/auth_bloc.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  UserRole _selectedRole = UserRole.consumer;
  final _phoneController = TextEditingController(text: '+919800000001');
  final _otpController = TextEditingController(text: AppConfig.mockOtp);
  bool _showOtpStep = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _selectRole(UserRole role) {
    setState(() {
      _selectedRole = role;
      _showOtpStep = false;
      switch (role) {
        case UserRole.consumer:
          _phoneController.text = '+919800000001';
          break;
        case UserRole.rider:
          _phoneController.text = '+919900000002';
          break;
        case UserRole.admin:
          _phoneController.text = '+919900000001';
          break;
      }
    });
  }

  void _submitLogin() {
    context.read<AuthBloc>().add(
          AuthPhoneOtpSubmitted(
            phone: _phoneController.text,
            otp: _otpController.text,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final title = _selectedRole == UserRole.rider
        ? 'Dairy Delivery App • Rider'
        : (_selectedRole == UserRole.admin
            ? 'Dairy Delivery App • Admin'
            : 'Dairy Delivery App');
    final subtitle = _selectedRole == UserRole.rider
        ? 'Powering fresh deliveries every morning'
        : (_selectedRole == UserRole.admin
            ? 'Daily dairy operations & procurement'
            : 'Freshness at your doorstep');

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: BlocConsumer<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is AuthUnauthenticated && state.errorMessage != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.errorMessage!),
                  backgroundColor: AppColors.errorRed,
                ),
              );
            }
          },
          builder: (context, state) {
            final isLoading = state is AuthLoading;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Role selector tabs
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlue,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: UserRole.values.map((role) {
                            final active = _selectedRole == role;
                            final label = role.name[0].toUpperCase() +
                                role.name.substring(1);
                            return Expanded(
                              child: GestureDetector(
                                onTap: () => _selectRole(role),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? AppColors.navyBlue
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: active
                                          ? AppColors.white
                                          : AppColors.navyBlue,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 36),
                      DairyLogoWidget(
                        title: title,
                        subtitle: subtitle,
                        isRider: _selectedRole == UserRole.rider,
                      ),
                      const SizedBox(height: 32),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone_android_rounded,
                              color: AppColors.navyBlue),
                        ),
                      ),
                      if (_showOtpStep) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'OTP (Test OTP: 123456)',
                            prefixIcon: Icon(Icons.lock_outline_rounded,
                                color: AppColors.navyBlue),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: isLoading
                            ? null
                            : () {
                                if (!_showOtpStep) {
                                  setState(() => _showOtpStep = true);
                                } else {
                                  _submitLogin();
                                }
                              },
                        icon: isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : const Icon(Icons.phone_rounded),
                        label: Text(
                          _showOtpStep
                              ? 'Verify OTP & Continue'
                              : (_selectedRole == UserRole.consumer
                                  ? 'Login with Phone'
                                  : 'Login'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'By continuing, you agree to our Terms & Conditions',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlue,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.lightBlueBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Quick Reviewer Test Logins (OTP: 123456)',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navyBlue,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _DemoChip(
                                  label: 'Consumer (Active)',
                                  onTap: () => context.read<AuthBloc>().add(
                                        const AuthPhoneOtpSubmitted(
                                          phone: '+919800000001',
                                          otp: AppConfig.mockOtp,
                                        ),
                                      ),
                                ),
                                _DemoChip(
                                  label: 'Consumer (New)',
                                  onTap: () => context.read<AuthBloc>().add(
                                        const AuthPhoneOtpSubmitted(
                                          phone: '+919800000002',
                                          otp: AppConfig.mockOtp,
                                        ),
                                      ),
                                ),
                                _DemoChip(
                                  label: 'Rider (Route Today)',
                                  onTap: () => context.read<AuthBloc>().add(
                                        const AuthPhoneOtpSubmitted(
                                          phone: '+919900000002',
                                          otp: AppConfig.mockOtp,
                                        ),
                                      ),
                                ),
                                _DemoChip(
                                  label: 'Admin (Full Access)',
                                  onTap: () => context.read<AuthBloc>().add(
                                        const AuthPhoneOtpSubmitted(
                                          phone: '+919900000001',
                                          otp: AppConfig.mockOtp,
                                        ),
                                      ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DemoChip extends StatelessWidget {
  const _DemoChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.lightBlueBorder),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.navyBlue,
          ),
        ),
      ),
    );
  }
}
