import 'dart:convert';
import 'package:http/http.dart' as http;
import 'config/app_config.dart';

class NotificationService {
  static Future<void> sendSOSNotification({
    required String token,
    required String title,
    required String body,
  }) async {
    try {
      final serverKey = AppConfig.fcmServerKey;
      if (serverKey == 'YOUR_SERVER_KEY_HERE' || serverKey.isEmpty) {
        print('❌ FCM server key not configured. Set AppConfig.fcmServerKey in lib/config/app_config.dart');
        return;
      }

      var url = Uri.parse("https://fcm.googleapis.com/fcm/send");

      var payload = jsonEncode({
        "to": token,
        "notification": {
          "title": title,
          "body": body,
          "sound": "default",
        },
        "priority": "high",
      });

      var response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "key=$serverKey",
        },
        body: payload,
      );

      if (response.statusCode == 200) {
        print("✅ Notification Sent to Token: $token");
      } else {
        print("❌ Failed to send notification: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      print("❌ Error Sending SOS Notification: $e");
    }
  }
}
