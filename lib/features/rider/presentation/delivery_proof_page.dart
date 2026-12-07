import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/delivery_stop.dart';
import '../bloc/rider_bloc.dart';

class DeliveryProofPage extends StatelessWidget {
  const DeliveryProofPage({super.key, required this.stop});
  final DeliveryStop stop;

  @override
  Widget build(BuildContext context) {
    final hasLocalPhoto =
        stop.proofPhotoUrl != null && stop.proofPhotoUrl!.isNotEmpty && !kIsWeb;

    return Scaffold(
      appBar: AppBar(title: const Text('Delivery Proof')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              height: 200,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.navyBlue,
                borderRadius: BorderRadius.circular(18),
              ),
              child: hasLocalPhoto
                  ? Image.file(
                      File(stop.proofPhotoUrl!),
                      fit: BoxFit.cover,
                    )
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.verified_user_rounded,
                            color: AppColors.white, size: 64),
                        SizedBox(height: 10),
                        Text(
                          'Doorstep GPS + Timestamp Proof Recorded',
                          style: TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: AppColors.successBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppColors.successGreen,
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Delivered Successfully!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.navyBlue,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              stop.proofTimestampIst ?? 'Verified in IST',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'GPS: ${(stop.proofLat ?? stop.lat).toStringAsFixed(4)}, ${(stop.proofLng ?? stop.lng).toStringAsFixed(4)}',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: () {
                context.read<RiderBloc>().add(const RiderClearFeedback());
                Navigator.of(context).pop();
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
  }
}
