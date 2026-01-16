import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import 'chat_screen.dart';
import 'user_search_screen.dart';
import 'package:timeago/timeago.dart' as timeago;

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const UserSearchScreen()),
        ),
        child: const Icon(Icons.message),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: context.read<FirestoreService>().getChats(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No chats yet. Start one!'));
          }

          final currentUserId = context.read<AuthService>().currentUser?.uid;

          final docs = snapshot.data!.docs;
          // Client-side sort
          docs.sort((a, b) {
            final tA =
                (a['lastMessageTime'] as Timestamp?)?.toDate() ??
                DateTime(2000);
            final tB =
                (b['lastMessageTime'] as Timestamp?)?.toDate() ??
                DateTime(2000);
            return tB.compareTo(tA); // Descending
          });

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final chat = docs[index];
              final data = chat.data() as Map<String, dynamic>;
              final participants = data['participants'] as List;
              final otherUserId = participants.firstWhere(
                (id) => id != currentUserId,
                orElse: () => null,
              );

              if (otherUserId == null) return const SizedBox.shrink();

              return StreamBuilder<DocumentSnapshot>(
                stream: context.read<FirestoreService>().getUserStream(
                  otherUserId,
                ),
                builder: (context, userSnapshot) {
                  if (!userSnapshot.hasData)
                    return const ListTile(title: Text('Loading...'));
                  final userData =
                      userSnapshot.data!.data() as Map<String, dynamic>?;
                  final name = userData?['displayName'] ?? 'Unknown User';
                  final photo = userData?['photoURL'];

                  final lastMsg = data['lastMessage'] ?? '';
                  final time = data['lastMessageTime'] as Timestamp?;

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: photo != null
                          ? CachedNetworkImageProvider(photo)
                          : null,
                      child: photo == null ? const Icon(Icons.person) : null,
                    ),
                    title: Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Row(
                      children: [
                        Expanded(
                          child: Text(
                            lastMsg,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (time != null)
                          Text(
                            timeago.format(time.toDate(), locale: 'en_short'),
                            style: const TextStyle(fontSize: 11),
                          ),
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ChatScreen(chatId: chat.id, userName: name),
                        ),
                      );
                    },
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
