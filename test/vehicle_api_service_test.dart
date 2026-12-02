import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vms_frontend/api/api_client.dart';
import 'package:vms_frontend/api/api_exception.dart';
import 'package:vms_frontend/api/vehicle_api_service.dart';
import 'package:vms_frontend/config/api_config.dart';
import 'package:vms_frontend/models/vehicle_request.dart';

void main() {
  const testConfig = ApiConfig(
    environment: 'development',
    baseUrl: 'http://localhost:8080',
  );

  group('VehicleApiService contract tests', () {
    test('listVehicles calls GET /api/v1/vehicles with pagination params', () async {
      late Uri capturedUri;
      late String capturedMethod;

      final mockHttp = MockClient((request) async {
        capturedUri = request.url;
        capturedMethod = request.method;
        return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 1,
                'vehicleNumber': 'VMS-4021',
                'company': 'Acme Logistics',
                'type': 'Truck',
                'brand': 'Toyota',
                'model': 'Hilux 4x4',
                'status': 'Active',
                'createdAt': '2026-12-01T10:00:00Z',
                'updatedAt': '2026-12-02T11:30:00Z',
              },
            ],
            'page': 0,
            'size': 20,
            'totalElements': 1,
            'totalPages': 1,
            'first': true,
            'last': true,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = VehicleApiService(
        ApiClient(config: testConfig, httpClient: mockHttp),
      );

      final result = await service.listVehicles(page: 0, size: 20);

      expect(capturedMethod, 'GET');
      expect(capturedUri.path, '/api/v1/vehicles');
      expect(capturedUri.queryParameters['page'], '0');
      expect(capturedUri.queryParameters['size'], '20');
      expect(capturedUri.queryParameters['sort'], 'id,desc');
      expect(result.totalElements, 1);
      expect(result.content.single.vehicleNumber, 'VMS-4021');
      expect(result.content.single.company, 'Acme Logistics');
    });

    test('createVehicle calls POST /api/v1/vehicles with exact 6 fields', () async {
      late Map<String, dynamic> capturedBody;

      final mockHttp = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/vehicles');
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 42,
            ...capturedBody,
            'createdAt': '2026-12-02T12:00:00Z',
            'updatedAt': '2026-12-02T12:00:00Z',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = VehicleApiService(
        ApiClient(config: testConfig, httpClient: mockHttp),
      );

      final created = await service.createVehicle(
        const VehicleRequest(
          vehicleNumber: 'vms-9001',
          company: 'Metro Fleet',
          type: 'Cargo Van',
          brand: 'Ford',
          model: 'Transit',
          status: 'Active',
        ),
      );

      expect(capturedBody.keys.toSet(), {
        'vehicleNumber',
        'company',
        'type',
        'brand',
        'model',
        'status',
      });
      expect(capturedBody['vehicleNumber'], 'VMS-9001');
      expect(created.id, 42);
    });

    test('updateVehicle calls PUT /api/v1/vehicles/{id}', () async {
      final mockHttp = MockClient((request) async {
        expect(request.method, 'PUT');
        expect(request.url.path, '/api/v1/vehicles/7');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'id': 7, ...body}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = VehicleApiService(
        ApiClient(config: testConfig, httpClient: mockHttp),
      );

      final updated = await service.updateVehicle(
        7,
        const VehicleRequest(
          vehicleNumber: 'VMS-7777',
          company: 'Acme Logistics',
          type: 'SUV',
          brand: 'Hyundai',
          model: 'Tucson',
          status: 'In Maintenance',
        ),
      );

      expect(updated.id, 7);
      expect(updated.status, 'In Maintenance');
    });

    test('deleteVehicle calls DELETE /api/v1/vehicles/{id} and accepts 204', () async {
      var called = false;

      final mockHttp = MockClient((request) async {
        expect(request.method, 'DELETE');
        expect(request.url.path, '/api/v1/vehicles/7');
        called = true;
        return http.Response('', 204);
      });

      final service = VehicleApiService(
        ApiClient(config: testConfig, httpClient: mockHttp),
      );

      await service.deleteVehicle(7);
      expect(called, isTrue);
    });

    test('parses backend ApiErrorResponse validation fieldErrors on 400', () async {
      final mockHttp = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'timestamp': '2026-12-02T12:00:00Z',
            'status': 400,
            'error': 'Bad Request',
            'message': 'Validation failed for one or more fields',
            'path': '/api/v1/vehicles',
            'fieldErrors': [
              {
                'field': 'vehicleNumber',
                'message': 'Vehicle number is required',
              },
            ],
          }),
          400,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = VehicleApiService(
        ApiClient(config: testConfig, httpClient: mockHttp),
      );

      expect(
        () => service.createVehicle(
          const VehicleRequest(
            vehicleNumber: '',
            company: 'Acme',
            type: 'Sedan',
            brand: 'Toyota',
            model: 'Camry',
            status: 'Active',
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.isValidationError, 'isValidationError', isTrue)
              .having(
                (e) => e.fieldErrorMap['vehicleNumber'],
                'fieldErrorMap[vehicleNumber]',
                'Vehicle number is required',
              ),
        ),
      );
    });
  });
}

