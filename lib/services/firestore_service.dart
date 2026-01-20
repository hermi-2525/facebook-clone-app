import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:image_picker/image_picker.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final SupabaseClient _supabase = Supabase.instance.client;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // --- POSTS ---

  Stream<QuerySnapshot> getPosts() {
    return _firestore
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<void> createPost(String text, dynamic imageFile) async {
    if (_auth.currentUser == null) return;
    final user = _auth.currentUser!;

    String? imageUrl;
    if (imageFile != null) {
      final path = 'post_images/${const Uuid().v4()}.jpg';

      // Handle both File (dart:io) and XFile (cross_file)
      // Ideally pass XFile from UI to be safe on web
      try {
        if (imageFile is XFile) {
          final bytes = await imageFile.readAsBytes();
          print("Uploading post image bytes: ${bytes.length}");
          await _supabase.storage
              .from('facebook_images')
              .uploadBinary(
                path,
                bytes,
                fileOptions: const FileOptions(upsert: true),
              );
        } else if (imageFile is File) {
          // Fallback if File is passed, but risky on web
          await _supabase.storage
              .from('facebook_images')
              .upload(
                path,
                imageFile,
                fileOptions: const FileOptions(upsert: true),
              );
        }
        imageUrl = _supabase.storage.from('facebook_images').getPublicUrl(path);
        print("Post image uploaded: $imageUrl");
      } catch (e) {
        print("Post image upload failed: $e");
        rethrow;
      }
    }

    await _firestore.collection('posts').add({
      'userId': user.uid,
      'userName': user.displayName,
      'userImage': user.photoURL,
      'text': text,
      'imageUrl': imageUrl,
      'likes': [],
      'commentsCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> likePost(String postId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final postRef = _firestore.collection('posts').doc(postId);
    final doc = await postRef.get();

    if (doc.exists) {
      List likes = doc.data()?['likes'] ?? [];
      if (likes.contains(uid)) {
        await postRef.update({
          'likes': FieldValue.arrayRemove([uid]),
        });
      } else {
        await postRef.update({
          'likes': FieldValue.arrayUnion([uid]),
        });
      }
    }
  }

  Future<void> addComment(String postId, String text) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .add({
          'userId': user.uid,
          'userName': user.displayName,
          'userImage': user.photoURL,
          'text': text,
          'createdAt': FieldValue.serverTimestamp(),
        });

    // Update comment count
    await _firestore.collection('posts').doc(postId).update({
      'commentsCount': FieldValue.increment(1),
    });
  }

  Stream<QuerySnapshot> getComments(String postId) {
    return _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // --- USERS & SEARCH ---

  /// Get all users (for suggestions / People you may know)
  Stream<QuerySnapshot> getAllUsers() {
    return _firestore
        .collection('users')
        .limit(50)
        .snapshots();
  }

  Future<List<DocumentSnapshot>> searchUsers(String query) async {
    if (query.isEmpty) return [];
    // Simple startWith search
    final result = await _firestore
        .collection('users')
        .where('displayName', isGreaterThanOrEqualTo: query)
        .where('displayName', isLessThan: query + 'z')
        .get();
    return result.docs;
  }

  Future<void> toggleFollow(String otherUserId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final currentUserRef = _firestore.collection('users').doc(uid);
    final otherUserRef = _firestore.collection('users').doc(otherUserId);

    final userDoc = await currentUserRef.get();
    List following = userDoc.data()?['following'] ?? [];

    if (following.contains(otherUserId)) {
      // Unfollow
      await currentUserRef.update({
        'following': FieldValue.arrayRemove([otherUserId]),
      });
      await otherUserRef.update({
        'followers': FieldValue.arrayRemove([uid]),
      });
    } else {
      // Follow
      await currentUserRef.update({
        'following': FieldValue.arrayUnion([otherUserId]),
      });
      await otherUserRef.update({
        'followers': FieldValue.arrayUnion([uid]),
      });
    }
  }

  Stream<DocumentSnapshot> getUserStream(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  // --- CHAT ---

  Stream<QuerySnapshot> getChats() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream.empty();

    // Note: Filtering by 'participants' (array-contains) AND ordering by 'lastMessageTime'
    // requires a Firestore Composite Index. If not created, this query will fail silently or throw errors.
    // To avoid forcing the user to create an index manually, we will fetch unsorted and sort client-side (in the UI).
    return _firestore
        .collection('chats')
        .where('participants', arrayContains: uid)
        .snapshots();
  }

  Future<String> getStatChat(String otherUserId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception("Not logged in");

    // Check if chat exists
    final query = await _firestore
        .collection('chats')
        .where('participants', arrayContains: uid)
        .get();

    // Client-side filter for the other user (Firestore limitation on multiple array-contains)
    for (var doc in query.docs) {
      List participants = doc['participants'];
      if (participants.contains(otherUserId)) {
        return doc.id;
      }
    }

    // Create new chat
    final docRef = await _firestore.collection('chats').add({
      'participants': [uid, otherUserId],
      'participantDetails': {
        // Optionally store minimal user data here to avoid extra fetches
      },
      'lastMessage': '',
      'lastMessageTime': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  Future<void> sendMessage(String chatId, String text) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestore.collection('chats').doc(chatId).collection('messages').add(
      {
        'senderId': user.uid,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );

    await _firestore.collection('chats').doc(chatId).update({
      'lastMessage': text,
      'lastMessageTime': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getMessages(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }
  // --- PROFILE ---

  Future<void> updateProfile({
    String? name,
    dynamic imageFile,
    bool removeImage = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    Map<String, dynamic> data = {};

    if (name != null) {
      await user.updateDisplayName(name);
      data['displayName'] = name;
    }

    if (removeImage) {
      await user.updatePhotoURL(null);
      data['photoURL'] = null;
    } else if (imageFile != null) {
      // Use UUID to ensure URL changes and cache is busted
      final uniqueId = const Uuid().v4();
      final path = 'profile_images/${user.uid}_$uniqueId.jpg';

      try {
        if (imageFile is XFile) {
          final bytes = await imageFile.readAsBytes();
          print("Uploading bytes: ${bytes.length}");
          await _supabase.storage
              .from('facebook_images')
              .uploadBinary(
                path,
                bytes,
                fileOptions: const FileOptions(upsert: true),
              );
        } else if (imageFile is File) {
          await _supabase.storage
              .from('facebook_images')
              .upload(
                path,
                imageFile,
                fileOptions: const FileOptions(upsert: true),
              );
        }
        final url = _supabase.storage
            .from('facebook_images')
            .getPublicUrl(path);
        print("Upload success: $url");
        await user.updatePhotoURL(url);
        data['photoURL'] = url;
      } catch (e) {
        print("Upload failed: $e");
        rethrow;
      }
    }

    if (data.isNotEmpty) {
      await _firestore.collection('users').doc(user.uid).update(data);

      // Update all posts made by this user to reflect new name/image
      // In a real app with millions of posts, this is done via a background function (Cloud Functions).
      // For this clone, we'll do a batch update of recent posts or just rely on the user refreshing.
      // A simple client-side update for "some" posts:
      final posts = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: user.uid)
          .get();
      final batch = _firestore.batch();
      for (var doc in posts.docs) {
        if (data.containsKey('displayName'))
          batch.update(doc.reference, {'userName': name});
        if (data.containsKey('photoURL'))
          batch.update(doc.reference, {'userImage': data['photoURL']});
      }
      await batch.commit();
    }
  }

  // --- POST MANAGEMENT ---

  Stream<QuerySnapshot> getUserPosts(String uid) {
    return _firestore
        .collection('posts')
        .where('userId', isEqualTo: uid)
        // .orderBy('createdAt', descending: true) // Requires index
        .snapshots();
  }

  Future<void> deletePost(String postId) async {
    // Ideally delete image from storage too
    await _firestore.collection('posts').doc(postId).delete();
  }

  Future<void> updatePost(
    String postId,
    String newText, {
    dynamic imageFile,
  }) async {
    Map<String, dynamic> data = {'text': newText};

    if (imageFile != null) {
      final path = 'post_images/${const Uuid().v4()}.jpg';
      try {
        if (imageFile is XFile) {
          final bytes = await imageFile.readAsBytes();
          await _supabase.storage
              .from('facebook_images')
              .uploadBinary(
                path,
                bytes,
                fileOptions: const FileOptions(upsert: true),
              );
        } else if (imageFile is File) {
          await _supabase.storage
              .from('facebook_images')
              .upload(
                path,
                imageFile,
                fileOptions: const FileOptions(upsert: true),
              );
        }
        final imageUrl = _supabase.storage
            .from('facebook_images')
            .getPublicUrl(path);
        data['imageUrl'] = imageUrl;
      } catch (e) {
        print("Post image update failed: $e");
        rethrow;
      }
    }

    await _firestore.collection('posts').doc(postId).update(data);
  }

  // --- LIKES INFO ---

  Future<List<DocumentSnapshot>> getLiikers(List<dynamic> userIds) async {
    if (userIds.isEmpty) return [];
    // Firestore 'in' query supports up to 10/30 items.
    // For simplicity, we fetch mostly individually or in small batches.
    // Here we'll just fetch first 10 for display
    final idsToFetch = userIds.take(10).toList();
    if (idsToFetch.isEmpty) return [];

    final query = await _firestore
        .collection('users')
        .where(FieldPath.documentId, whereIn: idsToFetch)
        .get();
    return query.docs;
  }

  // --- STORIES ---

  /// Create a new story with an image
  Future<void> createStory(dynamic imageFile) async {
    if (_auth.currentUser == null) return;
    final user = _auth.currentUser!;

    String? imageUrl;
    final path = 'story_images/${const Uuid().v4()}.jpg';

    try {
      if (imageFile is XFile) {
        final bytes = await imageFile.readAsBytes();
        await _supabase.storage
            .from('facebook_images')
            .uploadBinary(
              path,
              bytes,
              fileOptions: const FileOptions(upsert: true),
            );
      } else if (imageFile is File) {
        await _supabase.storage
            .from('facebook_images')
            .upload(
              path,
              imageFile,
              fileOptions: const FileOptions(upsert: true),
            );
      }
      imageUrl = _supabase.storage.from('facebook_images').getPublicUrl(path);
    } catch (e) {
      print("Story image upload failed: $e");
      rethrow;
    }

    // Stories expire after 24 hours
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(hours: 24));

    await _firestore.collection('stories').add({
      'userId': user.uid,
      'userName': user.displayName ?? 'User',
      'userImage': user.photoURL,
      'imageUrl': imageUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': expiresAt.millisecondsSinceEpoch,
    });
  }

  /// Get all active stories (not expired)
  Stream<QuerySnapshot> getStories() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _firestore
        .collection('stories')
        .where('expiresAt', isGreaterThan: now)
        .orderBy('expiresAt', descending: false)
        .snapshots();
  }

  /// Get current user's active story
  Stream<QuerySnapshot> getMyStory() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    
    final now = DateTime.now().millisecondsSinceEpoch;
    return _firestore
        .collection('stories')
        .where('userId', isEqualTo: uid)
        .where('expiresAt', isGreaterThan: now)
        .snapshots();
  }

  /// Get stories by a specific user
  Future<List<DocumentSnapshot>> getUserStories(String userId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final query = await _firestore
        .collection('stories')
        .where('userId', isEqualTo: userId)
        .where('expiresAt', isGreaterThan: now)
        .orderBy('expiresAt', descending: false)
        .get();
    return query.docs;
  }
}
