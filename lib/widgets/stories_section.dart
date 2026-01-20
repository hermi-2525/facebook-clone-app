import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../screens/story_viewer.dart';

class StoriesSection extends StatelessWidget {
  const StoriesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 200,
      color: Colors.white,
      child: StreamBuilder<QuerySnapshot>(
        stream: context.read<FirestoreService>().getStories(),
        builder: (context, snapshot) {
          final stories = snapshot.data?.docs ?? [];
          
          // Group stories by user
          final Map<String, List<DocumentSnapshot>> storiesByUser = {};
          for (var story in stories) {
            final userId = story['userId'] as String;
            storiesByUser.putIfAbsent(userId, () => []);
            storiesByUser[userId]!.add(story);
          }

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            itemCount: storiesByUser.length + 1, // +1 for Create Story card
            itemBuilder: (context, index) {
              if (index == 0) {
                return const CreateStoryCard();
              }
              
              final userId = storiesByUser.keys.elementAt(index - 1);
              final userStories = storiesByUser[userId]!;
              final latestStory = userStories.first;
              
              return StoryCard(
                userId: userId,
                userName: latestStory['userName'] ?? 'User',
                userImage: latestStory['userImage'],
                storyImage: latestStory['imageUrl'],
                stories: userStories,
              );
            },
          );
        },
      ),
    );
  }
}

class CreateStoryCard extends StatefulWidget {
  const CreateStoryCard({super.key});

  @override
  State<CreateStoryCard> createState() => _CreateStoryCardState();
}

class _CreateStoryCardState extends State<CreateStoryCard> {
  bool _isUploading = false;

  Future<void> _pickAndUploadStory() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    
    if (picked != null && mounted) {
      setState(() => _isUploading = true);
      try {
        await context.read<FirestoreService>().createStory(picked);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Story uploaded!')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isUploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthService>().currentUser;
    
    return GestureDetector(
      onTap: _isUploading ? null : _pickAndUploadStory,
      child: Container(
        width: 110,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[300]!, width: 1),
        ),
        child: Stack(
          children: [
            // Background - User's photo or placeholder
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Container(
                color: Colors.grey[200],
                child: Column(
                  children: [
                    // Top section with user image
                    Expanded(
                      flex: 3,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                        ),
                        child: user?.photoURL != null
                            ? CachedNetworkImage(
                                imageUrl: user!.photoURL!,
                                fit: BoxFit.cover,
                              )
                            : Icon(
                                Icons.person,
                                size: 60,
                                color: Colors.grey[500],
                              ),
                      ),
                    ),
                    // Bottom section with "Create story" text
                    Expanded(
                      flex: 2,
                      child: Container(
                        width: double.infinity,
                        color: Colors.white,
                        padding: const EdgeInsets.only(top: 20, bottom: 8),
                        child: const Text(
                          'Create\nstory',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Plus button overlay
            Positioned(
              left: 0,
              right: 0,
              top: 95,
              child: Center(
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1877F2),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: _isUploading
                      ? const Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.add,
                          color: Colors.white,
                          size: 20,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StoryCard extends StatelessWidget {
  final String userId;
  final String userName;
  final String? userImage;
  final String? storyImage;
  final List<DocumentSnapshot> stories;

  const StoryCard({
    super.key,
    required this.userId,
    required this.userName,
    this.userImage,
    this.storyImage,
    required this.stories,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StoryViewer(
              userId: userId,
              userName: userName,
              userImage: userImage,
              stories: stories,
            ),
          ),
        );
      },
      child: Container(
        width: 110,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[300]!, width: 1),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Story image background
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: storyImage != null
                  ? CachedNetworkImage(
                      imageUrl: storyImage!,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: Colors.grey[300],
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        color: Colors.grey[300],
                        child: const Icon(Icons.error),
                      ),
                    )
                  : Container(
                      color: Colors.grey[300],
                    ),
            ),
            // Gradient overlay
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      const Color.fromRGBO(0, 0, 0, 0.6),
                    ],
                  ),
                ),
              ),
            ),
            // User avatar with blue ring
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF1877F2), Color(0xFF00C6FF)],
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundImage: userImage != null
                        ? CachedNetworkImageProvider(userImage!)
                        : null,
                    child: userImage == null
                        ? const Icon(Icons.person, size: 16)
                        : null,
                  ),
                ),
              ),
            ),
            // User name at bottom
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: Text(
                userName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
