import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_client.dart';

/// Raw calls to the profile endpoints. Returns JSON; no model mapping here.
class ProfileApiService {
  ProfileApiService(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> fetchMyProfile() async {
    return asJsonObject(await _client.get(ApiEndpoints.myProfile));
  }

  Future<Map<String, dynamic>> updateMyProfile(
    Map<String, dynamic> changes,
  ) async {
    return asJsonObject(
      await _client.patch(ApiEndpoints.myProfile, data: changes),
    );
  }

  /// Sends the picture itself as the request body. Returns the updated profile.
  Future<Map<String, dynamic>> uploadMyPhoto(
    List<int> bytes,
    String contentType,
  ) async {
    return asJsonObject(
      await _client.postBytes(
        ApiEndpoints.myProfilePhoto,
        bytes,
        contentType: contentType,
      ),
    );
  }

  /// Removes the photo. Returns the updated profile.
  Future<Map<String, dynamic>> removeMyPhoto() async {
    return asJsonObject(await _client.delete(ApiEndpoints.myProfilePhoto));
  }
}
