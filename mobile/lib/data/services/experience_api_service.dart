import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_client.dart';

/// Raw calls for banners, FAQs, saved addresses, reminders, usable coupons and
/// the vehicle and payment histories.
class ExperienceApiService {
  ExperienceApiService(this._client);

  final ApiClient _client;

  Future<List<Map<String, dynamic>>> banners() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.banners));

  Future<List<Map<String, dynamic>>> faqs() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.faqs));

  Future<List<Map<String, dynamic>>> availableCoupons() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.availableCoupons));

  Future<List<Map<String, dynamic>>> paymentHistory() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.paymentHistory));

  Future<Map<String, dynamic>> vehicleHistory(String vehicleId) async =>
      asJsonObject(await _client.get(ApiEndpoints.vehicleHistory(vehicleId)));

  // Addresses
  Future<List<Map<String, dynamic>>> addresses() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.addresses));

  Future<Map<String, dynamic>> createAddress(Map<String, dynamic> body) async =>
      asJsonObject(await _client.post(ApiEndpoints.addresses, data: body));

  Future<Map<String, dynamic>> updateAddress(
    String id,
    Map<String, dynamic> body,
  ) async =>
      asJsonObject(await _client.patch(ApiEndpoints.address(id), data: body));

  Future<void> deleteAddress(String id) async {
    await _client.delete(ApiEndpoints.address(id));
  }

  // Reminders
  Future<List<Map<String, dynamic>>> reminders() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.reminders));

  Future<Map<String, dynamic>> createReminder(
          Map<String, dynamic> body) async =>
      asJsonObject(await _client.post(ApiEndpoints.reminders, data: body));

  Future<Map<String, dynamic>> updateReminder(
    String id,
    Map<String, dynamic> body,
  ) async =>
      asJsonObject(await _client.patch(ApiEndpoints.reminder(id), data: body));

  Future<Map<String, dynamic>> completeReminder(String id) async =>
      asJsonObject(await _client.post(ApiEndpoints.reminderComplete(id)));

  Future<Map<String, dynamic>> reopenReminder(String id) async =>
      asJsonObject(await _client.post(ApiEndpoints.reminderReopen(id)));

  Future<void> deleteReminder(String id) async {
    await _client.delete(ApiEndpoints.reminder(id));
  }

  // Admin: banners and FAQs
  Future<List<Map<String, dynamic>>> adminBanners() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.adminBanners));

  Future<Map<String, dynamic>> saveBanner(
    String? id,
    Map<String, dynamic> body,
  ) async =>
      asJsonObject(
        id == null
            ? await _client.post(ApiEndpoints.adminBanners, data: body)
            : await _client.patch(ApiEndpoints.adminBanner(id), data: body),
      );

  Future<void> deleteBanner(String id) async {
    await _client.delete(ApiEndpoints.adminBanner(id));
  }

  Future<List<Map<String, dynamic>>> adminFaqs() async =>
      asJsonObjectList(await _client.get(ApiEndpoints.adminFaqs));

  Future<Map<String, dynamic>> saveFaq(
    String? id,
    Map<String, dynamic> body,
  ) async =>
      asJsonObject(
        id == null
            ? await _client.post(ApiEndpoints.adminFaqs, data: body)
            : await _client.patch(ApiEndpoints.adminFaq(id), data: body),
      );

  Future<void> deleteFaq(String id) async {
    await _client.delete(ApiEndpoints.adminFaq(id));
  }
}
