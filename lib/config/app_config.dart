/// App configuration values that must be set from Firebase / Google Cloud Console.
class AppConfig {
  /// Google Maps API key (AndroidManifest + web/index.html).
  /// Enable "Maps JavaScript API" in Google Cloud Console for Chrome.
  static const String googleMapsApiKey = 'AIzaSyAu1MUwH36EFUJveIoojU2Ucp4NByIW5vI';

  /// Set to true after enabling "Maps JavaScript API" in Google Cloud Console.
  /// Until then, Chrome uses a status panel instead of the map (geo-fence still works).
  static const bool enableGoogleMapsOnWeb = false;

  /// FCM legacy server key from Firebase Console:
  /// Project Settings > Cloud Messaging > Server key
  ///
  /// Note: Google deprecated the legacy FCM API. If notifications fail,
  /// use Firebase Cloud Functions with FCM HTTP v1 instead.
  static const String fcmServerKey = 'YOUR_SERVER_KEY_HERE';
}
