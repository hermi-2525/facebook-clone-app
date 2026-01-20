import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  int _selectedTab = 0; // 0 = Suggestions, 1 = Your friends

  @override
  Widget build(BuildContext context) {
    final currentUser = context.read<AuthService>().currentUser;
    final firestore = context.read<FirestoreService>();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            const Text(
              'Friends',
              style: TextStyle(
                color: Colors.black,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.search, color: Colors.black),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const _UserSearchScreen()),
                );
              },
            ),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tab Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildTabChip('Suggestions', 0),
                const SizedBox(width: 8),
                _buildTabChip('Your friends', 1),
              ],
            ),
          ),
          const Divider(height: 1),
          // Content
          Expanded(
            child: _selectedTab == 0
                ? _buildSuggestions(currentUser?.uid, firestore)
                : _buildYourFriends(currentUser?.uid, firestore),
          ),
        ],
      ),
    );
  }

  Widget _buildTabChip(String label, int index) {
    final isSelected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE7F3FF) : Colors.grey[200],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? const Color(0xFF1877F2) : Colors.black87,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestions(String? currentUserId, FirestoreService firestore) {
    if (currentUserId == null) {
      return const Center(child: Text('Not logged in'));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: firestore.getAllUsers(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final users = snapshot.data?.docs ?? [];
        // Filter out current user
        final suggestions = users.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return data['uid'] != currentUserId;
        }).toList();

        if (suggestions.isEmpty) {
          return const Center(
            child: Text('No suggestions available'),
          );
        }

        return StreamBuilder<DocumentSnapshot>(
          stream: firestore.getUserStream(currentUserId),
          builder: (context, mySnapshot) {
            final myData = mySnapshot.data?.data() as Map<String, dynamic>? ?? {};
            final following = myData['following'] as List? ?? [];

            // Filter to show only non-following users as suggestions
            final nonFollowing = suggestions.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return !following.contains(data['uid']);
            }).toList();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'People you may know',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ...nonFollowing.map((doc) => _buildUserCard(
                  doc,
                  firestore,
                  isFollowing: false,
                )),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildYourFriends(String? currentUserId, FirestoreService firestore) {
    if (currentUserId == null) {
      return const Center(child: Text('Not logged in'));
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: firestore.getUserStream(currentUserId),
      builder: (context, mySnapshot) {
        if (mySnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final myData = mySnapshot.data?.data() as Map<String, dynamic>? ?? {};
        final following = myData['following'] as List? ?? [];

        if (following.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('You haven\'t added any friends yet'),
            ),
          );
        }

        return StreamBuilder<QuerySnapshot>(
          stream: firestore.getAllUsers(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final users = snapshot.data!.docs;
            final friends = users.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return following.contains(data['uid']);
            }).toList();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Your friends (${friends.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ...friends.map((doc) => _buildUserCard(
                  doc,
                  firestore,
                  isFollowing: true,
                )),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildUserCard(
    DocumentSnapshot doc,
    FirestoreService firestore, {
    required bool isFollowing,
  }) {
    final data = doc.data() as Map<String, dynamic>;
    final uid = data['uid'];
    final displayName = data['displayName'] ?? 'User';
    final photoURL = data['photoURL'];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfileScreen(
                    userId: uid,
                    isCurrentUser: false,
                  ),
                ),
              );
            },
            child: CircleAvatar(
              radius: 30,
              backgroundImage: photoURL != null
                  ? CachedNetworkImageProvider(photoURL)
                  : null,
              child: photoURL == null
                  ? const Icon(Icons.person, size: 30)
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => firestore.toggleFollow(uid),
                        style: FilledButton.styleFrom(
                          backgroundColor: isFollowing
                              ? Colors.grey[300]
                              : const Color(0xFF1877F2),
                          foregroundColor: isFollowing
                              ? Colors.black
                              : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: Text(isFollowing ? 'Following' : 'Add friend'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final chatId = await firestore.getStatChat(uid);
                          if (mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  chatId: chatId,
                                  userName: displayName,
                                ),
                              ),
                            );
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('Message'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Separate search screen that can be navigated to
class _UserSearchScreen extends StatefulWidget {
  const _UserSearchScreen();

  @override
  State<_UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<_UserSearchScreen> {
  final _searchController = TextEditingController();
  List<DocumentSnapshot> _results = [];
  bool _isLoading = false;

  void _search() async {
    if (_searchController.text.isEmpty) return;
    setState(() => _isLoading = true);
    final results = await context.read<FirestoreService>().searchUsers(
      _searchController.text,
    );
    setState(() {
      _results = results;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.read<AuthService>().currentUser;
    final firestore = context.read<FirestoreService>();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            hintText: 'Search people...',
            border: InputBorder.none,
          ),
          onSubmitted: (_) => _search(),
          textInputAction: TextInputAction.search,
          autofocus: true,
        ),
        actions: [
          IconButton(
            onPressed: _search,
            icon: const Icon(Icons.search, color: Colors.black),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _results.isEmpty
              ? Center(
                  child: Text(
                    _searchController.text.isNotEmpty
                        ? 'No user found'
                        : 'Search for friends',
                    style: TextStyle(color: Colors.grey[600], fontSize: 16),
                  ),
                )
              : ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final data = _results[index].data() as Map<String, dynamic>;
                    if (data['uid'] == currentUser?.uid) {
                      return const SizedBox.shrink();
                    }

                    final uid = data['uid'];

                    return StreamBuilder(
                      stream: firestore.getUserStream(currentUser!.uid),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const ListTile();
                        final myData =
                            snapshot.data!.data() as Map<String, dynamic>;
                        final following = myData['following'] as List? ?? [];
                        final isFollowing = following.contains(uid);

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: data['photoURL'] != null
                                ? CachedNetworkImageProvider(data['photoURL'])
                                : null,
                            child: data['photoURL'] == null
                                ? const Icon(Icons.person)
                                : null,
                          ),
                          title: Text(data['displayName'] ?? 'User'),
                          trailing: FilledButton(
                            onPressed: () => firestore.toggleFollow(uid),
                            style: FilledButton.styleFrom(
                              backgroundColor: isFollowing
                                  ? Colors.grey[300]
                                  : const Color(0xFF1877F2),
                              foregroundColor:
                                  isFollowing ? Colors.black : Colors.white,
                            ),
                            child: Text(isFollowing ? 'Following' : 'Add'),
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProfileScreen(
                                  userId: uid,
                                  isCurrentUser: false,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
    );
  }
}
