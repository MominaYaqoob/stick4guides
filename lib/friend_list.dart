import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FriendsListScreen extends StatefulWidget {
  @override
  _FriendsListScreenState createState() => _FriendsListScreenState();
}

class _FriendsListScreenState extends State<FriendsListScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<Map<String, dynamic>> allUsers = [];
  List<Map<String, dynamic>> friendsList = [];
  List<Map<String, dynamic>> pendingRequests = [];
  String searchText = '';

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _loadFriends();
    _loadPendingRequests();
  }

  Future<void> _loadUsers() async {
    try {
      QuerySnapshot querySnapshot = await _firestore
          .collection('Users')
          .where('role', isEqualTo: 'Family')
          .get();

      setState(() {
        allUsers = querySnapshot.docs.map((doc) {
          return {
            'id': doc.id,
            'email': doc['email'],
          };
        }).toList();
      });
    } catch (e) {
      print('Error fetching users: $e');
    }
  }

  Future<void> _loadFriends() async {
    try {
      String currentUserId = _auth.currentUser!.uid;
      QuerySnapshot querySnapshot = await _firestore
          .collection('friends')
          .where('users', arrayContains: currentUserId)
          .get();

      List<Map<String, dynamic>> tempFriendsList = [];

      for (var doc in querySnapshot.docs) {
        List<dynamic> users = doc['users'];
        String friendId = users.firstWhere((id) => id != currentUserId);

        DocumentSnapshot userDoc = await _firestore.collection('Users').doc(friendId).get();

        if (userDoc.exists && userDoc['role'] == 'Family') {
          tempFriendsList.add({
            'friendId': friendId,
            'friendEmail': userDoc['email'],
          });
        }
      }

      setState(() {
        friendsList = tempFriendsList;
      });
    } catch (e) {
      print('Error fetching friends: $e');
    }
  }

  Future<void> _loadPendingRequests() async {
    try {
      String currentUserId = _auth.currentUser!.uid;
      QuerySnapshot querySnapshot = await _firestore
          .collection('friend_requests')
          .where('from', isEqualTo: currentUserId)
          .where('status', isEqualTo: 'pending')
          .get();

      setState(() {
        pendingRequests = querySnapshot.docs.map((doc) {
          return {
            'requestId': doc.id,
            'toUserId': doc['to'],
          };
        }).toList();
      });
    } catch (e) {
      print('Error fetching pending requests: $e');
    }
  }

  Future<void> _sendFriendRequest(String userId) async {
    String currentUserId = _auth.currentUser!.uid;

    try {
      await _firestore.collection('friend_requests').add({
        'from': currentUserId,
        'to': userId,
        'status': 'pending',
      });

      _loadPendingRequests();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Friend request sent')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send friend request: $e')),
      );
    }
  }

  Future<void> _unfriendUser(String friendId) async {
    try {
      String currentUserId = _auth.currentUser!.uid;

      QuerySnapshot querySnapshot = await _firestore
          .collection('friends')
          .where('users', arrayContains: currentUserId)
          .get();

      for (var doc in querySnapshot.docs) {
        if (doc['users'].contains(friendId)) {
          await _firestore.collection('friends').doc(doc.id).delete();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Friend removed')),
          );
          _loadFriends();
          return;
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove friend: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> displayUsers = searchText.isEmpty
        ? allUsers
        : allUsers.where((user) => user['email'].toLowerCase().contains(searchText.toLowerCase())).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Stick4Guide',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            fontSize: 22, // ✅ Increased font size
            color: Colors.blue, // ✅ Text color blue
          ),
        ),
        centerTitle: true,
      ),
      backgroundColor: Colors.blue.shade50,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          children: [
            const SizedBox(height: 10),
            TextField(
              onChanged: (query) => setState(() => searchText = query),
              decoration: InputDecoration(
                hintText: 'Search',
                hintStyle: TextStyle(color: Colors.blue), // ✅ Hint text blue
                prefixIcon: Icon(Icons.search, color: Colors.blue),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide(color: Colors.blue),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: displayUsers.length,
                itemBuilder: (context, index) {
                  var user = displayUsers[index];
                  String userEmail = user['email'];
                  String userId = user['id'];

                  bool isFriend = friendsList.any((friend) => friend['friendId'] == userId);
                  bool isPending = pendingRequests.any((request) => request['toUserId'] == userId);

                  return UserCard(
                    name: userEmail,
                    isFriend: isFriend,
                    isPending: isPending,
                    onAddFriend: () {
                      if (!isFriend && !isPending) _sendFriendRequest(userId);
                    },
                    onUnfriend: () {
                      if (isFriend) {
                        _unfriendUser(userId);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class UserCard extends StatelessWidget {
  final String name;
  final bool isFriend;
  final bool isPending;
  final VoidCallback onAddFriend;
  final VoidCallback onUnfriend;

  const UserCard({
    required this.name,
    required this.isFriend,
    required this.isPending,
    required this.onAddFriend,
    required this.onUnfriend,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      color: Colors.blue.shade800,
      margin: EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.blue.shade50,
                  child: Icon(Icons.person, color: Colors.blue),
                ),
                SizedBox(width: 10),
                Text(name, style: TextStyle(color: Colors.white, fontSize: 16)),
              ],
            ),
            ElevatedButton(
              onPressed: isFriend ? onUnfriend : (isPending ? null : onAddFriend),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white, //  Always white background
                disabledBackgroundColor: Colors.white, //  Keeps "Pending" button white
              ),
              child: Text(
                isFriend ? 'Unfriend' : (isPending ? 'Pending' : 'Add Friend'),
                style: TextStyle(
                  color: Colors.blue, //  Makes text blue
                ),
              ),
            ),


          ],
        ),
      ),
    );
  }
}
