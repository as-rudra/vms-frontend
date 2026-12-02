import 'package:flutter/material.dart';
import '../models/vehicle.dart';
import '../theme/app_theme.dart';

/// A reusable pill-shaped status badge for displaying a backend vehicle status string.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
  });

  final String status;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final category = VehicleStatusCategory.fromStatus(status);
    final label = status.trim().isEmpty ? category.defaultLabel : status.trim();

    final (Color bg, Color fg) = switch (category) {
      VehicleStatusCategory.active => (
        AppColors.statusActiveBg,
        AppColors.statusActiveFg,
      ),
      VehicleStatusCategory.maintenance => (
        AppColors.statusMaintenanceBg,
        AppColors.statusMaintenanceFg,
      ),
      VehicleStatusCategory.inactive => (
        AppColors.statusInactiveBg,
        AppColors.statusInactiveFg,
      ),
      VehicleStatusCategory.other => (
        AppColors.primarySoft,
        AppColors.primary,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(category.icon, size: 16, color: fg),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
