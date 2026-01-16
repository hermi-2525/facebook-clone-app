import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import 'chat_screen.dart';

class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final _searchController = TextEditingController();
  List<DocumentSnapshot> _results = [];
  bool _isLoading = false;

  void _search() async {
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
          IconButton(onPressed: _search, icon: const Icon(Icons.search)),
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
                if (data['uid'] == currentUser?.uid)
                  return const SizedBox.shrink(); // Don't show self

                final uid = data['uid'];
                // Check if following logic would require a stream or pre-fetch,
                // for simplicity we'll just show Follow button that works optimistically or generic
                // Or better, wrapping in StreamBuilder to listen to current user's following list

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
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Follow Button
                          FilledButton(
                            onPressed: () => firestore.toggleFollow(uid),
                            style: FilledButton.styleFrom(
                              backgroundColor: isFollowing
                                  ? Colors.grey[300]
                                  : const Color(0xFF1877F2),
                              foregroundColor: isFollowing
                                  ? Colors.black
                                  : Colors.white,
                            ),
                            child: Text(isFollowing ? 'Following' : 'Follow'),
                          ),
                          const SizedBox(width: 8),
                          // Message Button
                          IconButton(
                            icon: const Icon(Icons.message),
                            onPressed: () async {
                              final chatId = await firestore.getStatChat(uid);
                              if (context.mounted) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                      chatId: chatId,
                                      userName: data['displayName'],
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
