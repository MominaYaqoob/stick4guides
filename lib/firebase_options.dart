import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase options for stick4guides project.
/// Generated from android/app/google-services.json
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError('iOS is not configured. Add GoogleService-Info.plist.');
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAIWK-Ff28txarnoMI5Z3poqIMR3hW8k3w',
    appId: '1:663485673786:android:057edd7b4d6ec4b8b2a003',
    messagingSenderId: '663485673786',
    projectId: 'stick4guides',
    storageBucket: 'stick4guides.firebasestorage.app',
  );

  /// Web config from Firebase Console (stick4guides-web app).
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCnfK_nhdh7cpjQDtMimM0rD87MsWZUDQ0',
    appId: '1:663485673786:web:c38e31611570bd86b2a003',
    messagingSenderId: '663485673786',
    projectId: 'stick4guides',
    authDomain: 'stick4guides.firebaseapp.com',
    storageBucket: 'stick4guides.firebasestorage.app',
    measurementId: 'G-D1F0RCT8T9',
  );
}
