/// Request payload matching both `CreateVehicleRequest` and `UpdateVehicleRequest`
/// in `vms_backend.vms_backend.dto.vehicle`.
class VehicleRequest {
  const VehicleRequest({
    required this.vehicleNumber,
    required this.company,
    required this.type,
    required this.brand,
    required this.model,
    required this.status,
  });

  final String vehicleNumber;
  final String company;
  final String type;
  final String brand;
  final String model;
  final String status;

  Map<String, dynamic> toJson() {
    return {
      'vehicleNumber': vehicleNumber.trim().toUpperCase(),
      'company': company.trim(),
      'type': type.trim(),
      'brand': brand.trim(),
      'model': model.trim(),
      'status': status.trim(),
    };
  }
}

