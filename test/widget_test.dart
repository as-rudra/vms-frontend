import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vms_frontend/api/api_exception.dart';
import 'package:vms_frontend/config/api_config.dart';
import 'package:vms_frontend/data/vehicle_repository.dart';
import 'package:vms_frontend/main.dart';
import 'package:vms_frontend/models/paged_response.dart';
import 'package:vms_frontend/models/vehicle.dart';
import 'package:vms_frontend/models/vehicle_request.dart';

class _FakeVehicleRepository implements VehicleRepository {
  _FakeVehicleRepository({
    List<Vehicle>? initialVehicles,
    this.loadCompleter,
    this.errorOnLoad,
  }) : _vehicles = List<Vehicle>.of(initialVehicles ?? const []);

  final List<Vehicle> _vehicles;
  Completer<PagedResponse<Vehicle>>? loadCompleter;
  Completer<void>? deleteCompleter;
  ApiException? errorOnLoad;
  ApiException? errorOnSave;
  ApiException? errorOnDelete;
  int _nextId = 100;

  List<Vehicle> get currentVehicles => List<Vehicle>.unmodifiable(_vehicles);

  @override
  Future<PagedResponse<Vehicle>> fetchVehicles({
    int page = 0,
    int size = 20,
    String sort = 'id,desc',
  }) async {
    if (loadCompleter != null) {
      return loadCompleter!.future;
    }
    if (errorOnLoad != null) {
      throw errorOnLoad!;
    }
    return PagedResponse<Vehicle>(
      content: List<Vehicle>.unmodifiable(_vehicles),
      page: page,
      size: size,
      totalElements: _vehicles.length,
      totalPages: _vehicles.isEmpty ? 0 : 1,
      first: true,
      last: true,
    );
  }

  @override
  Future<Vehicle> fetchVehicleById(int id) async {
    return _vehicles.firstWhere((v) => v.id == id);
  }

  @override
  Future<Vehicle> fetchVehicleByNumber(String vehicleNumber) async {
    return _vehicles.firstWhere((v) => v.vehicleNumber == vehicleNumber);
  }

  @override
  Future<Vehicle> createVehicle(VehicleRequest request) async {
    if (errorOnSave != null) {
      throw errorOnSave!;
    }
    final normalized = request.vehicleNumber.trim().toUpperCase();
    if (_vehicles.any((v) => v.vehicleNumber == normalized)) {
      throw ApiException.fromJson({
        'status': 409,
        'error': 'Conflict',
        'message': "Vehicle with vehicleNumber '$normalized' already exists",
        'path': '/api/v1/vehicles',
      }, statusCode: 409);
    }

    final created = Vehicle(
      id: _nextId++,
      vehicleNumber: normalized,
      company: request.company.trim(),
      type: request.type.trim(),
      brand: request.brand.trim(),
      model: request.model.trim(),
      status: request.status.trim(),
      createdAt: DateTime.utc(2026, 12, 2, 12, 0),
      updatedAt: DateTime.utc(2026, 12, 2, 12, 0),
    );
    _vehicles.insert(0, created);
    return created;
  }

  @override
  Future<Vehicle> updateVehicle(int id, VehicleRequest request) async {
    if (errorOnSave != null) {
      throw errorOnSave!;
    }
    final index = _vehicles.indexWhere((v) => v.id == id);
    final updated = Vehicle(
      id: id,
      vehicleNumber: request.vehicleNumber.trim().toUpperCase(),
      company: request.company.trim(),
      type: request.type.trim(),
      brand: request.brand.trim(),
      model: request.model.trim(),
      status: request.status.trim(),
      updatedAt: DateTime.utc(2026, 12, 2, 13, 0),
    );
    _vehicles[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteVehicle(int id) async {
    if (deleteCompleter != null) {
      await deleteCompleter!.future;
    }
    if (errorOnDelete != null) {
      throw errorOnDelete!;
    }
    _vehicles.removeWhere((v) => v.id == id);
  }

  @override
  void dispose() {}
}

void main() {
  const testConfig = ApiConfig(
    environment: 'development',
    baseUrl: 'http://localhost:8080',
  );

  Vehicle sampleVehicle({
    int id = 1,
    String vehicleNumber = 'VMS-4021',
    String company = 'Acme Logistics',
    String type = 'Truck',
    String brand = 'Toyota',
    String model = 'Hilux 4x4',
    String status = 'Active',
  }) {
    return Vehicle(
      id: id,
      vehicleNumber: vehicleNumber,
      company: company,
      type: type,
      brand: brand,
      model: model,
      status: status,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
    );
  }

  Future<void> signIn(WidgetTester tester) async {
    expect(find.text('Sign in to VMS Admin'), findsOneWidget);
    await tester.tap(find.text('Sign In to Dashboard'));
    await tester.pump();
  }

  testWidgets('shows loading state then renders vehicles from repository', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final completer = Completer<PagedResponse<Vehicle>>();
    final repository = _FakeVehicleRepository(loadCompleter: completer);

    await tester.pumpWidget(
      VmsAdminApp(apiConfig: testConfig, vehicleRepository: repository),
    );
    await signIn(tester);

    expect(find.text('Loading vehicles...'), findsOneWidget);

    completer.complete(
      PagedResponse<Vehicle>(
        content: [sampleVehicle()],
        page: 0,
        size: 20,
        totalElements: 1,
        totalPages: 1,
        first: true,
        last: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Total Vehicles'), findsOneWidget);
    expect(find.text('VMS-4021'), findsOneWidget);
    expect(find.text('Acme Logistics'), findsOneWidget);
    expect(find.text('Toyota Hilux 4x4'), findsOneWidget);
  });

  testWidgets('shows empty state when backend returns no vehicles', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repository = _FakeVehicleRepository(initialVehicles: const []);

    await tester.pumpWidget(
      VmsAdminApp(apiConfig: testConfig, vehicleRepository: repository),
    );
    await signIn(tester);
    await tester.pumpAndSettle();

    expect(find.text('No vehicles registered yet'), findsOneWidget);
  });

  testWidgets('shows error state with placeholder stats and retries successfully', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repository = _FakeVehicleRepository(
      errorOnLoad: const ApiException(
        message: 'Backend unavailable',
        isNetworkError: true,
      ),
    );

    await tester.pumpWidget(
      VmsAdminApp(apiConfig: testConfig, vehicleRepository: repository),
    );
    await signIn(tester);
    await tester.pumpAndSettle();

    expect(find.text('Unable to load vehicles'), findsOneWidget);
    expect(find.text('Backend unavailable'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));

    repository.errorOnLoad = null;
    await tester.tap(find.text('Retry Connection'));
    await tester.pumpAndSettle();

    expect(find.text('No vehicles registered yet'), findsOneWidget);
  });

  testWidgets('registers vehicle, handles 409 duplicate error inline, and edits vehicle', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repository = _FakeVehicleRepository(
      initialVehicles: [sampleVehicle(id: 1, vehicleNumber: 'VMS-4021')],
    );

    await tester.pumpWidget(
      VmsAdminApp(apiConfig: testConfig, vehicleRepository: repository),
    );
    await signIn(tester);
    await tester.pumpAndSettle();

    // Open Register Vehicle screen
    await tester.tap(find.widgetWithText(FilledButton, 'Register Vehicle'));
    await tester.pumpAndSettle();
    expect(find.text('Register New Vehicle'), findsOneWidget);

    // Fill with duplicate vehicleNumber first -> expect 409 inline + banner error
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Vehicle Number *'),
      'vms-4021',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Company *'),
      'Metro Fleet',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Vehicle Type *'),
      'Van',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Brand *'),
      'Ford',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Model *'),
      'Transit',
    );

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Register Vehicle'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Register Vehicle'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        "Vehicle number 'VMS-4021' is already registered. Please enter a different vehicle number.",
      ),
      findsOneWidget,
    );
    expect(find.text('This vehicle number is already registered'), findsOneWidget);

    // Fix vehicleNumber and submit -> creates vehicle and returns to list
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Vehicle Number *'),
      'VMS-5000',
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Register Vehicle'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Register Vehicle'));
    await tester.pumpAndSettle();

    expect(find.text('VMS-5000'), findsOneWidget);
    expect(find.text('Metro Fleet'), findsOneWidget);

    // Edit newly created vehicle (first row in list)
    await tester.tap(find.widgetWithText(OutlinedButton, 'Edit').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Vehicle (VMS-5000)'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Company *'),
      'Metro Fleet Prime',
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save Changes'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Metro Fleet Prime'), findsOneWidget);
  });

  testWidgets('deletes vehicle only after backend success and preserves item on failure', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repository = _FakeVehicleRepository(
      initialVehicles: [sampleVehicle(id: 1, vehicleNumber: 'VMS-4021')],
    );

    await tester.pumpWidget(
      VmsAdminApp(apiConfig: testConfig, vehicleRepository: repository),
    );
    await signIn(tester);
    await tester.pumpAndSettle();

    // 1) Backend failure during delete keeps vehicle in list
    repository.errorOnDelete = const ApiException(
      statusCode: 500,
      message: 'A server error occurred while processing your request. Please try again later.',
    );

    final deleteButton = find.widgetWithText(OutlinedButton, 'Delete');
    await tester.ensureVisible(deleteButton);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Vehicle').last);
    await tester.pumpAndSettle();

    expect(find.text('VMS-4021'), findsOneWidget);
    expect(repository.currentVehicles, hasLength(1));

    // 2) Pending backend delete keeps vehicle visible with "Deleting..." until resolved
    repository.errorOnDelete = null;
    final deleteCompleter = Completer<void>();
    repository.deleteCompleter = deleteCompleter;

    await tester.ensureVisible(deleteButton);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Vehicle').last);
    await tester.pump();

    expect(find.text('Deleting...'), findsOneWidget);
    expect(find.text('VMS-4021'), findsOneWidget);

    deleteCompleter.complete();
    await tester.pumpAndSettle();

    expect(find.text('No vehicles registered yet'), findsOneWidget);
    expect(repository.currentVehicles, isEmpty);
  });
}
