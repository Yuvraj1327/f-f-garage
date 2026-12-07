import '../../core/network/api_exception.dart';
import '../models/experience.dart';
import '../services/experience_api_service.dart';

/// Banners, FAQs, saved addresses, maintenance reminders, usable coupons and the
/// vehicle / payment histories. Throws [ApiException] only.
class ExperienceRepository {
  ExperienceRepository(this._service);

  final ExperienceApiService _service;

  T _parse<T>(Map<String, dynamic> json, T Function(Map<String, dynamic>) f) {
    try {
      return f(json);
    } on FormatException {
      throw ApiException.invalidResponse();
    }
  }

  List<T> _parseAll<T>(
    List<Map<String, dynamic>> rows,
    T Function(Map<String, dynamic>) f,
  ) {
    try {
      return rows.map(f).toList();
    } on FormatException {
      throw ApiException.invalidResponse();
    }
  }

  Future<List<HomeBanner>> banners() async =>
      _parseAll(await _service.banners(), HomeBanner.fromJson);

  Future<List<Faq>> faqs() async =>
      _parseAll(await _service.faqs(), Faq.fromJson);

  Future<List<AvailableCoupon>> availableCoupons() async =>
      _parseAll(await _service.availableCoupons(), AvailableCoupon.fromJson);

  Future<List<PaymentHistoryItem>> paymentHistory() async => _parseAll(
        await _service.paymentHistory(),
        PaymentHistoryItem.fromJson,
      );

  Future<VehicleHistory> vehicleHistory(String vehicleId) async => _parse(
        await _service.vehicleHistory(vehicleId),
        VehicleHistory.fromJson,
      );

  // ---- Addresses ------------------------------------------------------------
  Future<List<SavedAddress>> addresses() async =>
      _parseAll(await _service.addresses(), SavedAddress.fromJson);

  Map<String, dynamic> _addressBody({
    required String label,
    required String addressLine,
    required String city,
    required String pincode,
    String? landmark,
    String? state,
    double? latitude,
    double? longitude,
  }) =>
      {
        'label': label.trim(),
        'address_line': addressLine.trim(),
        'landmark': (landmark == null || landmark.trim().isEmpty)
            ? null
            : landmark.trim(),
        'city': city.trim(),
        'state':
            (state == null || state.trim().isEmpty) ? null : state.trim(),
        'pincode': pincode.trim(),
        'latitude': latitude,
        'longitude': longitude,
      };

  Future<SavedAddress> addAddress({
    required String label,
    required String addressLine,
    required String city,
    required String pincode,
    String? landmark,
    String? state,
    double? latitude,
    double? longitude,
    bool makeDefault = false,
  }) async =>
      _parse(
        await _service.createAddress({
          ..._addressBody(
            label: label,
            addressLine: addressLine,
            city: city,
            pincode: pincode,
            landmark: landmark,
            state: state,
            latitude: latitude,
            longitude: longitude,
          )..removeWhere((key, value) => value == null),
          if (makeDefault) 'is_default': true,
        }),
        SavedAddress.fromJson,
      );

  /// Sends the whole form, so a cleared landmark is cleared on the server.
  Future<SavedAddress> updateAddress(
    String id, {
    required String label,
    required String addressLine,
    required String city,
    required String pincode,
    String? landmark,
    String? state,
  }) async =>
      _parse(
        await _service.updateAddress(
          id,
          _addressBody(
            label: label,
            addressLine: addressLine,
            city: city,
            pincode: pincode,
            landmark: landmark,
            state: state,
          )
            ..remove('latitude')
            ..remove('longitude'),
        ),
        SavedAddress.fromJson,
      );

  Future<SavedAddress> setDefaultAddress(String id) async => _parse(
        await _service.updateAddress(id, {'is_default': true}),
        SavedAddress.fromJson,
      );

  Future<void> deleteAddress(String id) => _service.deleteAddress(id);

  // ---- Reminders ------------------------------------------------------------
  Future<List<MaintenanceReminder>> reminders() async =>
      _parseAll(await _service.reminders(), MaintenanceReminder.fromJson);

  Future<MaintenanceReminder> addReminder({
    required String vehicleId,
    required ReminderTask task,
    required String title,
    required DateTime dueDate,
    String? notes,
    bool notify = true,
  }) async =>
      _parse(
        await _service.createReminder({
          'vehicle_id': vehicleId,
          'task': task.apiValue,
          'title': title.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'due_date': _apiDate(dueDate),
          'notify': notify,
        }),
        MaintenanceReminder.fromJson,
      );

  Future<MaintenanceReminder> setReminderNotify(String id, bool notify) async =>
      _parse(
        await _service.updateReminder(id, {'notify': notify}),
        MaintenanceReminder.fromJson,
      );

  Future<MaintenanceReminder> completeReminder(String id) async =>
      _parse(await _service.completeReminder(id), MaintenanceReminder.fromJson);

  Future<MaintenanceReminder> reopenReminder(String id) async =>
      _parse(await _service.reopenReminder(id), MaintenanceReminder.fromJson);

  Future<void> deleteReminder(String id) => _service.deleteReminder(id);

  // ---- Admin: banners and FAQs ---------------------------------------------
  Future<List<HomeBanner>> adminBanners() async =>
      _parseAll(await _service.adminBanners(), HomeBanner.fromJson);

  Future<HomeBanner> saveBanner(String? id, Map<String, dynamic> body) async =>
      _parse(await _service.saveBanner(id, body), HomeBanner.fromJson);

  Future<void> deleteBanner(String id) => _service.deleteBanner(id);

  Future<List<Faq>> adminFaqs() async =>
      _parseAll(await _service.adminFaqs(), Faq.fromJson);

  Future<Faq> saveFaq(String? id, Map<String, dynamic> body) async =>
      _parse(await _service.saveFaq(id, body), Faq.fromJson);

  Future<void> deleteFaq(String id) => _service.deleteFaq(id);

  static String _apiDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
  }
}
