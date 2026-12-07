import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/models/vehicle.dart';
import 'package:ff_garage/data/repositories/vehicle_repository.dart';

Vehicle vehicle({
  String id = 'v1',
  VehicleType type = VehicleType.scooter,
  String registration = 'MH12AB1234',
  String make = 'TVS',
  String model = 'Jupiter',
  String? nickname,
  int? manufacturingYear,
  bool isDefault = false,
}) =>
    Vehicle(
      id: id,
      type: type,
      registration: registration,
      make: make,
      model: model,
      nickname: nickname,
      manufacturingYear: manufacturingYear,
      isDefault: isDefault,
    );

/// Stands in for `/vehicles`: an in-memory list that behaves like the server
/// (duplicate registrations are refused). Set [error] to make calls fail.
class FakeVehicleRepository implements VehicleRepository {
  FakeVehicleRepository([List<Vehicle>? initial]) : items = [...?initial];

  final List<Vehicle> items;
  ApiException? error;
  int _next = 100;
  int lists = 0;

  void _check() {
    if (error != null) throw error!;
  }

  void _unique(String registration, String? ignoreId) {
    if (items.any((v) => v.registration == registration && v.id != ignoreId)) {
      throw const ApiException(
        type: ApiErrorType.conflict,
        message: 'You have already saved this vehicle',
        statusCode: 409,
      );
    }
  }

  @override
  Future<List<Vehicle>> list() async {
    lists++;
    _check();
    return [...items];
  }

  @override
  Future<Vehicle> add({
    required VehicleType type,
    required String registration,
    required String make,
    required String model,
    String? nickname,
    int? manufacturingYear,
    bool makeDefault = false,
  }) async {
    _check();
    _unique(registration, null);
    final isDefault = makeDefault || items.isEmpty;
    if (isDefault) _clearDefault();
    final saved = Vehicle(
      id: 'v${_next++}',
      type: type,
      registration: registration,
      make: make,
      model: model,
      nickname: (nickname == null || nickname.trim().isEmpty)
          ? null
          : nickname.trim(),
      manufacturingYear: manufacturingYear,
      isDefault: isDefault,
    );
    items.add(saved);
    return saved;
  }

  @override
  Future<Vehicle> update(
    String id, {
    required VehicleType type,
    required String registration,
    required String make,
    required String model,
    String? nickname,
    int? manufacturingYear,
  }) async {
    _check();
    _unique(registration, id);
    final saved = Vehicle(
      id: id,
      type: type,
      registration: registration,
      make: make,
      model: model,
      nickname: (nickname == null || nickname.trim().isEmpty)
          ? null
          : nickname.trim(),
      manufacturingYear: manufacturingYear,
      isDefault: items.firstWhere((v) => v.id == id).isDefault,
    );
    items[items.indexWhere((v) => v.id == id)] = saved;
    return saved;
  }

  void _clearDefault() {
    for (var i = 0; i < items.length; i++) {
      final v = items[i];
      if (v.isDefault) {
        items[i] = Vehicle(
          id: v.id,
          type: v.type,
          registration: v.registration,
          make: v.make,
          model: v.model,
          nickname: v.nickname,
          manufacturingYear: v.manufacturingYear,
        );
      }
    }
  }

  @override
  Future<Vehicle> setDefault(String id) async {
    _check();
    _clearDefault();
    final i = items.indexWhere((v) => v.id == id);
    final v = items[i];
    items[i] = Vehicle(
      id: v.id,
      type: v.type,
      registration: v.registration,
      make: v.make,
      model: v.model,
      nickname: v.nickname,
      manufacturingYear: v.manufacturingYear,
      isDefault: true,
    );
    return items[i];
  }

  @override
  Future<void> delete(String id) async {
    _check();
    items.removeWhere((v) => v.id == id);
  }
}
