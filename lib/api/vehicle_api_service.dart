import '../models/paged_response.dart';
import '../models/vehicle.dart';
import '../models/vehicle_request.dart';
import 'api_client.dart';

/// REST service implementing the exact `/api/v1/vehicles` backend contract.
class VehicleApiService {
  const VehicleApiService(this._apiClient);

  static const String _vehiclesPath = '/api/v1/vehicles';

  final ApiClient _apiClient;

  /// `GET /api/v1/vehicles?page={page}&size={size}&sort={sort}`
  Future<PagedResponse<Vehicle>> listVehicles({
    int page = 0,
    int size = 20,
    String sort = 'id,desc',
  }) async {
    final json = await _apiClient.getJson(
      _vehiclesPath,
      queryParameters: {
        'page': '$page',
        'size': '$size',
        'sort': sort,
      },
    );
    return PagedResponse<Vehicle>.fromJson(json, Vehicle.fromJson);
  }

  /// `GET /api/v1/vehicles/{id}`
  Future<Vehicle> getVehicleById(int id) async {
    final json = await _apiClient.getJson('$_vehiclesPath/$id');
    return Vehicle.fromJson(json);
  }

  /// `GET /api/v1/vehicles/by-number/{vehicleNumber}`
  Future<Vehicle> getVehicleByNumber(String vehicleNumber) async {
    final encoded = Uri.encodeComponent(vehicleNumber.trim());
    final json = await _apiClient.getJson('$_vehiclesPath/by-number/$encoded');
    return Vehicle.fromJson(json);
  }

  /// `POST /api/v1/vehicles`
  Future<Vehicle> createVehicle(VehicleRequest request) async {
    final json = await _apiClient.postJson(
      _vehiclesPath,
      body: request.toJson(),
    );
    return Vehicle.fromJson(json);
  }

  /// `PUT /api/v1/vehicles/{id}`
  Future<Vehicle> updateVehicle(int id, VehicleRequest request) async {
    final json = await _apiClient.putJson(
      '$_vehiclesPath/$id',
      body: request.toJson(),
    );
    return Vehicle.fromJson(json);
  }

  /// `DELETE /api/v1/vehicles/{id}`
  Future<void> deleteVehicle(int id) async {
    await _apiClient.delete('$_vehiclesPath/$id');
  }
}

