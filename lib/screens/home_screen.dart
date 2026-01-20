import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import 'feed_screen.dart';
import 'friends_screen.dart';
import 'chat_list_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<Widget> _screens = [
    const FeedScreen(),
    const FriendsScreen(),
    const ChatListScreen(),
    const ProfileWrapper(),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      body: SafeArea(
        child: Column(
          children: [
            // Top Header Bar
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  // Facebook Logo
                  const Text(
                    'facebook',
                    style: TextStyle(
                      color: Color(0xFF1877F2),
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -1.2,
                    ),
                  ),
                  const Spacer(),
                  // Action Icons
                  _buildIconButton(Icons.add_box_outlined, () {}),
                  const SizedBox(width: 4),
                  _buildIconButton(Icons.search, () {
                    _tabController.animateTo(1);
                  }),
                  const SizedBox(width: 4),
                  _buildIconButton(Icons.chat_bubble_outline, () {
                    _tabController.animateTo(2);
                  }),
                ],
              ),
            ),
            // Tab Bar Navigation
            Container(
              color: Colors.white,
              child: TabBar(
                controller: _tabController,
                indicatorColor: const Color(0xFF1877F2),
                indicatorWeight: 3,
                labelColor: const Color(0xFF1877F2),
                unselectedLabelColor: Colors.grey[600],
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.grey[300],
                tabs: [
                  _buildTab(Icons.home, Icons.home_outlined, 0),
                  _buildTab(Icons.people, Icons.people_outline, 1),
                  _buildTab(Icons.chat_bubble, Icons.chat_bubble_outline, 2),
                  _buildTab(Icons.person, Icons.person_outline, 3),
                ],
              ),
            ),
            // Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(),
                children: _screens,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconButton(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[200],
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, size: 22),
        color: Colors.black,
        onPressed: onPressed,
        constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
        padding: EdgeInsets.zero,
      ),
    );
  }

  Widget _buildTab(IconData selectedIcon, IconData unselectedIcon, int index) {
    final isSelected = _tabController.index == index;
    return Tab(
      icon: Icon(
        isSelected ? selectedIcon : unselectedIcon,
        size: 28,
      ),
    );
  }
}

class ProfileWrapper extends StatelessWidget {
  const ProfileWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    if (user == null) return const Center(child: Text("Not logged in"));
    return ProfileScreen(userId: user.uid, isCurrentUser: true);
  }
}
