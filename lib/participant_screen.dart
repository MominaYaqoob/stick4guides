import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'theme/app_theme.dart';

class ParticipantScreen extends StatefulWidget {
  @override
  _ParticipantScreenState createState() => _ParticipantScreenState();
}

class _ParticipantScreenState extends State<ParticipantScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Friends & Requests"),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionHeader("Pending Requests"),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: getPendingRequests(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      "No pending requests",
                      style: TextStyle(color: Colors.grey.shade600),
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                List<Map<String, dynamic>> requests = snapshot.data!;
                return Column(
                  children: requests.map((request) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppColors.primary.withOpacity(0.1),
                                  child: const Icon(Icons.person, color: AppColors.primary),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    request['senderName'],
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => rejectRequest(request),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.error,
                                      side: const BorderSide(color: AppColors.error),
                                    ),
                                    child: const Text("Reject"),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () => acceptRequest(request),
                                    child: const Text("Accept"),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            _sectionHeader("Friends"),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: getFriends(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        Icon(Icons.people_outline, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          "No friends yet",
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                List<Map<String, dynamic>> friends = snapshot.data!;
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: friends.length,
                  itemBuilder: (context, index) {
                    var friend = friends[index];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withOpacity(0.1),
                          child: const Icon(Icons.person, color: AppColors.primary),
                        ),
                        title: Text(friend['friendName']),
                        trailing: TextButton(
                          onPressed: () => unfriend(friend['id']),
                          child: const Text(
                            "Unfriend",
                            style: TextStyle(color: AppColors.error),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 24),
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

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Friend request accepted!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error accepting request: $e')),
      );
    }
  }

  Future<void> rejectRequest(Map<String, dynamic> request) async {
    try {
      await _firestore.collection('friend_requests').doc(request['id']).delete();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Friend request rejected!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error rejecting request: $e')),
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
        const SnackBar(content: Text('Friend removed successfully')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error removing friend: $e')),
      );
    }
  }
}
