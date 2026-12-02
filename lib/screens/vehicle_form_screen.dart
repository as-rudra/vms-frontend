import 'package:flutter/material.dart';
import '../api/api_exception.dart';
import '../models/vehicle.dart';
import '../models/vehicle_request.dart';
import '../theme/app_theme.dart';

/// Screen for registering a new vehicle or editing an existing vehicle record.
///
/// Mirrors the exact backend `CreateVehicleRequest` and `UpdateVehicleRequest`
/// contract: `vehicleNumber`, `company`, `type`, `brand`, `model`, `status`.
class VehicleFormScreen extends StatefulWidget {
  const VehicleFormScreen({
    super.key,
    this.initialVehicle,
    required this.onSave,
    required this.onCancel,
  });

  /// When non-null, the form operates in "Edit Vehicle" mode.
  final Vehicle? initialVehicle;
  final Future<void> Function(VehicleRequest request) onSave;
  final VoidCallback onCancel;

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  static final RegExp _vehicleNumberPattern = RegExp(
    r'^[A-Z0-9][A-Z0-9\s/-]{0,48}[A-Z0-9]$',
  );

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _vehicleNumberController;
  late final TextEditingController _companyController;
  late final TextEditingController _typeController;
  late final TextEditingController _brandController;
  late final TextEditingController _modelController;

  late String _selectedStatus;
  bool _isSubmitting = false;
  String? _submitError;
  Map<String, String> _serverFieldErrors = const {};

  bool get _isEditing => widget.initialVehicle != null;

  List<String> get _statusOptions {
    final options = List<String>.of(VehicleStatusCategory.standardValues);
    if (_selectedStatus.isNotEmpty && !options.contains(_selectedStatus)) {
      options.insert(0, _selectedStatus);
    }
    return options;
  }

  @override
  void initState() {
    super.initState();
    _vehicleNumberController = TextEditingController();
    _companyController = TextEditingController();
    _typeController = TextEditingController();
    _brandController = TextEditingController();
    _modelController = TextEditingController();
    _populateFields(widget.initialVehicle);
  }

  @override
  void didUpdateWidget(covariant VehicleFormScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialVehicle?.id != widget.initialVehicle?.id) {
      _populateFields(widget.initialVehicle);
      _submitError = null;
      _serverFieldErrors = const {};
    }
  }

  void _populateFields(Vehicle? vehicle) {
    _vehicleNumberController.text = vehicle?.vehicleNumber ?? '';
    _companyController.text = vehicle?.company ?? '';
    _typeController.text = vehicle?.type ?? '';
    _brandController.text = vehicle?.brand ?? '';
    _modelController.text = vehicle?.model ?? '';
    final existingStatus = vehicle?.status.trim() ?? '';
    _selectedStatus = existingStatus.isNotEmpty
        ? existingStatus
        : VehicleStatusCategory.standardValues.first;
  }

  @override
  void dispose() {
    _vehicleNumberController.dispose();
    _companyController.dispose();
    _typeController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  void _clearFieldError(String fieldName) {
    if (_serverFieldErrors.containsKey(fieldName)) {
      setState(() {
        final next = Map<String, String>.of(_serverFieldErrors);
        next.remove(fieldName);
        _serverFieldErrors = next;
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;

    setState(() {
      _submitError = null;
      _serverFieldErrors = const {};
    });

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final request = VehicleRequest(
      vehicleNumber: _vehicleNumberController.text.trim().toUpperCase(),
      company: _companyController.text.trim(),
      type: _typeController.text.trim(),
      brand: _brandController.text.trim(),
      model: _modelController.text.trim(),
      status: _selectedStatus.trim(),
    );

    setState(() => _isSubmitting = true);

    try {
      await widget.onSave(request);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitError = error.message;
        _serverFieldErrors = error.fieldErrorMap;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError = 'Unable to save vehicle right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: AppSpacing.lg,
                      runSpacing: AppSpacing.md,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isEditing
                                  ? 'Edit Vehicle (${widget.initialVehicle!.vehicleNumber})'
                                  : 'Register New Vehicle',
                              style: textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              _isEditing
                                  ? 'Update the vehicle specifications and operational status in the VMS database.'
                                  : 'Enter the vehicle details below to register a new record via the VMS API.',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                        OutlinedButton.icon(
                          onPressed: _isSubmitting ? null : widget.onCancel,
                          icon: const Icon(Icons.arrow_back, size: 18),
                          label: const Text('Back to Fleet'),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: Divider(height: 1),
                    ),
                    if (_submitError != null) ...[
                      _buildErrorBanner(context, _submitError!),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isTwoColumn = constraints.maxWidth >= 640;
                        const spacing = AppSpacing.lg;
                        final fieldWidth = isTwoColumn
                            ? (constraints.maxWidth - spacing) / 2
                            : constraints.maxWidth;

                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: [
                            SizedBox(
                              width: fieldWidth,
                              child: TextFormField(
                                controller: _vehicleNumberController,
                                enabled: !_isSubmitting,
                                textCapitalization:
                                    TextCapitalization.characters,
                                onChanged: (_) =>
                                    _clearFieldError('vehicleNumber'),
                                decoration: InputDecoration(
                                  labelText: 'Vehicle Number *',
                                  hintText: 'e.g. VMS-8042',
                                  errorText:
                                      _serverFieldErrors['vehicleNumber'],
                                  prefixIcon: const Icon(
                                    Icons.badge_outlined,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  final normalized =
                                      (value ?? '').trim().toUpperCase();
                                  if (normalized.isEmpty) {
                                    return 'Vehicle number is required';
                                  }
                                  if (!_vehicleNumberPattern
                                      .hasMatch(normalized)) {
                                    return 'Must be 2–50 chars (letters, digits, spaces, - or /)';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            SizedBox(
                              width: fieldWidth,
                              child: TextFormField(
                                controller: _companyController,
                                enabled: !_isSubmitting,
                                onChanged: (_) => _clearFieldError('company'),
                                decoration: InputDecoration(
                                  labelText: 'Company *',
                                  hintText: 'e.g. Acme Logistics',
                                  errorText: _serverFieldErrors['company'],
                                  prefixIcon: const Icon(
                                    Icons.business_outlined,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  final trimmed = (value ?? '').trim();
                                  if (trimmed.isEmpty) {
                                    return 'Company is required';
                                  }
                                  if (trimmed.length > 100) {
                                    return 'Company cannot exceed 100 characters';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            SizedBox(
                              width: fieldWidth,
                              child: TextFormField(
                                controller: _typeController,
                                enabled: !_isSubmitting,
                                onChanged: (_) => _clearFieldError('type'),
                                decoration: InputDecoration(
                                  labelText: 'Vehicle Type *',
                                  hintText: 'e.g. Truck, Sedan, Cargo Van, SUV',
                                  errorText: _serverFieldErrors['type'],
                                  prefixIcon: const Icon(
                                    Icons.category_outlined,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  final trimmed = (value ?? '').trim();
                                  if (trimmed.isEmpty) {
                                    return 'Type is required';
                                  }
                                  if (trimmed.length > 50) {
                                    return 'Type cannot exceed 50 characters';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            SizedBox(
                              width: fieldWidth,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey(_selectedStatus),
                                initialValue: _selectedStatus,
                                decoration: InputDecoration(
                                  labelText: 'Operational Status *',
                                  errorText: _serverFieldErrors['status'],
                                  prefixIcon: const Icon(
                                    Icons.flag_outlined,
                                    size: 20,
                                  ),
                                ),
                                items: _statusOptions.map((status) {
                                  return DropdownMenuItem<String>(
                                    value: status,
                                    child: Text(status),
                                  );
                                }).toList(),
                                onChanged: _isSubmitting
                                    ? null
                                    : (value) {
                                        if (value != null) {
                                          _clearFieldError('status');
                                          setState(
                                            () => _selectedStatus = value,
                                          );
                                        }
                                      },
                                validator: (value) {
                                  final trimmed = (value ?? '').trim();
                                  if (trimmed.isEmpty) {
                                    return 'Status is required';
                                  }
                                  if (trimmed.length > 30) {
                                    return 'Status cannot exceed 30 characters';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            SizedBox(
                              width: fieldWidth,
                              child: TextFormField(
                                controller: _brandController,
                                enabled: !_isSubmitting,
                                onChanged: (_) => _clearFieldError('brand'),
                                decoration: InputDecoration(
                                  labelText: 'Brand *',
                                  hintText: 'e.g. Toyota, Ford, Hyundai',
                                  errorText: _serverFieldErrors['brand'],
                                  prefixIcon: const Icon(
                                    Icons.precision_manufacturing_outlined,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  final trimmed = (value ?? '').trim();
                                  if (trimmed.isEmpty) {
                                    return 'Brand is required';
                                  }
                                  if (trimmed.length > 50) {
                                    return 'Brand cannot exceed 50 characters';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            SizedBox(
                              width: fieldWidth,
                              child: TextFormField(
                                controller: _modelController,
                                enabled: !_isSubmitting,
                                onChanged: (_) => _clearFieldError('model'),
                                onFieldSubmitted: (_) => _handleSubmit(),
                                decoration: InputDecoration(
                                  labelText: 'Model *',
                                  hintText: 'e.g. Hilux 4x4, Transit',
                                  errorText: _serverFieldErrors['model'],
                                  prefixIcon: const Icon(
                                    Icons.directions_car_outlined,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  final trimmed = (value ?? '').trim();
                                  if (trimmed.isEmpty) {
                                    return 'Model is required';
                                  }
                                  if (trimmed.length > 50) {
                                    return 'Model cannot exceed 50 characters';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: _isSubmitting ? null : widget.onCancel,
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        FilledButton.icon(
                          onPressed: _isSubmitting ? null : _handleSubmit,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check, size: 18),
                          label: Text(
                            _isSubmitting
                                ? (_isEditing ? 'Saving...' : 'Registering...')
                                : (_isEditing
                                    ? 'Save Changes'
                                    : 'Register Vehicle'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, String message) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.dangerBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            color: AppColors.danger,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
