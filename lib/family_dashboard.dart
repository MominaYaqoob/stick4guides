import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'SignIn.dart';
import 'Participant_Screen.dart';
import 'map_screen.dart'; // Add this line with other imports

class FamilyDashboard extends StatefulWidget {
  @override
  _FamilyDashboardState createState() => _FamilyDashboardState();
}

class _FamilyDashboardState extends State<FamilyDashboard> {
  int _selectedIndex = 0;

  void _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => SignIn()),
    );
  }

  Widget _buildNotificationsTab() {
    User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text("Not authenticated"));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('sos_alerts')
          .where('receivers', arrayContains: user!.uid) // Only friends' alerts
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No SOS notifications yet."));
        }

        List<DocumentSnapshot> alerts = snapshot.data!.docs;

        return ListView.builder(
          itemCount: alerts.length,
          itemBuilder: (context, index) {
            var alert = alerts[index];

            // ✅ Safe fetching: Use containsKey() to check if 'userEmail' exists
            String senderEmail = alert.data().toString().contains('userEmail')
                ? alert['userEmail']
                : "Unknown Email";

            return Card(
              margin: const EdgeInsets.all(8),
              child: ListTile(
                leading: const Icon(Icons.notification_important, color: Colors.red),
                title: Text("🚨 SOS Alert from $senderEmail"),  // ✅ Prevent crash
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Message: ${alert['message']}"),
                    Text("Time: ${alert['timestamp']?.toDate()}"),
                  ],
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () async {
                    await FirebaseFirestore.instance
                        .collection('sos_alerts')
                        .doc(alert.id)
                        .delete();
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> _tabs = [
      Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Stick4Guide',
              style: TextStyle(
                fontSize: 32,  // Match font size in image
                fontWeight: FontWeight.bold,
                color: Colors.blue,  // Match blue color from image
                fontFamily: 'YourCustomFont',  // Set the font family to match the image
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Welcome to Stick4Guide, Your trusted companion for independent mobility ',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.normal,
                color: Colors.blue,  // Match blue text color
                fontFamily: 'YourCustomFont',  // Set the font family to match the image
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      _buildNotificationsTab(),
      StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('live_locations')
            .where('shared_with', arrayContains: FirebaseAuth.instance.currentUser?.uid) // Filter based on friends or family
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final locations = snapshot.data!.docs;
          if (locations.isEmpty) {
            return const Center(child: Text('No active location sharing'));
          }

          // Display all locations of friends or shared users
          return ListView.builder(
            itemCount: locations.length,
            itemBuilder: (context, index) {
              var locationData = locations[index];
              final userId = locationData.id;

              return ListTile(
                title: Text("Location shared by User: $userId"),
                subtitle: Text("Latitude: ${locationData['latitude']}, Longitude: ${locationData['longitude']}"),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MapScreen(blindUserId: userId),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Family',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.group, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ParticipantScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: _tabs[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.blue,
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white70,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.notifications), label: 'Notifications'),
          BottomNavigationBarItem(icon: Icon(Icons.location_on), label: 'Location'),
        ],
      ),
    );
  }
}