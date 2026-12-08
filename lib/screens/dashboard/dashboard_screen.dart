import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/user_service.dart';

import '../skills/category_skills_screen.dart';
import '../marketplace/marketplace_screen.dart';
import '../my_videos/my_videos_screen.dart';
import '../wallet/wallet_screen.dart';
import '../notifications/notifications_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final UserService userService = UserService();

  UserModel? currentUser;

  bool loadingFirestore = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  // ------------------------------------------------------------
  // LOAD USER DATA
  // ------------------------------------------------------------

  Future<void> _loadUserData() async {
    if (mounted) {
      setState(() {
        loadingFirestore = true;
      });
    }

    try {
      final user = await userService.getCurrentUser();

      if (!mounted) return;

      setState(() {
        currentUser = user;
        loadingFirestore = false;
      });
    } catch (e) {
      debugPrint("Dashboard Firestore error: $e");

      if (!mounted) return;

      setState(() {
        loadingFirestore = false;
      });
    }
  }

  // ------------------------------------------------------------
  // USER INFORMATION
  // ------------------------------------------------------------

  String get displayName {
    // First preference: Firestore
    if (currentUser != null && currentUser!.name.isNotEmpty) {
      return currentUser!.name;
    }

    // Second preference: Firebase Auth display name
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser?.displayName != null &&
        firebaseUser!.displayName!.isNotEmpty) {
      return firebaseUser.displayName!;
    }

    // Third preference: email username
    if (firebaseUser?.email != null &&
        firebaseUser!.email!.isNotEmpty) {
      return firebaseUser.email!.split('@').first;
    }

    return "Learner";
  }

  int get credits {
    return currentUser?.credits ?? 0;
  }

  int get level {
    // Level system will be connected later.
    return 3;
  }

  // ------------------------------------------------------------
  // REFRESH
  // ------------------------------------------------------------

  Future<void> _refreshDashboard() async {
    await _loadUserData();
  }

  // ------------------------------------------------------------
  // OPEN CATEGORY
  // ------------------------------------------------------------

  void _openCategory(String category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategorySkillsScreen(
          category: category,
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // OPEN MARKETPLACE
  // ------------------------------------------------------------

  void _openMarketplace() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MarketplaceScreen(),
      ),
    );
  }

  // ------------------------------------------------------------
  // OPEN MY CONTRIBUTIONS
  // ------------------------------------------------------------

  void _openMyContributions() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MyVideosScreen(),
      ),
    );
  }

  // ------------------------------------------------------------
  // OPEN WALLET
  // ------------------------------------------------------------

  void _openWallet() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const WalletScreen(),
      ),
    );
  }

  // ------------------------------------------------------------
  // OPEN NOTIFICATIONS
  // ------------------------------------------------------------

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NotificationsScreen(),
      ),
    );
  }

  // ------------------------------------------------------------
  // BUILD
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshDashboard,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  14,
                  14,
                  14,
                  28,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // =====================================================
                    // GREETING HEADER
                    // =====================================================

                    _GreetingHeader(
                      name: displayName,
                    ),

                    const SizedBox(height: 12),

                    // =====================================================
                    // NOTIFICATIONS
                    // =====================================================

                    _NotificationsEntryCard(
                      onTap: _openNotifications,
                    ),

                    const SizedBox(height: 16),

                    // =====================================================
                    // CREDITS + LEVEL
                    // =====================================================

                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            icon:
                                Icons.account_balance_wallet_outlined,
                            label: "Credits",
                            value: credits.toString(),
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: _StatCard(
                            icon: Icons.star_outline_rounded,
                            label: "Level",
                            value: level.toString(),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // =====================================================
                    // MY WALLET
                    // =====================================================

                    _MyWalletEntryCard(
                      credits: credits,
                      onTap: _openWallet,
                    ),

                    const SizedBox(height: 22),

                    // =====================================================
                    // RECENT CREDIT ACTIVITY
                    // =====================================================

                    const _SectionHeader(
                      icon:
                          Icons.account_balance_wallet_outlined,
                      title: "Recent Credit Activity",
                    ),

                    const SizedBox(height: 12),

                    const _CreditActivityCard(),

                    const SizedBox(height: 26),

                    // =====================================================
                    // SEARCH
                    // =====================================================

                    const _DashboardSearchBar(),

                    const SizedBox(height: 26),

                    // =====================================================
                    // FEATURED SKILLS
                    // =====================================================

                    const _SectionHeader(
                      icon:
                          Icons.local_fire_department_rounded,
                      title: "Featured Skills",
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      height: 165,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics:
                            const BouncingScrollPhysics(),
                        children: [
                          _FeaturedSkillCard(
                            title: "Programming",
                            subtitle:
                                "Learn coding & development",
                            icon: Icons.code_rounded,
                            onTap: () {
                              _openCategory("Programming");
                            },
                          ),

                          _FeaturedSkillCard(
                            title: "Design",
                            subtitle:
                                "UI/UX & creative design",
                            icon: Icons.palette_outlined,
                            onTap: () {
                              _openCategory("Design");
                            },
                          ),

                          _FeaturedSkillCard(
                            title: "AI & Data Science",
                            subtitle:
                                "Explore AI & machine learning",
                            icon: Icons.smart_toy_outlined,
                            onTap: () {
                              _openCategory(
                                "AI & Data Science",
                              );
                            },
                          ),

                          _FeaturedSkillCard(
                            title: "Photography",
                            subtitle:
                                "Capture better photos",
                            icon:
                                Icons.camera_alt_outlined,
                            onTap: () {
                              _openCategory("Photography");
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // =====================================================
                    // EXPLORE CATEGORIES
                    // =====================================================

                    const _SectionHeader(
                      icon: Icons.grid_view_rounded,
                      title: "Explore Categories",
                    ),

                    const SizedBox(height: 12),

                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics:
                          const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 2.25,
                      children: [
                        _CategoryCard(
                          title: "Programming",
                          icon: Icons.code_rounded,
                          onTap: () {
                            _openCategory("Programming");
                          },
                        ),

                        _CategoryCard(
                          title: "Design",
                          icon: Icons.palette_outlined,
                          onTap: () {
                            _openCategory("Design");
                          },
                        ),

                        _CategoryCard(
                          title: "AI & Data Science",
                          icon: Icons.smart_toy_outlined,
                          onTap: () {
                            _openCategory(
                              "AI & Data Science",
                            );
                          },
                        ),

                        _CategoryCard(
                          title: "Photography",
                          icon:
                              Icons.camera_alt_outlined,
                          onTap: () {
                            _openCategory("Photography");
                          },
                        ),

                        _CategoryCard(
                          title: "Music",
                          icon:
                              Icons.music_note_rounded,
                          onTap: () {
                            _openCategory("Music");
                          },
                        ),

                        _CategoryCard(
                          title: "Business",
                          icon:
                              Icons.business_center_outlined,
                          onTap: () {
                            _openCategory("Business");
                          },
                        ),

                        _CategoryCard(
                          title: "Cooking",
                          icon:
                              Icons.restaurant_outlined,
                          onTap: () {
                            _openCategory("Cooking");
                          },
                        ),

                        _CategoryCard(
                          title: "More",
                          icon: Icons.apps_rounded,
                          onTap: () {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "More categories will be added soon.",
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // =====================================================
                    // MY CONTRIBUTIONS
                    // =====================================================

                    const _SectionHeader(
                      icon:
                          Icons.video_library_rounded,
                      title: "My Contributions",
                    ),

                    const SizedBox(height: 12),

                    _MyContributionsEntryCard(
                      onTap: _openMyContributions,
                    ),

                    const SizedBox(height: 28),

                    // =====================================================
                    // SKILL EXCHANGE VIDEOS
                    // =====================================================

                    const _SectionHeader(
                      icon:
                          Icons.video_library_outlined,
                      title: "Skill Exchange Videos",
                    ),

                    const SizedBox(height: 12),

                    _SkillExchangeEntryCard(
                      onTap: _openMarketplace,
                    ),

                    const SizedBox(height: 28),

                    // =====================================================
                    // CONTINUE LEARNING
                    // =====================================================

                    const _SectionHeader(
                      icon:
                          Icons.play_circle_outline_rounded,
                      title: "Continue Learning",
                    ),

                    const SizedBox(height: 12),

                    const _ContinueLearningCard(),

                    const SizedBox(height: 24),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// GREETING HEADER
// ============================================================================

class _GreetingHeader extends StatelessWidget {
  final String name;

  const _GreetingHeader({
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        22,
        20,
        22,
        22,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1976D2),
            Color(0xFF42A5F5),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1976D2)
                .withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Good Afternoon",
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w400,
            ),
          ),

          const SizedBox(height: 5),

          Row(
            children: [
              const Text(
                "👋",
                style: TextStyle(fontSize: 25),
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          const Text(
            "What skill would you like to learn today?",
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// NOTIFICATIONS ENTRY CARD
// ============================================================================

class _NotificationsEntryCard extends StatelessWidget {
  final VoidCallback onTap;

  const _NotificationsEntryCard({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 17,
            vertical: 15,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.035),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: Color(0xFF1769E0),
                  size: 25,
                ),
              ),

              const SizedBox(width: 13),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Notifications",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF182230),
                      ),
                    ),

                    SizedBox(height: 3),

                    Text(
                      "Updates about your videos, credits and purchases",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8A93A3),
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9AA3B2),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// STAT CARD
// ============================================================================

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 82,
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius:
                  BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF1769E0),
              size: 21,
            ),
          ),

          const SizedBox(width: 11),

          Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF8A93A3),
                ),
              ),

              const SizedBox(height: 3),

              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF182230),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// MY WALLET ENTRY CARD
// ============================================================================

class _MyWalletEntryCard extends StatelessWidget {
  final int credits;
  final VoidCallback onTap;

  const _MyWalletEntryCard({
    required this.credits,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0D47A1),
                Color(0xFF1976D2),
                Color(0xFF42A5F5),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1976D2)
                    .withOpacity(0.16),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color:
                      Colors.white.withOpacity(0.17),
                  borderRadius:
                      BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 29,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "My Wallet",
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      "$credits credits available",
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white
                            .withOpacity(0.92),
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      "View balance & transaction history",
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white
                            .withOpacity(0.72),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color:
                      Colors.white.withOpacity(0.17),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// CREDIT ACTIVITY CARD
// ============================================================================

class _CreditActivityCard extends StatelessWidget {
  const _CreditActivityCard();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<
        QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('creditTransactions')
          .where(
            'userId',
            isEqualTo: user.uid,
          )
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return Container(
            height: 95,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
                  BorderRadius.circular(18),
            ),
            child: const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF1769E0),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return _buildEmptyCard(
            "Credit activity unavailable",
            Icons.error_outline_rounded,
          );
        }

        final documents =
            snapshot.data?.docs.toList() ?? [];

        if (documents.isEmpty) {
          return _buildEmptyCard(
            "No credit activity yet",
            Icons.account_balance_wallet_outlined,
          );
        }

        documents.sort((a, b) {
          final aTimestamp =
              _timestampToDate(
            a.data()['createdAt'],
          );

          final bTimestamp =
              _timestampToDate(
            b.data()['createdAt'],
          );

          return bTimestamp.compareTo(
            aTimestamp,
          );
        });

        final recentDocuments =
            documents.take(5).toList();

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
                BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color:
                    Colors.black.withOpacity(0.025),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children:
                recentDocuments.map((document) {
              final data = document.data();

              final String type =
                  data['type']?.toString() ?? '';

              final String reason =
                  data['reason']?.toString() ??
                      'Credit transaction';

              final int amount =
                  _parseAmount(
                data['amount'],
              );

              final bool earned =
                  type == 'earned';

              return _CreditActivityItem(
                reason: reason,
                amount: amount,
                earned: earned,
              );
            }).toList(),
          ),
        );
      },
    );
  }

  static DateTime _timestampToDate(
    dynamic value,
  ) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  static int _parseAmount(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is double) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  Widget _buildEmptyCard(
    String text,
    IconData icon,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color:
                Colors.black.withOpacity(0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius:
                  BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF1769E0),
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF6F7785),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// CREDIT ACTIVITY ITEM
// ============================================================================

class _CreditActivityItem extends StatelessWidget {
  final String reason;
  final int amount;
  final bool earned;

  const _CreditActivityItem({
    required this.reason,
    required this.amount,
    required this.earned,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 13,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: earned
                  ? const Color(0xFFEAF8EF)
                  : const Color(0xFFFFF1F1),
              borderRadius:
                  BorderRadius.circular(12),
            ),
            child: Icon(
              earned
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              color: earned
                  ? const Color(0xFF20A05A)
                  : const Color(0xFFE04F5F),
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              reason,
              maxLines: 2,
              overflow:
                  TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF263238),
              ),
            ),
          ),

          const SizedBox(width: 8),

          Text(
            earned
                ? "+$amount"
                : "-$amount",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: earned
                  ? const Color(0xFF20A05A)
                  : const Color(0xFFE04F5F),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// SEARCH BAR
// ============================================================================

class _DashboardSearchBar extends StatelessWidget {
  const _DashboardSearchBar();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withOpacity(0.035),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 17),

            const Icon(
              Icons.search_rounded,
              color: Color(0xFF8A93A3),
              size: 25,
            ),

            const SizedBox(width: 12),

            const Expanded(
              child: Text(
                "Search skills, tutorials, videos...",
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(0xFF6F7785),
                  fontSize: 14,
                ),
              ),
            ),

            Container(
              width: 48,
              height: 48,
              margin:
                  const EdgeInsets.only(
                right: 5,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius:
                    BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.tune_rounded,
                color: Color(0xFF1769E0),
                size: 23,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// SECTION HEADER
// ============================================================================

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 22,
          color: const Color(0xFF1769E0),
        ),

        const SizedBox(width: 8),

        Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: Color(0xFF182230),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// FEATURED SKILL CARD
// ============================================================================

class _FeaturedSkillCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _FeaturedSkillCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 205,
      margin:
          const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.transparent,
        borderRadius:
            BorderRadius.circular(19),
        child: InkWell(
          borderRadius:
              BorderRadius.circular(19),
          onTap: onTap,
          child: Ink(
            padding:
                const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient:
                  const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF1976D2),
                  Color(0xFF42A5F5),
                ],
              ),
              borderRadius:
                  BorderRadius.circular(19),
              boxShadow: [
                BoxShadow(
                  color:
                      const Color(0xFF1976D2)
                          .withOpacity(0.16),
                  blurRadius: 12,
                  offset:
                      const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration:
                      BoxDecoration(
                    color: Colors.white
                        .withOpacity(0.18),
                    borderRadius:
                        BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: 23,
                  ),
                ),

                const Spacer(),

                Text(
                  title,
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  subtitle,
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white
                        .withOpacity(0.88),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// CATEGORY CARD
// ============================================================================

class _CategoryCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius:
          BorderRadius.circular(16),
      child: InkWell(
        borderRadius:
            BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding:
              const EdgeInsets.symmetric(
            horizontal: 13,
          ),
          decoration: BoxDecoration(
            borderRadius:
                BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color:
                    Colors.black.withOpacity(0.025),
                blurRadius: 9,
                offset:
                    const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color:
                    const Color(0xFF1769E0),
                size: 20,
              ),

              const SizedBox(width: 9),

              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight:
                        FontWeight.w600,
                    color:
                        Color(0xFF263238),
                  ),
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
                color:
                    Color(0xFF9AA3B2),
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// MY CONTRIBUTIONS ENTRY CARD
// ============================================================================

class _MyContributionsEntryCard
    extends StatelessWidget {
  final VoidCallback onTap;

  const _MyContributionsEntryCard({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius:
          BorderRadius.circular(20),
      child: InkWell(
        borderRadius:
            BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          width: double.infinity,
          padding:
              const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient:
                const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1976D2),
                Color(0xFF42A5F5),
              ],
            ),
            borderRadius:
                BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color:
                    const Color(0xFF1976D2)
                        .withOpacity(0.16),
                blurRadius: 14,
                offset:
                    const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration:
                    BoxDecoration(
                  color: Colors.white
                      .withOpacity(0.18),
                  borderRadius:
                      BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.video_library_rounded,
                  color: Colors.white,
                  size: 29,
                ),
              ),

              const SizedBox(width: 14),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      "My Contributions",
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),

                    SizedBox(height: 5),

                    Text(
                      "Track your videos, AI validation and earned credits.",
                      maxLines: 2,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Container(
                width: 38,
                height: 38,
                decoration:
                    BoxDecoration(
                  color: Colors.white
                      .withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// SKILL EXCHANGE ENTRY CARD
// ============================================================================

class _SkillExchangeEntryCard
    extends StatelessWidget {
  final VoidCallback onTap;

  const _SkillExchangeEntryCard({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius:
          BorderRadius.circular(20),
      child: InkWell(
        borderRadius:
            BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          width: double.infinity,
          padding:
              const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient:
                const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1976D2),
                Color(0xFF42A5F5),
              ],
            ),
            borderRadius:
                BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color:
                    const Color(0xFF1976D2)
                        .withOpacity(0.16),
                blurRadius: 14,
                offset:
                    const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration:
                    BoxDecoration(
                  color: Colors.white
                      .withOpacity(0.18),
                  borderRadius:
                      BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.video_library_outlined,
                  color: Colors.white,
                  size: 29,
                ),
              ),

              const SizedBox(width: 14),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Learn from the Community",
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),

                    SizedBox(height: 5),

                    Text(
                      "Explore skill videos shared by other learners.",
                      maxLines: 2,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Container(
                width: 38,
                height: 38,
                decoration:
                    BoxDecoration(
                  color: Colors.white
                      .withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// CONTINUE LEARNING
// ============================================================================

class _ContinueLearningCard
    extends StatelessWidget {
  const _ContinueLearningCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding:
          const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(18),
        border: Border.all(
          color:
              const Color(0xFFE7EAF0),
        ),
        boxShadow: [
          BoxShadow(
            color:
                Colors.black.withOpacity(0.025),
            blurRadius: 10,
            offset:
                const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color:
                  const Color(0xFFEAF2FF),
              borderRadius:
                  BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.school_outlined,
              color:
                  Color(0xFF1769E0),
              size: 27,
            ),
          ),

          const SizedBox(width: 14),

          const Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  "Start learning something new",
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight:
                        FontWeight.w700,
                    color:
                        Color(0xFF182230),
                  ),
                ),

                SizedBox(height: 5),

                Text(
                  "Choose a skill above and begin your learning journey.",
                  maxLines: 2,
                  overflow:
                      TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color:
                        Color(0xFF8A93A3),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}