import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'theme/app_theme.dart';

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
        const SnackBar(content: Text('Friend request sent')),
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
            const SnackBar(content: Text('Friend removed')),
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
        title: const Text('Find Friends'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: (query) => setState(() => searchText = query),
              decoration: InputDecoration(
                hintText: 'Search by email',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchText.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () => setState(() => searchText = ''),
                      )
                    : null,
              ),
            ),
          ),
          if (friendsList.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${friendsList.length} friend${friendsList.length == 1 ? '' : 's'} connected',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ),
            ),
          Expanded(
            child: displayUsers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.person_search, size: 56, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          searchText.isEmpty ? 'No family members found' : 'No results for "$searchText"',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.primary.withOpacity(0.1),
              child: const Icon(Icons.person, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(fontSize: 15),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            if (isFriend)
              OutlinedButton(
                onPressed: onUnfriend,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Unfriend', style: TextStyle(fontSize: 13)),
              )
            else if (isPending)
              OutlinedButton(
                onPressed: null,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Pending', style: TextStyle(fontSize: 13)),
              )
            else
              ElevatedButton(
                onPressed: onAddFriend,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 36),
                ),
                child: const Text('Add', style: TextStyle(fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }
}
