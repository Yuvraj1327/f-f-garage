import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_client.dart';

/// Raw calls to the notification endpoints: the customer's own, or (with
/// [admin]) the administrator's own feed. Each user only ever sees their own.
class NotificationApiService {
  NotificationApiService(this._client, {this.admin = false});

  final ApiClient _client;
  final bool admin;

  String get _list =>
      admin ? ApiEndpoints.adminNotifications : ApiEndpoints.notifications;
  String get _unread => admin
      ? ApiEndpoints.adminNotificationsUnreadCount
      : ApiEndpoints.notificationsUnreadCount;
  String get _read => admin
      ? ApiEndpoints.adminNotificationsRead
      : ApiEndpoints.notificationsRead;

  Future<Map<String, dynamic>> list(Map<String, dynamic> query) async =>
      asJsonObject(
        await _client.get(_list, queryParameters: query),
      );

  Future<Map<String, dynamic>> unreadCount() async => asJsonObject(
        await _client.get(_unread),
      );

  Future<Map<String, dynamic>> markRead(List<String>? ids) async =>
      asJsonObject(
        await _client.post(
          _read,
          data: {if (ids != null) 'ids': ids},
        ),
      );
}
