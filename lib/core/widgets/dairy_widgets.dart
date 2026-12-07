import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../models/product.dart';

class DairyLogoWidget extends StatelessWidget {
  const DairyLogoWidget({
    super.key,
    required this.title,
    required this.subtitle,
    this.isRider = false,
  });

  final String title;
  final String subtitle;
  final bool isRider;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: AppColors.lightBlue,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.lightBlueBorder, width: 2),
          ),
          child: Icon(
            isRider ? Icons.delivery_dining_rounded : Icons.local_drink_rounded,
            size: 52,
            color: AppColors.navyBlue,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.navyBlue,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class ProductAvatar extends StatelessWidget {
  const ProductAvatar({
    super.key,
    required this.category,
    this.size = 48,
  });

  final ProductCategory category;
  final double size;

  IconData get _icon {
    switch (category) {
      case ProductCategory.milk:
        return Icons.local_drink_rounded;
      case ProductCategory.curd:
        return Icons.rice_bowl_rounded;
      case ProductCategory.paneer:
        return Icons.grid_view_rounded;
      case ProductCategory.ghee:
        return Icons.water_drop_rounded;
      case ProductCategory.butter:
        return Icons.breakfast_dining_rounded;
      case ProductCategory.other:
        return Icons.inventory_2_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.lightBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(_icon, color: AppColors.navyBlue, size: size * 0.54),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.backgroundColor = AppColors.lightBlue,
    this.textColor = AppColors.navyBlue,
  });

  final String message;
  final IconData icon;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: textColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: textColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: textColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
