import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ParticipantScreen extends StatefulWidget {
  @override
  _ParticipantScreenState createState() => _ParticipantScreenState();
}

class _ParticipantScreenState extends State<ParticipantScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue, // Background color
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white), // Back arrow
          onPressed: () => Navigator.pop(context),
        ),
        title: Center(
          child: Text(
            "Stick4Guide",
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Colors.white, // White text
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            /// Requests Title
            SizedBox(height: 30),
            Text(
              "Requests",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            SizedBox(height: 10),

            /// Pending Friend Requests
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: getPendingRequests(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return SizedBox();
                }

                List<Map<String, dynamic>> requests = snapshot.data!;
                return Column(
                  children: requests.map((request) {
                    return Card(
                      margin: EdgeInsets.all(10),
                      color: Colors.blue.shade100,
                      child: Padding(
                        padding: const EdgeInsets.all(10.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            /// Sender Email + Icon + Accept Button Inline
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: Colors.blue,
                                      child: Icon(Icons.person, color: Colors.white),
                                    ),
                                    SizedBox(width: 10),
                                    Text(
                                      request['senderName'],
                                      style: TextStyle(fontSize: 16),
                                    ),
                                  ],
                                ),
                                TextButton(
                                  onPressed: () => acceptRequest(request),
                                  child: Text("Accept",
                                      style: TextStyle(color: Colors.green)),
                                ),
                              ],
                            ),

                            /// Reject Button Below
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => rejectRequest(request),
                                child: Text("Reject",
                                    style: TextStyle(color: Colors.red)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            /// Friends List
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: getFriends(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(child: Text("No friends yet"));
                }

                List<Map<String, dynamic>> friends = snapshot.data!;
                return Column(
                  children: [
                    SizedBox(height: 30),
                    Text(
                      "Friends",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: NeverScrollableScrollPhysics(),
                      itemCount: friends.length,
                      itemBuilder: (context, index) {
                        var friend = friends[index];
                        return Card(
                          margin: EdgeInsets.all(10),
                          color: Colors.blue.shade100,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.blue,
                              child: Icon(Icons.person, color: Colors.white),
                            ),
                            title: Text(friend['friendName']),
                            trailing: TextButton(
                              onPressed: () => unfriend(friend['id']),
                              child: Text("Unfriend",
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Stream<List<Map<String, dynamic>>> getPendingRequests() {
    String? uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream.empty();

    return _firestore
        .collection('friend_requests')
        .where('to', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .asyncMap((snapshot) async {
      List<Map<String, dynamic>> requests = [];

      for (var doc in snapshot.docs) {
        Map<String, dynamic> data = doc.data();
        DocumentSnapshot senderSnapshot =
        await _firestore.collection('Users').doc(data['from']).get();
        String senderName =
        senderSnapshot.exists ? senderSnapshot['email'] : 'Unknown';

        requests.add({
          'id': doc.id,
          'from': data['from'],
          'to': data['to'],
          'status': data['status'],
          'senderName': senderName,
        });
      }
      return requests;
    });
  }

  Future<void> acceptRequest(Map<String, dynamic> request) async {
    try {
      String senderId = request['from'];
      String receiverId = _auth.currentUser!.uid;

      DocumentReference requestRef =
      _firestore.collection('friend_requests').doc(request['id']);
      DocumentReference friendsRef =
      _firestore.collection('friends').doc('$senderId-$receiverId');

      await _firestore.runTransaction((transaction) async {
        transaction.set(friendsRef, {
          'users': [senderId, receiverId],
          'createdAt': FieldValue.serverTimestamp(),
        });
        transaction.delete(requestRef);
      });

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Friend request accepted!'),
      ));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Error accepting request: $e'),
      ));
    }
  }

  Future<void> rejectRequest(Map<String, dynamic> request) async {
    try {
      await _firestore.collection('friend_requests').doc(request['id']).delete();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Friend request rejected!'),
      ));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error rejecting request: $e')),
      );
    }
  }

  Stream<List<Map<String, dynamic>>> getFriends() {
    String? uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream.empty();

    return _firestore
        .collection('friends')
        .where('users', arrayContains: uid)
        .snapshots()
        .asyncMap((snapshot) async {
      List<Map<String, dynamic>> friends = [];

      for (var doc in snapshot.docs) {
        List users = doc['users'];
        String friendId = users.firstWhere((id) => id != uid);

        DocumentSnapshot friendSnapshot =
        await _firestore.collection('Users').doc(friendId).get();
        String friendName =
        friendSnapshot.exists ? friendSnapshot['email'] : 'Unknown';

        friends.add({
          'id': doc.id,
          'friendId': friendId,
          'friendName': friendName,
        });
      }
      return friends;
    });
  }

  Future<void> unfriend(String friendDocId) async {
    try {
      await _firestore.collection('friends').doc(friendDocId).delete();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Friend removed successfully')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error removing friend: $e')),
      );
    }
  }
}
