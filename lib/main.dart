import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';
import 'SignIn.dart';
import 'blind_dashboard.dart';
import 'family_dashboard.dart';
import 'theme/app_theme.dart';

/// **Background Notification Handler**
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print("🔔 Background Notification Received: ${message.notification?.title}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Stick4Guide',
      theme: buildAppTheme(),
      home: AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  @override
  _AuthWrapperState createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();

    /// **Check if user is logged in and setup Firebase Messaging**
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _setupFirebaseMessaging();
      }
    });
  }

  /// **Setup Firebase Messaging**
  void _setupFirebaseMessaging() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    /// Request Notification Permissions
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print("✅ Notification permission granted.");
    } else {
      print("⚠️ Notification permission denied.");
    }

    /// Save FCM Token only if user is logged in
    User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _saveFCMToken(user.uid);
    }

    /// Listen for Token Refresh
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _updateFCMToken(user.uid, newToken);
      }
    });

    /// **Handle Foreground Notifications**
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print("🔔 Foreground Notification: ${message.notification?.title}");
      _showForegroundNotification(message);
    });

    /// **Handle Notification Click (Background & Terminated State)**
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationClick(message);
    });

    /// **Handle Notification Click (App Terminated)**
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) {
        _handleNotificationClick(message);
      }
    });
  }

  /// **Show Foreground Notification as Dialog**
  void _showForegroundNotification(RemoteMessage message) {
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(message.notification?.title ?? "New Notification"),
          content: Text(message.notification?.body ?? ""),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("OK"),
            ),
          ],
        ),
      );
    }
  }

  /// **Handle Notification Click & Redirect User**
  void _handleNotificationClick(RemoteMessage message) {
    print("🔗 Notification Clicked: ${message.notification?.title}");
    // Yahan aap navigation logic add kar sakte hain (e.g. kisi specific screen pe le jana)
  }

  /// **Save the FCM Token in Firestore**
  void _saveFCMToken(String userId) async {
    String? token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await FirebaseFirestore.instance.collection('Users').doc(userId).update({
        'fcmToken': token,
      });
      print("✅ FCM Token Saved: $token");
    }
  }

  /// **Update Token when refreshed**
  void _updateFCMToken(String userId, String newToken) async {
    await FirebaseFirestore.instance.collection('Users').doc(userId).update({
      'fcmToken': newToken,
    });
    print("🔄 FCM Token Updated: $newToken");
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('⚠️ Error: Something went wrong. Please try again.')),
          );
        }
        if (snapshot.hasData) {
          User? user = snapshot.data;
          return FutureBuilder<String>(
            future: _getUserRole(user!.uid),
            builder: (context, roleSnapshot) {
              if (roleSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (roleSnapshot.hasError) {
                return const Scaffold(
                  body: Center(child: Text('⚠️ Error fetching user role. Please try again.')),
                );
              }
              String userRole = roleSnapshot.data ?? 'None';
              if (userRole == 'Blind') {
                return BlindDashboard();
              } else if (userRole == 'Family') {
                return FamilyDashboard();
              } else {
                return SignIn();
              }
            },
          );
        } else {
          return SignIn();
        }
      },
    );
  }

  /// **Get User Role from Firestore**
  Future<String> _getUserRole(String uid) async {
    try {
      DocumentSnapshot<Map<String, dynamic>> userDoc =
      await FirebaseFirestore.instance.collection('Users').doc(uid).get();
      if (userDoc.exists) {
        final data = userDoc.data();
        return data?['role'] ?? 'None';
      }
      return 'None';
    } catch (e) {
      print("⚠️ Error fetching role: $e");
      return 'Error';
    }
  }
}
