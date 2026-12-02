import 'package:flutter/material.dart';

/// Standard status presets and UI classification helpers for backend `status` strings.
///
/// Because the Spring Boot backend stores `status` as a free-form `String`
/// (max 30 chars), the frontend preserves exact backend values while mapping
/// common statuses to consistent visual badges and KPI summaries.
enum VehicleStatusCategory {
  active('Active', Icons.check_circle_outline),
  maintenance('In Maintenance', Icons.build_circle_outlined),
  inactive('Inactive', Icons.pause_circle_outline),
  other('Other', Icons.info_outline);

  const VehicleStatusCategory(this.defaultLabel, this.icon);

  final String defaultLabel;
  final IconData icon;

  /// Preset values offered in the form dropdown and filter bar.
  static const List<String> standardValues = [
    'Active',
    'In Maintenance',
    'Inactive',
  ];

  /// Classifies any backend status string case-insensitively.
  static VehicleStatusCategory fromStatus(String status) {
    final normalized = status.trim().toLowerCase().replaceAll('_', ' ');
    if (normalized == 'active' || normalized == 'available') {
      return VehicleStatusCategory.active;
    }
    if (normalized.contains('maint') ||
        normalized.contains('service') ||
        normalized.contains('repair')) {
      return VehicleStatusCategory.maintenance;
    }
    if (normalized == 'inactive' ||
        normalized == 'standby' ||
        normalized == 'retired' ||
        normalized == 'unavailable') {
      return VehicleStatusCategory.inactive;
    }
    return VehicleStatusCategory.other;
  }
}

/// Helper utilities for vehicle `type` display icons and preset suggestions.
class VehicleTypeHelper {
  const VehicleTypeHelper._();

  static const List<String> standardValues = [
    'Sedan',
    'SUV',
    'Cargo Van',
    'Truck',
    'Electric (EV)',
  ];

  static IconData iconFor(String type) {
    final normalized = type.trim().toLowerCase();
    if (normalized.contains('truck') || normalized.contains('pickup')) {
      return Icons.local_shipping_outlined;
    }
    if (normalized.contains('van') || normalized.contains('bus')) {
      return Icons.airport_shuttle_outlined;
    }
    if (normalized.contains('electric') || normalized == 'ev') {
      return Icons.electric_car_outlined;
    }
    if (normalized.contains('suv')) {
      return Icons.directions_car_filled_outlined;
    }
    if (normalized.contains('motor') || normalized.contains('bike')) {
      return Icons.two_wheeler_outlined;
    }
    return Icons.directions_car_outlined;
  }
}

/// Core domain model matching `vms_backend.vms_backend.dto.vehicle.VehicleResponse`.
class Vehicle {
  const Vehicle({
    required this.id,
    required this.vehicleNumber,
    required this.company,
    required this.type,
    required this.brand,
    required this.model,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    final rawCreatedAt = json['createdAt'] as String?;
    final rawUpdatedAt = json['updatedAt'] as String?;

    return Vehicle(
      id: (json['id'] as num).toInt(),
      vehicleNumber: (json['vehicleNumber'] as String?) ?? '',
      company: (json['company'] as String?) ?? '',
      type: (json['type'] as String?) ?? '',
      brand: (json['brand'] as String?) ?? '',
      model: (json['model'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      createdAt: rawCreatedAt != null ? DateTime.tryParse(rawCreatedAt) : null,
      updatedAt: rawUpdatedAt != null ? DateTime.tryParse(rawUpdatedAt) : null,
    );
  }

  final int id;
  final String vehicleNumber;
  final String company;
  final String type;
  final String brand;
  final String model;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Full display title for the vehicle (e.g., "Toyota Hilux 4x4").
  String get displayName => '$brand $model'.trim();

  VehicleStatusCategory get statusCategory =>
      VehicleStatusCategory.fromStatus(status);

  IconData get typeIcon => VehicleTypeHelper.iconFor(type);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'vehicleNumber': vehicleNumber,
      'company': company,
      'type': type,
      'brand': brand,
      'model': model,
      'status': status,
      if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    };
  }

  Vehicle copyWith({
    int? id,
    String? vehicleNumber,
    String? company,
    String? type,
    String? brand,
    String? model,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Vehicle(
      id: id ?? this.id,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      company: company ?? this.company,
      type: type ?? this.type,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
