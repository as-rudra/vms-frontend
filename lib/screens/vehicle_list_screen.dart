import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/vehicle.dart';
import '../theme/app_theme.dart';
import '../widgets/status_badge.dart';
import '../widgets/summary_stat_card.dart';

/// Displays the fleet overview, search/filter controls, pagination, and live
/// vehicle directory backed by the Spring Boot REST API.
class VehicleListScreen extends StatefulWidget {
  const VehicleListScreen({
    super.key,
    required this.vehicles,
    required this.totalElements,
    required this.currentPage,
    required this.totalPages,
    required this.pageSize,
    required this.isLoading,
    required this.isRefreshing,
    required this.errorMessage,
    required this.deletingVehicleIds,
    required this.onRefresh,
    required this.onPageChanged,
    required this.onAddVehicle,
    required this.onEditVehicle,
    required this.onDeleteVehicle,
  });

  final List<Vehicle> vehicles;
  final int totalElements;
  final int currentPage;
  final int totalPages;
  final int pageSize;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;
  final Set<int> deletingVehicleIds;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onAddVehicle;
  final ValueChanged<Vehicle> onEditVehicle;
  final Future<void> Function(Vehicle vehicle) onDeleteVehicle;

  @override
  State<VehicleListScreen> createState() => _VehicleListScreenState();
}

class _VehicleListScreenState extends State<VehicleListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  VehicleStatusCategory? _selectedCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Vehicle> get _filteredVehicles {
    final query = _searchQuery.trim().toLowerCase();
    return widget.vehicles.where((vehicle) {
      final matchesStatus =
          _selectedCategory == null ||
          vehicle.statusCategory == _selectedCategory;
      if (!matchesStatus) return false;
      if (query.isEmpty) return true;

      return vehicle.vehicleNumber.toLowerCase().contains(query) ||
          vehicle.company.toLowerCase().contains(query) ||
          vehicle.brand.toLowerCase().contains(query) ||
          vehicle.model.toLowerCase().contains(query) ||
          vehicle.type.toLowerCase().contains(query) ||
          vehicle.status.toLowerCase().contains(query);
    }).toList();
  }

  int _countByCategory(VehicleStatusCategory category) {
    return widget.vehicles.where((v) => v.statusCategory == category).length;
  }

  Future<void> _confirmDelete(BuildContext context, Vehicle vehicle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Vehicle'),
        content: Text(
          'Are you sure you want to delete ${vehicle.vehicleNumber} '
          '(${vehicle.displayName})? This action cannot be undone.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Delete Vehicle'),
          ),
        ],
      ),
    );

    if (confirmed ?? false) {
      await widget.onDeleteVehicle(vehicle);
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedCategory = null;
    });
  }

  String _formatTimestamp(DateTime? timestamp) {
    if (timestamp == null) return '—';
    final local = timestamp.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredVehicles;
    final showInitialLoader = widget.isLoading && widget.vehicles.isEmpty;
    final showBlockingError =
        widget.errorMessage != null && widget.vehicles.isEmpty && !widget.isLoading;
    final showInlineError =
        widget.errorMessage != null && widget.vehicles.isNotEmpty;
    final showProgressBar =
        widget.isRefreshing || (widget.isLoading && widget.vehicles.isNotEmpty);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSummaryRow(),
          const SizedBox(height: AppSpacing.xl),
          _buildFilterToolbar(context),
          if (showInlineError) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildInlineErrorBanner(context, widget.errorMessage!),
          ],
          const SizedBox(height: AppSpacing.lg),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showProgressBar)
                  const LinearProgressIndicator(minHeight: 3),
                if (showInitialLoader)
                  _buildLoadingState(context)
                else if (showBlockingError)
                  _buildErrorState(context, widget.errorMessage!)
                else if (widget.vehicles.isEmpty)
                  _buildEmptyFleetState(context)
                else if (filtered.isEmpty)
                  _buildEmptyFilterState(context)
                else ...[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 820) {
                        return _buildDesktopTable(
                          context,
                          filtered,
                          constraints.maxWidth,
                        );
                      }
                      return _buildCompactCardList(context, filtered);
                    },
                  ),
                  if (widget.totalElements > 0) ...[
                    const Divider(height: 1),
                    _buildPaginationFooter(context),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow() {
    final showPlaceholders =
        widget.vehicles.isEmpty &&
        (widget.isLoading || widget.errorMessage != null);
    final totalDisplay = showPlaceholders ? '—' : '${widget.totalElements}';
    final activeDisplay = showPlaceholders
        ? '—'
        : '${_countByCategory(VehicleStatusCategory.active)}';
    final maintenanceDisplay = showPlaceholders
        ? '—'
        : '${_countByCategory(VehicleStatusCategory.maintenance)}';
    final inactiveDisplay = showPlaceholders
        ? '—'
        : '${_countByCategory(VehicleStatusCategory.inactive)}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 4
            : constraints.maxWidth >= 600
                ? 2
                : 1;
        const spacing = AppSpacing.lg;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            SizedBox(
              width: itemWidth,
              child: SummaryStatCard(
                label: 'Total Vehicles',
                value: totalDisplay,
                icon: Icons.directions_car_outlined,
                accentColor: AppColors.statTotalAccent,
                backgroundColor: AppColors.statTotalBg,
                borderColor: AppColors.statTotalBorder,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: SummaryStatCard(
                label: 'Active Fleet',
                value: activeDisplay,
                icon: Icons.check_circle_outline,
                accentColor: AppColors.statActiveAccent,
                backgroundColor: AppColors.statActiveBg,
                borderColor: AppColors.statActiveBorder,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: SummaryStatCard(
                label: 'In Maintenance',
                value: maintenanceDisplay,
                icon: Icons.build_circle_outlined,
                accentColor: AppColors.statMaintenanceAccent,
                backgroundColor: AppColors.statMaintenanceBg,
                borderColor: AppColors.statMaintenanceBorder,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: SummaryStatCard(
                label: 'Inactive / Standby',
                value: inactiveDisplay,
                icon: Icons.pause_circle_outline,
                accentColor: AppColors.statInactiveAccent,
                backgroundColor: AppColors.statInactiveBg,
                borderColor: AppColors.statInactiveBorder,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFilterToolbar(BuildContext context) {
    final filterCategories = const [
      VehicleStatusCategory.active,
      VehicleStatusCategory.maintenance,
      VehicleStatusCategory.inactive,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.md,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 260, maxWidth: 380),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search by number, company, brand, model, or type...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close, size: 18),
                        ),
                ),
              ),
            ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: const Text('All Statuses'),
                  selected: _selectedCategory == null,
                  onSelected: (_) => setState(() => _selectedCategory = null),
                ),
                ...filterCategories.map((category) {
                  return FilterChip(
                    label: Text(category.defaultLabel),
                    selected: _selectedCategory == category,
                    onSelected: (selected) {
                      setState(() {
                        _selectedCategory = selected ? category : null;
                      });
                    },
                  );
                }),
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: (widget.isLoading || widget.isRefreshing)
                      ? null
                      : () => widget.onRefresh(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Refresh'),
                ),
                FilledButton.icon(
                  onPressed: widget.onAddVehicle,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Register Vehicle'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineErrorBanner(BuildContext context, String message) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.dangerBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            color: AppColors.danger,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: (widget.isLoading || widget.isRefreshing)
                ? null
                : () => widget.onRefresh(),
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildPlateTag(String vehicleNumber) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Text(
        vehicleNumber,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          fontFamily: 'monospace',
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildRowActions(BuildContext context, Vehicle vehicle) {
    final isDeleting = widget.deletingVehicleIds.contains(vehicle.id);

    final compactButtonStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
        fontSize: 13,
      ),
    );

    final deleteButtonStyle = OutlinedButton.styleFrom(
      foregroundColor: AppColors.danger,
      backgroundColor: AppColors.dangerSoft,
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      side: const BorderSide(color: AppColors.dangerBorder),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
        fontSize: 13,
      ),
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            style: compactButtonStyle,
            onPressed: isDeleting ? null : () => widget.onEditVehicle(vehicle),
            icon: const Icon(
              Icons.edit_outlined,
              size: 16,
              color: AppColors.textSecondary,
            ),
            label: const Text('Edit'),
          ),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton.icon(
            style: deleteButtonStyle,
            onPressed: isDeleting ? null : () => _confirmDelete(context, vehicle),
            icon: isDeleting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.danger,
                    ),
                  )
                : const Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: AppColors.danger,
                  ),
            label: Text(isDeleting ? 'Deleting...' : 'Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTable(
    BuildContext context,
    List<Vehicle> vehicles,
    double availableWidth,
  ) {
    final textTheme = Theme.of(context).textTheme;

    const horizontalMargin = AppSpacing.xl;
    const columnSpacing = AppSpacing.lg;
    const minTableWidth = 1132.0;

    final tableWidth = math.max(availableWidth, minTableWidth);
    final extraWidth = math.max(0.0, tableWidth - minTableWidth);

    final numberWidth = 104.0 + (extraWidth * 0.14);
    final vehicleWidth = 144.0 + (extraWidth * 0.22);
    final companyWidth = 128.0 + (extraWidth * 0.18);
    final typeWidth = 96.0 + (extraWidth * 0.12);
    final statusWidth = 128.0 + (extraWidth * 0.14);
    final updatedWidth = 112.0 + (extraWidth * 0.10);
    final actionsWidth = 276.0 + (extraWidth * 0.10);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: tableWidth),
        child: DataTable(
          horizontalMargin: horizontalMargin,
          columnSpacing: columnSpacing,
          dataRowMinHeight: 60,
          dataRowMaxHeight: 68,
          columns: [
            DataColumn(
              label: SizedBox(
                width: numberWidth,
                child: const Text('Vehicle Number'),
              ),
            ),
            DataColumn(
              label: SizedBox(
                width: vehicleWidth,
                child: const Text('Vehicle'),
              ),
            ),
            DataColumn(
              label: SizedBox(
                width: companyWidth,
                child: const Text('Company'),
              ),
            ),
            DataColumn(
              label: SizedBox(
                width: typeWidth,
                child: const Text('Type'),
              ),
            ),
            DataColumn(
              label: SizedBox(
                width: statusWidth,
                child: const Text('Status'),
              ),
            ),
            DataColumn(
              label: SizedBox(
                width: updatedWidth,
                child: const Text('Updated'),
              ),
            ),
            DataColumn(
              label: SizedBox(
                width: actionsWidth,
                child: const Align(
                  alignment: Alignment.centerRight,
                  child: Text('Actions'),
                ),
              ),
            ),
          ],
          rows: vehicles.map((vehicle) {
            return DataRow(
              cells: [
                DataCell(
                  SizedBox(
                    width: numberWidth,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildPlateTag(vehicle.vehicleNumber),
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: vehicleWidth,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vehicle.displayName,
                          style: textTheme.titleSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ID #${vehicle.id}',
                          style: textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: companyWidth,
                    child: Text(
                      vehicle.company,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: typeWidth,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          vehicle.typeIcon,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            vehicle.type,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: statusWidth,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: StatusBadge(status: vehicle.status),
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: updatedWidth,
                    child: Text(
                      _formatTimestamp(vehicle.updatedAt ?? vehicle.createdAt),
                      style: textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: actionsWidth,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _buildRowActions(context, vehicle),
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCompactCardList(BuildContext context, List<Vehicle> vehicles) {
    final textTheme = Theme.of(context).textTheme;

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: vehicles.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final vehicle = vehicles[index];
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _buildPlateTag(vehicle.vehicleNumber),
                            StatusBadge(status: vehicle.status),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          vehicle.displayName,
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${vehicle.company} • ${vehicle.type} • ID #${vehicle.id}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerRight,
                child: _buildRowActions(context, vehicle),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPaginationFooter(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final start = (widget.currentPage * widget.pageSize) + 1;
    final end = math.min(
      start + widget.vehicles.length - 1,
      widget.totalElements,
    );
    final totalPages = math.max(widget.totalPages, 1);
    final hasPrev = widget.currentPage > 0 && !widget.isLoading;
    final hasNext =
        (widget.currentPage + 1) < widget.totalPages && !widget.isLoading;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.md,
      ),
      child: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.sm,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Showing $start–$end of ${widget.totalElements} vehicles',
            style: textTheme.bodySmall,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Page ${widget.currentPage + 1} of $totalPages',
                style: textTheme.labelMedium,
              ),
              const SizedBox(width: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: hasPrev
                    ? () => widget.onPageChanged(widget.currentPage - 1)
                    : null,
                icon: const Icon(Icons.chevron_left, size: 18),
                label: const Text('Previous'),
              ),
              const SizedBox(width: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: hasNext
                    ? () => widget.onPageChanged(widget.currentPage + 1)
                    : null,
                icon: const Icon(Icons.chevron_right, size: 18),
                label: const Text('Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 64,
        horizontal: AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Loading vehicles...',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Fetching the latest fleet records from the VMS API.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String message) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 56,
        horizontal: AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.dangerBorder),
            ),
            child: const Icon(
              Icons.cloud_off_outlined,
              size: 28,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Unable to load vehicles',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton.icon(
            onPressed: (widget.isLoading || widget.isRefreshing)
                ? null
                : () => widget.onRefresh(),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry Connection'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyFleetState(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 56,
        horizontal: AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.directions_car_outlined,
            size: 48,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No vehicles registered yet',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Register your first vehicle to begin managing your fleet.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton.icon(
            onPressed: widget.onAddVehicle,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Register Vehicle'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyFilterState(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 48,
        horizontal: AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.search_off_outlined,
            size: 48,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No matching vehicles found',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Try clearing your search filter or register a new vehicle.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(
            onPressed: _resetFilters,
            child: const Text('Reset Filters'),
          ),
        ],
      ),
    );
  }
}
