import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import 'edit_post_dialog.dart';

class PostCard extends StatelessWidget {
  final QueryDocumentSnapshot post;

  const PostCard({super.key, required this.post});

  @override
  Widget build(BuildContext context) {
    final data = post.data() as Map<String, dynamic>;
    final currentUserId = context.read<AuthService>().currentUser?.uid;
    final List likes = data['likes'] ?? [];
    final bool isLiked = currentUserId != null && likes.contains(currentUserId);
    final Timestamp? t = data['createdAt'];
    final dateTime = t?.toDate() ?? DateTime.now();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 0,
      color: Colors.white,
      shape: const RoundedRectangleBorder(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundImage: data['userImage'] != null
                      ? CachedNetworkImageProvider(data['userImage'])
                      : null,
                  child: data['userImage'] == null
                      ? const Icon(Icons.person)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['userName'] ?? 'User',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        timeago.format(dateTime),
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Text Content
          if (data['text'] != null && data['text'].toString().isNotEmpty)
            _PostContent(text: data['text']),

          // Image Content
          if (data['imageUrl'] != null)
            Image.network(
              data['imageUrl'],
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(height: 200, color: Colors.grey[200]);
              },
              errorBuilder: (context, error, stackTrace) => const SizedBox(),
            ),

          // Stats
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showLikesModal(context, likes),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFF1877F2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.thumb_up,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () => _showLikesModal(context, likes),
                  child: Text(
                    likes.length.toString(),
                    style: TextStyle(
                      color: Colors.grey[600],
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${data['commentsCount'] ?? 0} comments',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
          ),

          const Divider(height: 0),

          // Actions
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () =>
                      context.read<FirestoreService>().likePost(post.id),
                  icon: Icon(
                    isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                    color: isLiked ? const Color(0xFF1877F2) : Colors.grey[600],
                  ),
                  label: Text(
                    'Like',
                    style: TextStyle(
                      color: isLiked
                          ? const Color(0xFF1877F2)
                          : Colors.grey[600],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _showCommentsModal(context, post.id),
                  icon: Icon(
                    Icons.mode_comment_outlined,
                    color: Colors.grey[600],
                  ),
                  label: Text(
                    'Comment',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
              ),
              if (currentUserId == data['userId'])
                Expanded(
                  child: PopupMenuButton(
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    ],
                    onSelected: (value) {
                      if (value == 'delete') {
                        context.read<FirestoreService>().deletePost(post.id);
                      } else if (value == 'edit') {
                        showDialog(
                          context: context,
                          builder: (_) => EditPostDialog(
                            postId: post.id,
                            currentText: data['text'],
                            currentImageUrl: data['imageUrl'],
                          ),
                        );
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.more_horiz, color: Colors.grey[600]),
                          const SizedBox(width: 8),
                          Text(
                            'More',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showLikesModal(BuildContext context, List likes) {
    if (likes.isEmpty) return;
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return FutureBuilder<List<DocumentSnapshot>>(
          future: context.read<FirestoreService>().getLiikers(likes),
          builder: (context, snapshot) {
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text(
                    'People who liked this',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: snapshot.data!.length,
                    itemBuilder: (context, index) {
                      final data =
                          snapshot.data![index].data() as Map<String, dynamic>;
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
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showCommentsModal(BuildContext context, String postId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => _CommentsSheet(postId: postId),
    );
  }
}

class _PostContent extends StatefulWidget {
  final String text;
  const _PostContent({required this.text});

  @override
  State<_PostContent> createState() => _PostContentState();
}

class _PostContentState extends State<_PostContent> {
  bool isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final isLong = text.length > 100;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isExpanded || !isLong ? text : '${text.substring(0, 100)}...',
            style: const TextStyle(fontSize: 15),
          ),
          if (isLong)
            GestureDetector(
              onTap: () => setState(() => isExpanded = !isExpanded),
              child: Text(
                isExpanded ? 'See less' : 'See more',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final String postId;
  const _CommentsSheet({required this.postId});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _controller = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: 500,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(height: 4, width: 40, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              'Comments',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Expanded(
              child: StreamBuilder(
                stream: firestore.getComments(widget.postId),
                builder: (context, snapshot) {
                  if (!snapshot.hasData)
                    return const Center(child: CircularProgressIndicator());
                  final docs = snapshot.data!.docs;
                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final data = docs[index].data() as Map<String, dynamic>;
                      final time = timeago.format(
                        (data['createdAt'] as Timestamp?)?.toDate() ??
                            DateTime.now(),
                      );
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundImage: data['userImage'] != null
                              ? CachedNetworkImageProvider(data['userImage'])
                              : null,
                          child: data['userImage'] == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                data['userName'] ?? 'User',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Text(data['text'] ?? ''),
                            ],
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(left: 8.0, top: 4),
                          child: Text(
                            time,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: 'Write a comment...',
                      filled: true,
                      fillColor: Colors.grey[200],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Color(0xFF1877F2)),
                  onPressed: () {
                    if (_controller.text.trim().isNotEmpty) {
                      firestore.addComment(
                        widget.postId,
                        _controller.text.trim(),
                      );
                      _controller.clear();
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
