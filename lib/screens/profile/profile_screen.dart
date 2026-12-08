import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/firestore_service.dart';

import 'edit_profile_screen.dart';
import 'manage_skills_screen.dart';
import '../requests/my_learning_requests_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  bool _isLoggingOut = false;

  // ─────────────────────────────────────────────────────────────
  // LOAD USER PROFILE
  // ─────────────────────────────────────────────────────────────

  Future<UserModel?> _loadUserProfile() async {
    final User? firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      return null;
    }

    return await _firestoreService.getUser(firebaseUser.uid);
  }

  // ─────────────────────────────────────────────────────────────
  // LOGOUT
  // ─────────────────────────────────────────────────────────────

  Future<void> _logout() async {
    if (_isLoggingOut) return;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      await FirebaseAuth.instance.signOut();

      // AuthWrapper should detect the sign-out automatically.
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoggingOut = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to logout: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ─────────────────────────────────────────────────────────────
  // LOGOUT CONFIRMATION
  // ─────────────────────────────────────────────────────────────

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Logout?',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF182230),
            ),
          ),
          content: const Text(
            'Are you sure you want to logout of Skill Exchange?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF1769E0),
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                await _logout();
              },
              child: const Text(
                'Logout',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────
  // OPEN MY LEARNING REQUESTS
  // ─────────────────────────────────────────────────────────────

  void _openMyLearningRequests() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MyLearningRequestsScreen(),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: FutureBuilder<UserModel?>(
          future: _loadUserProfile(),
          builder: (context, snapshot) {
            // ─────────────────────────────────────────────────
            // LOADING
            // ─────────────────────────────────────────────────

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF1769E0),
                ),
              );
            }

            // ─────────────────────────────────────────────────
            // ERROR
            // ─────────────────────────────────────────────────

            if (snapshot.hasError) {
              return _ProfileErrorState(
                onRetry: () {
                  setState(() {});
                },
              );
            }

            // ─────────────────────────────────────────────────
            // NO USER
            // ─────────────────────────────────────────────────

            if (snapshot.data == null) {
              return const _ProfileEmptyState(
                message: 'Unable to load your profile.',
              );
            }

            final UserModel user = snapshot.data!;

            return _buildProfileContent(user);
          },
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // PROFILE CONTENT
  // ─────────────────────────────────────────────────────────────

  Widget _buildProfileContent(UserModel user) {
    final String name = user.name.isNotEmpty ? user.name : 'User';

    final String email =
        user.email.isNotEmpty ? user.email : 'No email available';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // =====================================================
          // TITLE
          // =====================================================

          const Text(
            'My Profile',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Color(0xFF182B49),
            ),
          ),

          const SizedBox(height: 24),

          // =====================================================
          // PROFILE HEADER
          // =====================================================

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                // PROFILE AVATAR
                CircleAvatar(
                  radius: 42,
                  backgroundColor: const Color(0xFFE5F0FF),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'U',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1769E0),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // NAME
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF182230),
                  ),
                ),

                const SizedBox(height: 4),

                // EMAIL
                Text(
                  email,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF7A8494),
                  ),
                ),

                const SizedBox(height: 8),

                // ROLE
                Text(
                  user.role.isNotEmpty ? user.role : 'Learner',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1769E0),
                  ),
                ),

                const SizedBox(height: 18),

                // STATS
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        value: user.credits.toString(),
                        label: 'Credits',
                      ),
                    ),

                    const SizedBox(width: 12),

                    // TEMPORARY LEVEL
                    const Expanded(
                      child: _StatCard(
                        value: '3',
                        label: 'Level',
                      ),
                    ),

                    const SizedBox(width: 12),

                    // TEMPORARY EXCHANGES
                    const Expanded(
                      child: _StatCard(
                        value: '0',
                        label: 'Exchanges',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // =====================================================
          // MY SKILLS
          // =====================================================

          const Text(
            'My Skills',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Color(0xFF182230),
            ),
          ),

          const SizedBox(height: 12),

          // -----------------------------------------------------
          // SKILLS I TEACH
          // -----------------------------------------------------

          _ProfileOption(
            icon: Icons.school_outlined,
            title: 'Skills I Teach',
            subtitle: user.skillsToTeach.isEmpty
                ? 'Add skills you can teach'
                : '${user.skillsToTeach.length} '
                    'skill${user.skillsToTeach.length == 1 ? '' : 's'} selected',
            onTap: () async {
              final updatedUser =
                  await Navigator.push<UserModel>(
                context,
                MaterialPageRoute(
                  builder: (_) => ManageSkillsScreen(
                    user: user,
                    isTeaching: true,
                  ),
                ),
              );

              if (!mounted || updatedUser == null) return;

              setState(() {});
            },
          ),

          const SizedBox(height: 10),

          // -----------------------------------------------------
          // SKILLS I WANT TO LEARN
          // -----------------------------------------------------

          _ProfileOption(
            icon: Icons.menu_book_outlined,
            title: 'Skills I Want to Learn',
            subtitle: user.skillsToLearn.isEmpty
                ? 'Choose skills you want to learn'
                : '${user.skillsToLearn.length} '
                    'skill${user.skillsToLearn.length == 1 ? '' : 's'} selected',
            onTap: () async {
              final updatedUser =
                  await Navigator.push<UserModel>(
                context,
                MaterialPageRoute(
                  builder: (_) => ManageSkillsScreen(
                    user: user,
                    isTeaching: false,
                  ),
                ),
              );

              if (!mounted || updatedUser == null) return;

              setState(() {});
            },
          ),

          const SizedBox(height: 24),

          // =====================================================
          // LEARNING
          // =====================================================

          const Text(
            'Learning',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Color(0xFF182230),
            ),
          ),

          const SizedBox(height: 12),

          // -----------------------------------------------------
          // MY LEARNING REQUESTS
          // -----------------------------------------------------

          _ProfileOption(
            icon: Icons.assignment_outlined,
            title: 'My Learning Requests',
            subtitle: 'View and manage your skill requests',
            onTap: _openMyLearningRequests,
          ),

          const SizedBox(height: 24),

          // =====================================================
          // ACCOUNT
          // =====================================================

          const Text(
            'Account',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Color(0xFF182230),
            ),
          ),

          const SizedBox(height: 12),

          // -----------------------------------------------------
          // EDIT PROFILE
          // -----------------------------------------------------

          _ProfileOption(
            icon: Icons.edit_outlined,
            title: 'Edit Profile',
            subtitle: 'Update your personal information',
            onTap: () async {
              final updatedUser =
                  await Navigator.push<UserModel>(
                context,
                MaterialPageRoute(
                  builder: (_) => EditProfileScreen(
                    user: user,
                  ),
                ),
              );

              if (!mounted || updatedUser == null) return;

              setState(() {});
            },
          ),

          const SizedBox(height: 10),

          // -----------------------------------------------------
          // SETTINGS
          // -----------------------------------------------------

          _ProfileOption(
            icon: Icons.settings_outlined,
            title: 'Settings',
            subtitle: 'Manage application preferences',
            onTap: () {
              // We'll implement this later.
            },
          ),

          const SizedBox(height: 10),

          // -----------------------------------------------------
          // HELP & SUPPORT
          // -----------------------------------------------------

          _ProfileOption(
            icon: Icons.help_outline,
            title: 'Help & Support',
            subtitle: 'Get help with Skill Exchange',
            onTap: () {
              // We'll implement this later.
            },
          ),

          const SizedBox(height: 24),

          // =====================================================
          // LOGOUT
          // =====================================================

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed:
                  _isLoggingOut ? null : _showLogoutDialog,
              icon: _isLoggingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.logout),
              label: Text(
                _isLoggingOut
                    ? 'Logging out...'
                    : 'Logout',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                disabledForegroundColor:
                    Colors.red.withValues(alpha: 0.6),
                side: const BorderSide(
                  color: Colors.red,
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// STAT CARD
// ============================================================================

class _StatCard extends StatelessWidget {
  final String value;
  final String label;

  const _StatCard({
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: 14,
        horizontal: 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1769E0),
            ),
          ),

          const SizedBox(height: 3),

          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF7A8494),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// PROFILE OPTION
// ============================================================================

class _ProfileOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ProfileOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // ICON
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  color: const Color(0xFF1769E0),
                ),
              ),

              const SizedBox(width: 14),

              // TEXT
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF182230),
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A8494),
                      ),
                    ),
                  ],
                ),
              ),

              // ARROW
              const Icon(
                Icons.chevron_right,
                color: Color(0xFF9AA3B2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// PROFILE ERROR STATE
// ============================================================================

class _ProfileErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const _ProfileErrorState({
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 50,
              color: Colors.red,
            ),

            const SizedBox(height: 16),

            const Text(
              'Unable to load your profile',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF182230),
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF7A8494),
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// EMPTY PROFILE STATE
// ============================================================================

class _ProfileEmptyState extends StatelessWidget {
  final String message;

  const _ProfileEmptyState({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            color: Color(0xFF7A8494),
          ),
        ),
      ),
    );
  }
}