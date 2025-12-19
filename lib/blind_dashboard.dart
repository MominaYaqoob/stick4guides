import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'send_notification.dart'; // Import Notification Service
import 'SignIn.dart';
import 'friend_list.dart'; // Friends List Screen
import 'location_service.dart';
import 'geo_fence_screen.dart';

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

      // 1. Get friends from 'friends' collection
      QuerySnapshot friendsSnapshot = await FirebaseFirestore.instance
          .collection('friends')
          .where('users', arrayContains: uid)
          .get();

      // Debug: Print number of friends found
      print('Found ${friendsSnapshot.docs.length} friend documents');

      List<String> friendsUids = [];
      for (var doc in friendsSnapshot.docs) {
        List<dynamic> users = doc.get('users');
        // Handle potential errors in data structure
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

      // Debug: Print friend UIDs
      print('Friend UIDs: $friendsUids');

      if (friendsUids.isEmpty) {
        Fluttertoast.showToast(msg: "⚠️ No friends found!", gravity: ToastGravity.BOTTOM);
        return;
      }

      // 2. Save SOS alert
      await FirebaseFirestore.instance.collection('sos_alerts').add({
        'userId': uid,
        'userEmail': email,
        'receivers': friendsUids,
        'timestamp': FieldValue.serverTimestamp(),
        'message': '🚨 Emergency! Help needed!',
      });

      // 3. Send notifications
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
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.blue,
        elevation: 0,
        title: const Text(
          "Blind",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => FriendsListScreen()),
              );
            },
            icon: const Icon(Icons.person_add, color: Colors.white),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 10),
            const Text(
              "Stick4Guide",
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 30),
            ButtonWidget(label: "SOS", onPressed: () async => await _sendSOS()),
            const SizedBox(height: 20),
            ButtonWidget(
              label: "Map Sharing",
              onPressed: () async {
                try {
                  // Check permissions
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

                  // Toggle sharing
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
            const SizedBox(height: 20),
            //ButtonWidget(label: "Geo-Fencing", onPressed: () {}),
            ButtonWidget(
              label: "Geo-Fencing",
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
    );
  }
}

class ButtonWidget extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const ButtonWidget({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
