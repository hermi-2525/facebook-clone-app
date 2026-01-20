import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../widgets/create_post_widget.dart';
import '../widgets/post_card.dart';
import '../widgets/stories_section.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        // Create Post Widget
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: CreatePostWidget(),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        // Stories Section
        const SliverToBoxAdapter(
          child: StoriesSection(),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        // Posts Feed
        StreamBuilder<QuerySnapshot>(
          stream: context.read<FirestoreService>().getPosts(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(),
                  ),
                ),
              );
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No posts yet'),
                  ),
                ),
              );
            }

            return SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                return PostCard(post: snapshot.data!.docs[index]);
              }, childCount: snapshot.data!.docs.length),
            );
          },
        ),
      ],
    );
  }
}
