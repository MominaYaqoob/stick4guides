import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'send_notification.dart';
import 'SignIn.dart';
import 'friend_list.dart';
import 'location_service.dart';
import 'geo_fence_screen.dart';
import 'theme/app_theme.dart';

class BlindDashboard extends StatelessWidget {
  void _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => SignIn()),
    );
  }

  Future<void> _sendSOS() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        Fluttertoast.showToast(msg: "⚠️ User not authenticated", gravity: ToastGravity.BOTTOM);
        return;
      }

      String uid = user.uid;
      String email = user.email ?? "Unknown Email";

      QuerySnapshot friendsSnapshot = await FirebaseFirestore.instance
          .collection('friends')
          .where('users', arrayContains: uid)
          .get();

      print('Found ${friendsSnapshot.docs.length} friend documents');

      List<String> friendsUids = [];
      for (var doc in friendsSnapshot.docs) {
        List<dynamic> users = doc.get('users');
        if (users is! List || users.length != 2) {
          print('Invalid friend document: ${doc.id}');
          continue;
        }

        try {
          String friendUid = users.firstWhere((id) => id != uid);
          friendsUids.add(friendUid);
        } catch (e) {
          print('Error processing friend document: ${doc.id}');
        }
      }

      print('Friend UIDs: $friendsUids');

      if (friendsUids.isEmpty) {
        Fluttertoast.showToast(msg: "⚠️ No friends found!", gravity: ToastGravity.BOTTOM);
        return;
      }

      await FirebaseFirestore.instance.collection('sos_alerts').add({
        'userId': uid,
        'userEmail': email,
        'receivers': friendsUids,
        'timestamp': FieldValue.serverTimestamp(),
        'message': '🚨 Emergency! Help needed!',
      });

      int successfulNotifications = 0;
      for (String friendUid in friendsUids) {
        try {
          DocumentSnapshot friendDoc = await FirebaseFirestore.instance
              .collection('Users')
              .doc(friendUid)
              .get();

          if (!friendDoc.exists) {
            print('User document not found for UID: $friendUid');
            continue;
          }

          String? receiverToken = friendDoc.get('fcmToken');

          if (receiverToken == null || receiverToken.isEmpty) {
            print('No FCM token for user: $friendUid');
            continue;
          }

          await NotificationService.sendSOSNotification(
            token: receiverToken,
            title: "🚨 SOS Alert!",
            body: "Your friend ($email) needs help!",
          );

          successfulNotifications++;
        } catch (e) {
          print('Error sending to $friendUid: $e');
        }
      }

      Fluttertoast.showToast(
          msg: "✅ SOS sent to $successfulNotifications friends!",
          gravity: ToastGravity.BOTTOM
      );

    } catch (e) {
      Fluttertoast.showToast(msg: "⚠️ Error sending SOS: ${e.toString()}", gravity: ToastGravity.BOTTOM);
      print('Full error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Blind Dashboard"),
        actions: [
          IconButton(
            tooltip: 'Friends',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => FriendsListScreen()),
              );
            },
            icon: const Icon(Icons.people_outline),
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 24),
              Image.asset(
                'assets/logo.png',
                height: 72,
                width: 72,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.visibility,
                  size: 64,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Stick4Guide",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Quick access to safety features",
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 32),
              Expanded(
                child: ListView(
                  children: [
                    DashboardActionCard(
                      icon: Icons.sos,
                      iconColor: AppColors.sos,
                      label: "SOS",
                      subtitle: "Send emergency alert to friends",
                      onPressed: () async => await _sendSOS(),
                    ),
                    const SizedBox(height: 12),
                    DashboardActionCard(
                      icon: Icons.share_location,
                      iconColor: AppColors.primary,
                      label: "Map Sharing",
                      subtitle: "Share or stop live location",
                      onPressed: () async {
                        try {
                          bool hasPermission = await LocationService.checkPermission();
                          if (!hasPermission) {
                            Fluttertoast.showToast(msg: "Location permission required");
                            return;
                          }

                          final user = FirebaseAuth.instance.currentUser;
                          if (user == null) {
                            Fluttertoast.showToast(msg: "User not logged in");
                            return;
                          }

                          final doc = await FirebaseFirestore.instance
                              .collection('live_locations')
                              .doc(user.uid)
                              .get();

                          if (doc.exists) {
                            await LocationService.stopSharing();
                            Fluttertoast.showToast(msg: "❌ Stopped sharing location");
                          } else {
                            await LocationService.startSharing();
                            Fluttertoast.showToast(msg: "✅ Sharing location with friends!");
                          }
                        } catch (e) {
                          Fluttertoast.showToast(
                              msg: "🔥 Error: ${e.toString()}",
                              gravity: ToastGravity.TOP
                          );
                          print("Map Sharing Error: $e");
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DashboardActionCard(
                      icon: Icons.fence,
                      iconColor: AppColors.primaryDark,
                      label: "Geo-Fencing",
                      subtitle: "Set safe zone with alarm alert",
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => GeoFenceScreen()),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardActionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String subtitle;
  final VoidCallback onPressed;

  const DashboardActionCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.subtitle,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
