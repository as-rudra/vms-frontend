import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'api/api_exception.dart';
import 'api/vehicle_api_service.dart';
import 'config/api_config.dart';
import 'data/vehicle_repository.dart';
import 'models/vehicle.dart';
import 'models/vehicle_request.dart';
import 'navigation/app_route.dart';
import 'screens/login_screen.dart';
import 'screens/vehicle_form_screen.dart';
import 'screens/vehicle_list_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/app_shell.dart';

void main() {
  runApp(const VmsAdminApp());
}

/// Root widget for the Vehicle Management System (VMS) Flutter Web Frontend.
class VmsAdminApp extends StatelessWidget {
  const VmsAdminApp({
    super.key,
    this.apiConfig,
    this.vehicleRepository,
  });

  final ApiConfig? apiConfig;
  final VehicleRepository? vehicleRepository;

  @override
  Widget build(BuildContext context) {
    final resolvedConfig = apiConfig ?? ApiConfig.fromEnvironment();

    return MaterialApp(
      title: 'VMS Admin Portal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: VmsRootNavigator(
        apiConfig: resolvedConfig,
        vehicleRepository: vehicleRepository,
      ),
    );
  }
}

/// Top-level coordinator handling portal session navigation and live REST API
/// vehicle operations through [VehicleRepository].
class VmsRootNavigator extends StatefulWidget {
  const VmsRootNavigator({
    super.key,
    required this.apiConfig,
    this.vehicleRepository,
  });

  final ApiConfig apiConfig;
  final VehicleRepository? vehicleRepository;

  @override
  State<VmsRootNavigator> createState() => _VmsRootNavigatorState();
}

class _VmsRootNavigatorState extends State<VmsRootNavigator> {
  static const int _pageSize = 20;

  late final VehicleRepository _repository;
  late final bool _ownsRepository;

  bool _isAuthenticated = false;
  String _currentUserEmail = 'admin@vms-fleet.local';

  AppDestination _currentDestination = AppDestination.vehicleList;
  Vehicle? _editingVehicle;

  List<Vehicle> _vehicles = const [];
  int _currentPage = 0;
  int _totalElements = 0;
  int _totalPages = 0;
  bool _isLoading = false;
  bool _isRefreshing = false;
  String? _errorMessage;
  final Set<int> _deletingVehicleIds = <int>{};
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    if (widget.vehicleRepository != null) {
      _repository = widget.vehicleRepository!;
      _ownsRepository = false;
    } else {
      final apiClient = ApiClient(config: widget.apiConfig);
      final apiService = VehicleApiService(apiClient);
      _repository = RemoteVehicleRepository(
        apiService,
        onDispose: apiClient.dispose,
      );
      _ownsRepository = true;
    }
  }

  @override
  void dispose() {
    if (_ownsRepository) {
      _repository.dispose();
    }
    super.dispose();
  }

  Future<void> _loadVehicles({
    int? page,
    bool isRefresh = false,
  }) async {
    final targetPage = page ?? _currentPage;
    final requestId = ++_loadGeneration;

    setState(() {
      if (isRefresh && _vehicles.isNotEmpty) {
        _isRefreshing = true;
      } else {
        _isLoading = true;
      }
      _errorMessage = null;
    });

    try {
      final response = await _repository.fetchVehicles(
        page: targetPage,
        size: _pageSize,
      );
      if (!mounted || requestId != _loadGeneration) return;

      setState(() {
        _vehicles = response.content;
        _currentPage = response.page;
        _totalElements = response.totalElements;
        _totalPages = response.totalPages;
        _isLoading = false;
        _isRefreshing = false;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted || requestId != _loadGeneration) return;
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted || requestId != _loadGeneration) return;
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
        _errorMessage =
            'Unable to load vehicles right now. Please try again.';
      });
    }
  }

  void _handleLogin(String email) {
    setState(() {
      _currentUserEmail = email;
      _isAuthenticated = true;
      _currentDestination = AppDestination.vehicleList;
    });
    _loadVehicles(page: 0);
  }

  void _handleLogout() {
    _loadGeneration++;
    setState(() {
      _isAuthenticated = false;
      _editingVehicle = null;
      _currentDestination = AppDestination.vehicleList;
      _vehicles = const [];
      _currentPage = 0;
      _totalElements = 0;
      _totalPages = 0;
      _isLoading = false;
      _isRefreshing = false;
      _errorMessage = null;
      _deletingVehicleIds.clear();
    });
  }

  void _selectDestination(AppDestination destination) {
    setState(() {
      if (destination == AppDestination.vehicleForm) {
        _editingVehicle = null;
      }
      _currentDestination = destination;
    });
  }

  void _openCreateVehicleForm() {
    setState(() {
      _editingVehicle = null;
      _currentDestination = AppDestination.vehicleForm;
    });
  }

  void _openEditVehicleForm(Vehicle vehicle) {
    setState(() {
      _editingVehicle = vehicle;
      _currentDestination = AppDestination.vehicleForm;
    });
  }

  Future<void> _handleSaveVehicle(VehicleRequest request) async {
    final editing = _editingVehicle;
    final isUpdating = editing != null;

    final savedVehicle = isUpdating
        ? await _repository.updateVehicle(editing.id, request)
        : await _repository.createVehicle(request);

    if (!mounted) return;

    setState(() {
      _editingVehicle = null;
      _currentDestination = AppDestination.vehicleList;
    });

    _showSnackBar(
      isUpdating
          ? 'Updated ${savedVehicle.vehicleNumber} (${savedVehicle.displayName})'
          : 'Registered ${savedVehicle.vehicleNumber} (${savedVehicle.displayName})',
    );

    await _loadVehicles(
      page: isUpdating ? _currentPage : 0,
      isRefresh: true,
    );
  }

  Future<void> _handleDeleteVehicle(Vehicle vehicle) async {
    if (_deletingVehicleIds.contains(vehicle.id)) return;

    setState(() {
      _deletingVehicleIds.add(vehicle.id);
    });

    try {
      await _repository.deleteVehicle(vehicle.id);
      if (!mounted) return;

      final shouldStepBack = _vehicles.length == 1 && _currentPage > 0;
      final nextPage = shouldStepBack ? _currentPage - 1 : _currentPage;

      setState(() {
        _deletingVehicleIds.remove(vehicle.id);
        _vehicles = _vehicles.where((item) => item.id != vehicle.id).toList();
        if (_totalElements > 0) {
          _totalElements -= 1;
        }
      });

      _showSnackBar('Deleted ${vehicle.vehicleNumber} from fleet');

      await _loadVehicles(page: nextPage, isRefresh: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _deletingVehicleIds.remove(vehicle.id);
      });
      _showSnackBar(error.message, isError: true);
      if (error.isNotFound) {
        await _loadVehicles(isRefresh: true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _deletingVehicleIds.remove(vehicle.id);
      });
      _showSnackBar(
        'Unable to delete ${vehicle.vehicleNumber} right now. Please try again.',
        isError: true,
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.danger : AppColors.textPrimary,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthenticated) {
      return LoginScreen(onLoginSuccess: _handleLogin);
    }

    final isEditing =
        _currentDestination == AppDestination.vehicleForm &&
        _editingVehicle != null;

    final pageTitle = isEditing ? 'Edit Vehicle' : _currentDestination.title;

    final pageSubtitle = isEditing
        ? 'Modify fleet record for ${_editingVehicle!.vehicleNumber}'
        : _currentDestination.subtitle;

    return AppShell(
      currentDestination: _currentDestination,
      pageTitle: pageTitle,
      pageSubtitle: pageSubtitle,
      currentUserEmail: _currentUserEmail,
      apiEnvironmentLabel: widget.apiConfig.environmentLabel,
      apiBaseUrl: widget.apiConfig.baseUrl,
      onSelectDestination: _selectDestination,
      onLogout: _handleLogout,
      child: switch (_currentDestination) {
        AppDestination.vehicleList => VehicleListScreen(
          vehicles: _vehicles,
          totalElements: _totalElements,
          currentPage: _currentPage,
          totalPages: _totalPages,
          pageSize: _pageSize,
          isLoading: _isLoading,
          isRefreshing: _isRefreshing,
          errorMessage: _errorMessage,
          deletingVehicleIds: _deletingVehicleIds,
          onRefresh: () => _loadVehicles(isRefresh: true),
          onPageChanged: (nextPage) => _loadVehicles(page: nextPage),
          onAddVehicle: _openCreateVehicleForm,
          onEditVehicle: _openEditVehicleForm,
          onDeleteVehicle: _handleDeleteVehicle,
        ),
        AppDestination.vehicleForm => VehicleFormScreen(
          key: ValueKey(_editingVehicle?.id),
          initialVehicle: _editingVehicle,
          onSave: _handleSaveVehicle,
          onCancel: () => _selectDestination(AppDestination.vehicleList),
        ),
      },
    );
  }
}
