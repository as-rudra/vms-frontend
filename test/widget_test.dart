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
  ApiException? errorOnLoad;
  int _nextId = 100;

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
    final created = Vehicle(
      id: _nextId++,
      vehicleNumber: request.vehicleNumber.trim().toUpperCase(),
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
        content: [
          Vehicle(
            id: 1,
            vehicleNumber: 'VMS-4021',
            company: 'Acme Logistics',
            type: 'Truck',
            brand: 'Toyota',
            model: 'Hilux 4x4',
            status: 'Active',
            createdAt: DateTime.utc(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 2),
          ),
        ],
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

  testWidgets('shows error state and retries successfully', (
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

    repository.errorOnLoad = null;
    await tester.tap(find.text('Retry Connection'));
    await tester.pumpAndSettle();

    expect(find.text('No vehicles registered yet'), findsOneWidget);
  });
}
