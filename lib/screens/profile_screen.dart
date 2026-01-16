import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/firestore_service.dart';
import '../widgets/post_card.dart';

class ProfileScreen extends StatefulWidget {
  final String userId;
  final bool isCurrentUser;

  const ProfileScreen({
    super.key,
    required this.userId,
    this.isCurrentUser = false,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  bool _isEditing = false;
  bool _isLoading = false;
  XFile? _newProfileImage;

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: firestore.getUserStream(widget.userId),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final userData = snapshot.data!.data() as Map<String, dynamic>;
          if (!_isEditing) _nameController.text = userData['displayName'] ?? '';

          return SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 20),
                // Profile Image
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: Colors.grey[300],
                      backgroundImage: _newProfileImage != null
                          ? (kIsWeb
                                    ? NetworkImage(_newProfileImage!.path)
                                    : FileImage(File(_newProfileImage!.path)))
                                as ImageProvider
                          : (userData['photoURL'] != null
                                ? CachedNetworkImageProvider(
                                    userData['photoURL'],
                                  )
                                : null),
                      child:
                          (userData['photoURL'] == null &&
                              _newProfileImage == null)
                          ? const Icon(
                              Icons.person,
                              size: 60,
                              color: Colors.grey,
                            )
                          : null,
                    ),
                    if (widget.isCurrentUser)
                      Container(
                        decoration: const BoxDecoration(
                          color: Color(0xFF1877F2),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                          ),
                          onPressed: _pickImage,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 16),

                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_isEditing)
                            Expanded(
                              child: TextField(
                                controller: _nameController,
                                textAlign: TextAlign.center,
                                decoration: InputDecoration(
                                  hintText: 'Enter new name',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: Colors.grey[300]!,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            )
                          else
                            Text(
                              userData['displayName'] ?? 'User',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                          if (widget.isCurrentUser)
                            if (_isLoading)
                              const Padding(
                                padding: EdgeInsets.all(8.0),
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            else
                              IconButton(
                                icon: Icon(
                                  _isEditing ? Icons.check : Icons.edit,
                                  color: _isEditing
                                      ? Colors.green
                                      : Colors.black,
                                ),
                                onPressed: () {
                                  if (_isEditing) {
                                    _updateProfile(context);
                                  } else {
                                    setState(() => _isEditing = true);
                                  }
                                },
                              ),
                          if (_isEditing && widget.isCurrentUser && !_isLoading)
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.red),
                              onPressed: () {
                                setState(() {
                                  _isEditing = false;
                                  _newProfileImage = null;
                                  // Trigger rebuild to reset text from snapshot
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Stats
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildStatItem(
                          "Followers",
                          (userData['followers'] as List?)?.length ?? 0,
                        ),
                        const SizedBox(width: 20),
                        _buildStatItem(
                          "Following",
                          (userData['following'] as List?)?.length ?? 0,
                        ),
                      ],
                    ),
                  ],
                ),

                if (widget.isCurrentUser && !_isEditing)
                  TextButton(
                    onPressed: () => _deleteProfilePicture(context),
                    child: const Text(
                      'Delete Profile Picture',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),

                const Divider(height: 40),

                const Text(
                  'Posts',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                // User Posts
                StreamBuilder<QuerySnapshot>(
                  stream: firestore.getUserPosts(widget.userId),
                  builder: (context, postSnapshot) {
                    if (postSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (!postSnapshot.hasData ||
                        postSnapshot.data!.docs.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text("No posts yet"),
                      );
                    }
                    final docs = postSnapshot.data!.docs;
                    docs.sort((a, b) {
                      final tA =
                          (a['createdAt'] as Timestamp?)?.toDate() ??
                          DateTime.now();
                      final tB =
                          (b['createdAt'] as Timestamp?)?.toDate() ??
                          DateTime.now();
                      return tB.compareTo(tA);
                    });

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: docs.length,
                      itemBuilder: (context, index) =>
                          PostCard(post: docs[index]),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      if (_isEditing) {
        setState(() => _newProfileImage = picked);
      } else {
        // Instant update if not in generic edit mode, or force edit mode
        setState(() {
          _newProfileImage = picked;
          _isEditing = true;
        });
      }
    }
  }

  Future<void> _updateProfile(BuildContext context) async {
    setState(() => _isLoading = true);
    try {
      await context.read<FirestoreService>().updateProfile(
        name: _nameController.text,
        imageFile: _newProfileImage,
      );
      if (mounted) {
        setState(() {
          _isEditing = false;
          _newProfileImage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteProfilePicture(BuildContext context) async {
    try {
      await context.read<FirestoreService>().updateProfile(removeImage: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Widget _buildStatItem(String label, int count) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
      ],
    );
  }
}
