import '../api/vehicle_api_service.dart';
import '../models/paged_response.dart';
import '../models/vehicle.dart';
import '../models/vehicle_request.dart';

/// Clean data-layer abstraction consumed by UI screens so widgets never
/// perform raw HTTP requests directly.
abstract class VehicleRepository {
  Future<PagedResponse<Vehicle>> fetchVehicles({
    int page = 0,
    int size = 20,
    String sort = 'id,desc',
  });

  Future<Vehicle> fetchVehicleById(int id);

  Future<Vehicle> fetchVehicleByNumber(String vehicleNumber);

  Future<Vehicle> createVehicle(VehicleRequest request);

  Future<Vehicle> updateVehicle(int id, VehicleRequest request);

  Future<void> deleteVehicle(int id);

  void dispose() {}
}

/// Production repository backed by the Spring Boot REST API.
class RemoteVehicleRepository implements VehicleRepository {
  RemoteVehicleRepository(this._apiService, {this.onDispose});

  final VehicleApiService _apiService;
  final void Function()? onDispose;

  @override
  Future<PagedResponse<Vehicle>> fetchVehicles({
    int page = 0,
    int size = 20,
    String sort = 'id,desc',
  }) {
    return _apiService.listVehicles(page: page, size: size, sort: sort);
  }

  @override
  Future<Vehicle> fetchVehicleById(int id) {
    return _apiService.getVehicleById(id);
  }

  @override
  Future<Vehicle> fetchVehicleByNumber(String vehicleNumber) {
    return _apiService.getVehicleByNumber(vehicleNumber);
  }

  @override
  Future<Vehicle> createVehicle(VehicleRequest request) {
    return _apiService.createVehicle(request);
  }

  @override
  Future<Vehicle> updateVehicle(int id, VehicleRequest request) {
    return _apiService.updateVehicle(id, request);
  }

  @override
  Future<void> deleteVehicle(int id) {
    return _apiService.deleteVehicle(id);
  }

  @override
  void dispose() {
    onDispose?.call();
  }
}

