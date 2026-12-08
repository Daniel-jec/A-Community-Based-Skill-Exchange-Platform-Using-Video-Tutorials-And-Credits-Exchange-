import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final TextEditingController _searchController =
      TextEditingController();

  String selectedCategory = 'All';

  final List<String> categories = [
    'All',
    'Questions',
    'Tips',
    'Projects',
    'Learning',
  ];

  User? get currentUser => _auth.currentUser;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    // ValueListenableBuilder handles the rebuild.
  }

  // ============================================================
  // GET CURRENT USER NAME
  // ============================================================

  Future<String> _getCurrentUserName() async {
    final user = currentUser;

    if (user == null) {
      return 'Skill Exchange User';
    }

    try {
      final doc = await _firestore
          .collection('users')
          .doc(user.uid)
          .get();

      if (doc.exists) {
        final data = doc.data();

        final name = data?['name'];

        if (name is String && name.trim().isNotEmpty) {
          return name.trim();
        }
      }
    } catch (e) {
      debugPrint('Error getting user name: $e');
    }

    if (user.displayName != null &&
        user.displayName!.trim().isNotEmpty) {
      return user.displayName!.trim();
    }

    return 'Skill Exchange User';
  }

  // ============================================================
  // POSTS STREAM
  // ============================================================

  Stream<QuerySnapshot<Map<String, dynamic>>> get _postsStream {
    return _firestore
        .collection('communityPosts')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // ============================================================
  // SEARCH
  // ============================================================

  bool _matchesSearch(
    Map<String, dynamic> data,
    String query,
  ) {
    if (query.isEmpty) {
      return true;
    }

    final title =
        (data['title'] ?? '').toString().toLowerCase();

    final description =
        (data['description'] ?? '').toString().toLowerCase();

    final userName =
        (data['userName'] ?? '').toString().toLowerCase();

    final category =
        (data['category'] ?? '').toString().toLowerCase();

    return title.contains(query) ||
        description.contains(query) ||
        userName.contains(query) ||
        category.contains(query);
  }

  // ============================================================
  // CREATE POST
  // ============================================================

  void _showCreatePostDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _CreatePostSheet(
          firestore: _firestore,
          auth: _auth,
          getUserName: _getCurrentUserName,
        );
      },
    );
  }

  // ============================================================
  // EDIT POST
  // ============================================================

  void _showEditPostSheet(
    String postId,
    Map<String, dynamic> data,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _EditPostSheet(
          firestore: _firestore,
          auth: _auth,
          postId: postId,
          data: data,
        );
      },
    );
  }

  // ============================================================
  // DELETE POST
  // ============================================================

  Future<void> _deletePost(String postId) async {
    final user = currentUser;

    if (user == null) {
      _showMessage('Please sign in to delete posts.');
      return;
    }

    try {
      final postRef = _firestore
          .collection('communityPosts')
          .doc(postId);

      final postSnapshot = await postRef.get();

      if (!postSnapshot.exists) {
        _showMessage('This post no longer exists.');
        return;
      }

      final data = postSnapshot.data();

      if (data == null || data['userId'] != user.uid) {
        _showMessage('You can only delete your own posts.');
        return;
      }

      // Delete comments first.
      final commentsSnapshot =
          await postRef.collection('comments').get();

      final batch = _firestore.batch();

      for (final comment in commentsSnapshot.docs) {
        batch.delete(comment.reference);
      }

      batch.delete(postRef);

      await batch.commit();

      if (mounted) {
        _showMessage('Post deleted successfully.');
      }
    } catch (e) {
      debugPrint('Error deleting post: $e');

      if (mounted) {
        _showMessage('Unable to delete post.');
      }
    }
  }

  // ============================================================
  // DELETE POST CONFIRMATION
  // ============================================================

  void _confirmDeletePost(String postId) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete Post?',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF172033),
            ),
          ),
          content: const Text(
            'Are you sure you want to delete this post? '
            'This action cannot be undone.',
            style: TextStyle(
              color: Color(0xFF687386),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF687386),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await _deletePost(postId);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE53935),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // POST OPTIONS
  // ============================================================

  void _showPostOptions(
    String postId,
    Map<String, dynamic> data,
  ) {
    final user = currentUser;

    if (user == null) {
      return;
    }

    final postUserId =
        (data['userId'] ?? '').toString();

    final isOwner = postUserId == user.uid;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          padding: const EdgeInsets.fromLTRB(
            20,
            12,
            20,
            24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(26),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DEE7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),

                const SizedBox(height: 18),

                if (isOwner) ...[
                  // EDIT
                  ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F0FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        color: Color(0xFF1769E0),
                      ),
                    ),
                    title: const Text(
                      'Edit Post',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF172033),
                      ),
                    ),
                    subtitle: const Text(
                      'Change your post details',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A8494),
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();

                      Future.delayed(
                        const Duration(milliseconds: 150),
                        () {
                          if (mounted) {
                            _showEditPostSheet(
                              postId,
                              data,
                            );
                          }
                        },
                      );
                    },
                  ),

                  const SizedBox(height: 4),

                  // DELETE
                  ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFFE53935),
                      ),
                    ),
                    title: const Text(
                      'Delete Post',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFE53935),
                      ),
                    ),
                    subtitle: const Text(
                      'Permanently remove this post',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A8494),
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();

                      Future.delayed(
                        const Duration(milliseconds: 150),
                        () {
                          if (mounted) {
                            _confirmDeletePost(postId);
                          }
                        },
                      );
                    },
                  ),
                ] else ...[
                  // REPORT
                  ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.flag_outlined,
                        color: Color(0xFFE58A00),
                      ),
                    ),
                    title: const Text(
                      'Report Post',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF172033),
                      ),
                    ),
                    subtitle: const Text(
                      'Report inappropriate content',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A8494),
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();

                      Future.delayed(
                        const Duration(milliseconds: 150),
                        () {
                          if (mounted) {
                            _showReportDialog(
                              postId,
                              data,
                            );
                          }
                        },
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // REPORT DIALOG
  // ============================================================

  void _showReportDialog(
    String postId,
    Map<String, dynamic> data,
  ) {
    const reasons = [
      'Spam',
      'Harassment or bullying',
      'Inappropriate content',
      'False or misleading information',
      'Other',
    ];

    String selectedReason = reasons.first;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
            context,
            setDialogState,
          ) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: const Text(
                'Report Post',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF172033),
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Why are you reporting this post?',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF687386),
                    ),
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    value: selectedReason,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF5F7FA),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: reasons.map(
                      (reason) {
                        return DropdownMenuItem<String>(
                          value: reason,
                          child: Text(reason),
                        );
                      },
                    ).toList(),
                    onChanged: (value) {
                      if (value == null) return;

                      setDialogState(() {
                        selectedReason = value;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      color: Color(0xFF687386),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.of(dialogContext).pop();

                    await _submitReport(
                      postId: postId,
                      postData: data,
                      reason: selectedReason,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE58A00),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Report'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================
  // SUBMIT REPORT
  // ============================================================

  Future<void> _submitReport({
    required String postId,
    required Map<String, dynamic> postData,
    required String reason,
  }) async {
    final user = currentUser;

    if (user == null) {
      _showMessage('Please sign in to report a post.');
      return;
    }

    try {
      final existingReport = await _firestore
          .collection('reports')
          .where(
            'postId',
            isEqualTo: postId,
          )
          .where(
            'reportedBy',
            isEqualTo: user.uid,
          )
          .limit(1)
          .get();

      if (existingReport.docs.isNotEmpty) {
        _showMessage(
          'You have already reported this post.',
        );
        return;
      }

      await _firestore.collection('reports').add({
        'postId': postId,
        'reportedPostOwnerId':
            (postData['userId'] ?? '').toString(),
        'reportedBy': user.uid,
        'reportedUserName':
            (postData['userName'] ?? 'User').toString(),
        'reason': reason,
        'title':
            (postData['title'] ?? '').toString(),
        'description':
            (postData['description'] ?? '').toString(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        _showMessage(
          'Thank you. The post has been reported.',
        );
      }
    } catch (e) {
      debugPrint('Error submitting report: $e');

      if (mounted) {
        _showMessage(
          'Unable to submit report. Please try again.',
        );
      }
    }
  }

  // ============================================================
  // LIKE / UNLIKE
  // ============================================================

  Future<void> _toggleLike(
    String postId,
    List<dynamic> likedBy,
  ) async {
    final user = currentUser;

    if (user == null) {
      _showMessage('Please sign in to like posts.');
      return;
    }

    final userId = user.uid;

    final postRef = _firestore
        .collection('communityPosts')
        .doc(postId);

    try {
      if (likedBy.contains(userId)) {
        await postRef.update({
          'likedBy': FieldValue.arrayRemove([userId]),
        });
      } else {
        await postRef.update({
          'likedBy': FieldValue.arrayUnion([userId]),
        });
      }
    } catch (e) {
      debugPrint('Error updating like: $e');

      if (mounted) {
        _showMessage('Unable to update like.');
      }
    }
  }

  // ============================================================
  // COMMENTS
  // ============================================================

  void _showComments(String postId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _CommentsSheet(
          firestore: _firestore,
          auth: _auth,
          postId: postId,
          getUserName: _getCurrentUserName,
        );
      },
    );
  }

  // ============================================================
  // SHARE POST
  // ============================================================

  Future<void> _sharePost({
    required String title,
    required String description,
    required String userName,
  }) async {
    try {
      final text = '''
$title

$description

Posted by $userName on Skill Exchange.

Join the discussion on Skill Exchange!
''';

      await SharePlus.instance.share(
        ShareParams(
          text: text.trim(),
          subject: 'Skill Exchange Community Post',
        ),
      );
    } catch (e) {
      debugPrint('Error sharing post: $e');

      if (mounted) {
        _showMessage('Unable to share this post.');
      }
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),

      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await Future.delayed(
                    const Duration(milliseconds: 400),
                  );
                },

                child: StreamBuilder<
                    QuerySnapshot<Map<String, dynamic>>>(
                  stream: _postsStream,

                  builder: (context, snapshot) {
                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    if (snapshot.hasError) {
                      return ListView(
                        physics:
                            const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 150),
                          _buildErrorState(
                            snapshot.error.toString(),
                          ),
                        ],
                      );
                    }

                    final documents =
                        snapshot.data?.docs ?? [];

                    return ValueListenableBuilder<
                        TextEditingValue>(
                      valueListenable: _searchController,

                      builder: (
                        context,
                        searchValue,
                        child,
                      ) {
                        final query = searchValue.text
                            .trim()
                            .toLowerCase();

                        final visibleDocuments =
                            documents.where((doc) {
                          final data = doc.data();

                          final category =
                              (data['category'] ?? '')
                                  .toString();

                          final matchesCategory =
                              selectedCategory == 'All' ||
                                  category ==
                                      selectedCategory;

                          final matchesSearch =
                              _matchesSearch(
                            data,
                            query,
                          );

                          return matchesCategory &&
                              matchesSearch;
                        }).toList();

                        return ListView(
                          physics:
                              const AlwaysScrollableScrollPhysics(),

                          padding: const EdgeInsets.fromLTRB(
                            14,
                            0,
                            14,
                            100,
                          ),

                          children: [
                            _buildSearchBar(),

                            const SizedBox(height: 16),

                            _buildCategoryFilters(),

                            const SizedBox(height: 22),

                            _buildSectionHeader(
                              visibleDocuments.length,
                            ),

                            const SizedBox(height: 12),

                            if (visibleDocuments.isEmpty)
                              _buildEmptyState()
                            else
                              ...visibleDocuments.map(
                                (doc) {
                                  final data =
                                      doc.data();

                                  final likedBy =
                                      data['likedBy'] is List
                                          ? List<dynamic>.from(
                                              data['likedBy'],
                                            )
                                          : <dynamic>[];

                                  final isLiked =
                                      currentUser != null &&
                                          likedBy.contains(
                                            currentUser!.uid,
                                          );

                                  Timestamp? createdAt;

                                  if (data['createdAt']
                                      is Timestamp) {
                                    createdAt =
                                        data['createdAt']
                                            as Timestamp;
                                  }

                                  return Padding(
                                    padding:
                                        const EdgeInsets.only(
                                      bottom: 14,
                                    ),

                                    child: _PostCard(
                                      postId: doc.id,

                                      name:
                                          (data['userName'] ??
                                                  'User')
                                              .toString(),

                                      category:
                                          (data['category'] ??
                                                  'Learning')
                                              .toString(),

                                      title:
                                          (data['title'] ?? '')
                                              .toString(),

                                      description:
                                          (data['description'] ??
                                                  '')
                                              .toString(),

                                      createdAt: createdAt,

                                      likes: likedBy.length,

                                      isLiked: isLiked,

                                      firestore: _firestore,

                                      isOwner:
                                          currentUser != null &&
                                              data['userId'] ==
                                                  currentUser!.uid,

                                      onLike: () {
                                        _toggleLike(
                                          doc.id,
                                          likedBy,
                                        );
                                      },

                                      onComment: () {
                                        _showComments(
                                          doc.id,
                                        );
                                      },

                                      onOptions: () {
                                        _showPostOptions(
                                          doc.id,
                                          data,
                                        );
                                      },

                                      onShare: () {
                                        _sharePost(
                                          title:
                                              (data['title'] ??
                                                      '')
                                                  .toString(),
                                          description:
                                              (data['description'] ??
                                                      '')
                                                  .toString(),
                                          userName:
                                              (data['userName'] ??
                                                      'User')
                                                  .toString(),
                                        );
                                      },
                                    ),
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),

      // ============================================================
      // CREATE POST BUTTON
      // ============================================================

      floatingActionButton:
          FloatingActionButton.extended(
        onPressed: _showCreatePostDialog,
        backgroundColor: const Color(0xFF1769E0),
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.add),
        label: const Text(
          'Create Post',
          style: TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        20,
        18,
        20,
        16,
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F0FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.people_alt_outlined,
              color: Color(0xFF1769E0),
              size: 25,
            ),
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Community',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF172033),
                  ),
                ),

                SizedBox(height: 2),

                Text(
                  'Learn, share and connect with others.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF7A8494),
                  ),
                ),
              ],
            ),
          ),

          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: Color(0xFF172033),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH BAR
  // ============================================================

  Widget _buildSearchBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: TextField(
        controller: _searchController,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        autocorrect: true,
        enableSuggestions: true,
        decoration: const InputDecoration(
          prefixIcon: Icon(
            Icons.search,
            color: Color(0xFF7A8494),
          ),
          hintText: 'Search community...',
          hintStyle: TextStyle(
            fontSize: 13,
            color: Color(0xFF9AA3B2),
          ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            vertical: 16,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CATEGORY FILTERS
  // ============================================================

  Widget _buildCategoryFilters() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, __) =>
            const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];

          final isSelected =
              selectedCategory == category;

          return GestureDetector(
            onTap: () {
              setState(() {
                selectedCategory = category;
              });
            },

            child: AnimatedContainer(
              duration:
                  const Duration(milliseconds: 180),

              padding:
                  const EdgeInsets.symmetric(
                horizontal: 16,
              ),

              alignment: Alignment.center,

              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF1769E0)
                    : Colors.white,
                borderRadius:
                    BorderRadius.circular(20),
              ),

              child: Text(
                category,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? Colors.white
                      : const Color(0xFF4B5565),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // SECTION HEADER
  // ============================================================

  Widget _buildSectionHeader(int postCount) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Recent Discussions',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Color(0xFF172033),
            ),
          ),
        ),

        Text(
          '$postCount posts',
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF7A8494),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 30,
        vertical: 50,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.forum_outlined,
            size: 50,
            color: Color(0xFF1769E0),
          ),

          SizedBox(height: 14),

          Text(
            'No discussions found',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF172033),
            ),
          ),

          SizedBox(height: 6),

          Text(
            'Try another search or category.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF7A8494),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ERROR STATE
  // ============================================================

  Widget _buildErrorState(String error) {
    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 48,
            color: Color(0xFF1769E0),
          ),

          const SizedBox(height: 14),

          const Text(
            'Unable to load community posts',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF172033),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF7A8494),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// CREATE POST SHEET
// ============================================================================

class _CreatePostSheet extends StatefulWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final Future<String> Function() getUserName;

  const _CreatePostSheet({
    required this.firestore,
    required this.auth,
    required this.getUserName,
  });

  @override
  State<_CreatePostSheet> createState() =>
      _CreatePostSheetState();
}

class _CreatePostSheetState
    extends State<_CreatePostSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  String _postCategory = 'Questions';

  bool _isPublishing = false;

  @override
  void initState() {
    super.initState();

    _titleController =
        TextEditingController();

    _descriptionController =
        TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  Future<void> _publishPost() async {
    final user = widget.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please sign in to create a post.',
          ),
        ),
      );

      return;
    }

    final title =
        _titleController.text.trim();

    final description =
        _descriptionController.text.trim();

    if (title.isEmpty ||
        description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter a title and description.',
          ),
        ),
      );

      return;
    }

    if (_isPublishing) return;

    setState(() {
      _isPublishing = true;
    });

    try {
      final userName =
          await widget.getUserName();

      await widget.firestore
          .collection('communityPosts')
          .add({
        'userId': user.uid,
        'userName': userName,
        'category': _postCategory,
        'title': title,
        'description': description,
        'createdAt':
            FieldValue.serverTimestamp(),
        'likedBy': <String>[],
      });

      if (!mounted) return;

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your post has been published.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to create post: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPublishing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,

      borderRadius:
          const BorderRadius.vertical(
        top: Radius.circular(28),
      ),

      clipBehavior: Clip.antiAlias,

      child: SafeArea(
        top: false,

        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            24 +
                MediaQuery.of(context)
                    .viewInsets
                    .bottom,
          ),

          child: SingleChildScrollView(
            keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior
                    .onDrag,

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9DEE7),
                      borderRadius:
                          BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Create a Post',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF172033),
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Share something useful with the community.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF7A8494),
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Category',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF26354D),
                  ),
                ),

                const SizedBox(height: 8),

                DropdownButtonFormField<String>(
                  value: _postCategory,

                  decoration: InputDecoration(
                    filled: true,
                    fillColor:
                        const Color(0xFFF5F7FA),

                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),

                    contentPadding:
                        const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 14,
                    ),
                  ),

                  items: const [
                    DropdownMenuItem(
                      value: 'Questions',
                      child: Text('Questions'),
                    ),
                    DropdownMenuItem(
                      value: 'Tips',
                      child: Text('Tips'),
                    ),
                    DropdownMenuItem(
                      value: 'Projects',
                      child: Text('Projects'),
                    ),
                    DropdownMenuItem(
                      value: 'Learning',
                      child: Text('Learning'),
                    ),
                  ],

                  onChanged: _isPublishing
                      ? null
                      : (value) {
                          if (value == null) return;

                          setState(() {
                            _postCategory = value;
                          });
                        },
                ),

                const SizedBox(height: 18),

                const Text(
                  'Title',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF26354D),
                  ),
                ),

                const SizedBox(height: 8),

                TextField(
                  controller: _titleController,
                  maxLength: 80,
                  textInputAction:
                      TextInputAction.next,

                  decoration: InputDecoration(
                    hintText:
                        'What would you like to share?',
                    filled: true,
                    fillColor:
                        const Color(0xFFF5F7FA),

                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Description',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF26354D),
                  ),
                ),

                const SizedBox(height: 8),

                TextField(
                  controller:
                      _descriptionController,
                  maxLines: 5,
                  maxLength: 500,
                  keyboardType:
                      TextInputType.multiline,
                  textInputAction:
                      TextInputAction.newline,

                  decoration: InputDecoration(
                    hintText:
                        'Tell the community more...',
                    filled: true,
                    fillColor:
                        const Color(0xFFF5F7FA),

                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,

                  child: ElevatedButton(
                    onPressed: _isPublishing
                        ? null
                        : _publishPost,

                    style:
                        ElevatedButton.styleFrom(
                      backgroundColor:
                          const Color(0xFF1769E0),
                      foregroundColor:
                          Colors.white,
                      disabledBackgroundColor:
                          const Color(0xFF9ABBEF),
                      elevation: 0,

                      padding:
                          const EdgeInsets.symmetric(
                        vertical: 16,
                      ),

                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(14),
                      ),
                    ),

                    child: _isPublishing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Publish Post',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight:
                                  FontWeight.w600,
                            ),
                          ),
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
// EDIT POST SHEET
// ============================================================================

class _EditPostSheet extends StatefulWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final String postId;
  final Map<String, dynamic> data;

  const _EditPostSheet({
    required this.firestore,
    required this.auth,
    required this.postId,
    required this.data,
  });

  @override
  State<_EditPostSheet> createState() =>
      _EditPostSheetState();
}

class _EditPostSheetState
    extends State<_EditPostSheet> {
  late final TextEditingController
      _titleController;

  late final TextEditingController
      _descriptionController;

  late String _postCategory;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    _titleController =
        TextEditingController(
      text:
          (widget.data['title'] ?? '')
              .toString(),
    );

    _descriptionController =
        TextEditingController(
      text:
          (widget.data['description'] ?? '')
              .toString(),
    );

    _postCategory =
        (widget.data['category'] ??
                'Questions')
            .toString();

    const validCategories = [
      'Questions',
      'Tips',
      'Projects',
      'Learning',
    ];

    if (!validCategories.contains(
      _postCategory,
    )) {
      _postCategory = 'Questions';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  Future<void> _saveChanges() async {
    final user =
        widget.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please sign in to edit posts.',
          ),
        ),
      );

      return;
    }

    final title =
        _titleController.text.trim();

    final description =
        _descriptionController.text.trim();

    if (title.isEmpty ||
        description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter a title and description.',
          ),
        ),
      );

      return;
    }

    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final postRef =
          widget.firestore
              .collection('communityPosts')
              .doc(widget.postId);

      final postSnapshot =
          await postRef.get();

      if (!postSnapshot.exists) {
        if (!mounted) return;

        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'This post no longer exists.',
            ),
          ),
        );

        return;
      }

      final postData =
          postSnapshot.data();

      if (postData == null ||
          postData['userId'] != user.uid) {
        if (!mounted) return;

        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'You can only edit your own posts.',
            ),
          ),
        );

        return;
      }

      await postRef.update({
        'title': title,
        'description': description,
        'category': _postCategory,
        'updatedAt':
            FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Post updated successfully.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'Failed to update post: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,

      borderRadius:
          const BorderRadius.vertical(
        top: Radius.circular(28),
      ),

      clipBehavior: Clip.antiAlias,

      child: SafeArea(
        top: false,

        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            24 +
                MediaQuery.of(context)
                    .viewInsets
                    .bottom,
          ),

          child: SingleChildScrollView(
            keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior
                    .onDrag,

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color:
                          const Color(0xFFD9DEE7),
                      borderRadius:
                          BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Edit Post',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight:
                        FontWeight.w700,
                    color:
                        Color(0xFF172033),
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Make changes to your community post.',
                  style: TextStyle(
                    fontSize: 13,
                    color:
                        Color(0xFF7A8494),
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Category',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        FontWeight.w600,
                    color:
                        Color(0xFF26354D),
                  ),
                ),

                const SizedBox(height: 8),

                DropdownButtonFormField<String>(
                  value: _postCategory,

                  decoration:
                      InputDecoration(
                    filled: true,
                    fillColor:
                        const Color(
                      0xFFF5F7FA,
                    ),

                    border:
                        OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(
                        14,
                      ),
                      borderSide:
                          BorderSide.none,
                    ),

                    contentPadding:
                        const EdgeInsets
                            .symmetric(
                      horizontal: 15,
                      vertical: 14,
                    ),
                  ),

                  items: const [
                    DropdownMenuItem(
                      value: 'Questions',
                      child:
                          Text('Questions'),
                    ),
                    DropdownMenuItem(
                      value: 'Tips',
                      child: Text('Tips'),
                    ),
                    DropdownMenuItem(
                      value: 'Projects',
                      child:
                          Text('Projects'),
                    ),
                    DropdownMenuItem(
                      value: 'Learning',
                      child:
                          Text('Learning'),
                    ),
                  ],

                  onChanged: _isSaving
                      ? null
                      : (value) {
                          if (value == null) {
                            return;
                          }

                          setState(() {
                            _postCategory =
                                value;
                          });
                        },
                ),

                const SizedBox(height: 18),

                const Text(
                  'Title',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        FontWeight.w600,
                    color:
                        Color(0xFF26354D),
                  ),
                ),

                const SizedBox(height: 8),

                TextField(
                  controller:
                      _titleController,
                  maxLength: 80,
                  textInputAction:
                      TextInputAction.next,

                  decoration:
                      InputDecoration(
                    hintText:
                        'What would you like to share?',
                    filled: true,
                    fillColor:
                        const Color(
                      0xFFF5F7FA,
                    ),

                    border:
                        OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(
                        14,
                      ),
                      borderSide:
                          BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Description',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        FontWeight.w600,
                    color:
                        Color(0xFF26354D),
                  ),
                ),

                const SizedBox(height: 8),

                TextField(
                  controller:
                      _descriptionController,
                  maxLines: 5,
                  maxLength: 500,
                  keyboardType:
                      TextInputType.multiline,
                  textInputAction:
                      TextInputAction.newline,

                  decoration:
                      InputDecoration(
                    hintText:
                        'Tell the community more...',
                    filled: true,
                    fillColor:
                        const Color(
                      0xFFF5F7FA,
                    ),

                    border:
                        OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(
                        14,
                      ),
                      borderSide:
                          BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,

                  child:
                      ElevatedButton(
                    onPressed:
                        _isSaving
                            ? null
                            : _saveChanges,

                    style:
                        ElevatedButton
                            .styleFrom(
                      backgroundColor:
                          const Color(
                        0xFF1769E0,
                      ),
                      foregroundColor:
                          Colors.white,
                      disabledBackgroundColor:
                          const Color(
                        0xFF9ABBEF,
                      ),
                      elevation: 0,

                      padding:
                          const EdgeInsets
                              .symmetric(
                        vertical: 16,
                      ),

                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(
                          14,
                        ),
                      ),
                    ),

                    child:
                        _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth:
                                      2,
                                  color:
                                      Colors.white,
                                ),
                              )
                            : const Text(
                                'Save Changes',
                                style:
                                    TextStyle(
                                  fontSize: 15,
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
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
// POST CARD
// ============================================================================

class _PostCard extends StatelessWidget {
  final String postId;
  final String name;
  final String category;
  final String title;
  final String description;
  final Timestamp? createdAt;
  final int likes;
  final bool isLiked;
  final bool isOwner;
  final FirebaseFirestore firestore;

  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onOptions;
  final VoidCallback onShare;

  const _PostCard({
    required this.postId,
    required this.name,
    required this.category,
    required this.title,
    required this.description,
    required this.createdAt,
    required this.likes,
    required this.isLiked,
    required this.isOwner,
    required this.firestore,
    required this.onLike,
    required this.onComment,
    required this.onOptions,
    required this.onShare,
  });

  String _formatTime() {
    if (createdAt == null) {
      return 'Just now';
    }

    final date = createdAt!.toDate();

    final difference =
        DateTime.now().difference(date);

    if (difference.inSeconds < 60) {
      return 'Just now';
    }

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    }

    if (difference.inHours < 24) {
      return '${difference.inHours} hr ago';
    }

    if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
      _commentsStream() {
    return firestore
        .collection('communityPosts')
        .doc(postId)
        .collection('comments')
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final initial =
        name.isNotEmpty
            ? name[0].toUpperCase()
            : 'U';

    return Container(
      padding: const EdgeInsets.all(17),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(19),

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

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          // USER HEADER

          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor:
                    const Color(0xFFE6F0FF),

                child: Text(
                  initial,
                  style: const TextStyle(
                    fontWeight:
                        FontWeight.w700,
                    color:
                        Color(0xFF1769E0),
                  ),
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      name,
                      style:
                          const TextStyle(
                        fontSize: 14,
                        fontWeight:
                            FontWeight.w700,
                        color:
                            Color(0xFF172033),
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      _formatTime(),
                      style:
                          const TextStyle(
                        fontSize: 11,
                        color:
                            Color(0xFF9AA3B2),
                      ),
                    ),
                  ],
                ),
              ),

              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),

                decoration:
                    BoxDecoration(
                  color:
                      const Color(0xFFEAF2FF),
                  borderRadius:
                      BorderRadius.circular(10),
                ),

                child: Text(
                  category,
                  style:
                      const TextStyle(
                    fontSize: 10,
                    fontWeight:
                        FontWeight.w600,
                    color:
                        Color(0xFF1769E0),
                  ),
                ),
              ),

              const SizedBox(width: 4),

              IconButton(
                onPressed: onOptions,

                icon: const Icon(
                  Icons.more_vert_rounded,
                  color:
                      Color(0xFF687386),
                  size: 21,
                ),

                tooltip:
                    isOwner
                        ? 'Post options'
                        : 'More options',

                padding:
                    const EdgeInsets.all(4),

                constraints:
                    const BoxConstraints(
                  minWidth: 34,
                  minHeight: 34,
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          // TITLE

          Text(
            title,
            style:
                const TextStyle(
              fontSize: 16,
              fontWeight:
                  FontWeight.w700,
              color:
                  Color(0xFF172033),
            ),
          ),

          const SizedBox(height: 7),

          // DESCRIPTION

          Text(
            description,
            style:
                const TextStyle(
              fontSize: 13,
              height: 1.45,
              color:
                  Color(0xFF687386),
            ),
          ),

          const SizedBox(height: 15),

          const Divider(
            height: 1,
            color:
                Color(0xFFEDF0F4),
          ),

          const SizedBox(height: 8),

          // ACTIONS

          Row(
            children: [
              _PostAction(
                icon: isLiked
                    ? Icons.favorite
                    : Icons.favorite_border,
                label: '$likes',
                active: isLiked,
                onTap: onLike,
              ),

              const SizedBox(width: 24),

              StreamBuilder<
                  QuerySnapshot<
                      Map<String, dynamic>>>(
                stream:
                    _commentsStream(),

                builder:
                    (context, snapshot) {
                  final count =
                      snapshot.data
                              ?.docs.length ??
                          0;

                  return _PostAction(
                    icon: Icons
                        .chat_bubble_outline_rounded,
                    label: '$count',
                    onTap: onComment,
                  );
                },
              ),

              const Spacer(),

              IconButton(
                onPressed: onShare,
                tooltip: 'Share',
                splashRadius: 22,
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(
                  minWidth: 40,
                  minHeight: 40,
                ),
                icon: const Icon(
                  Icons.share_outlined,
                  size: 19,
                  color: Color(0xFF7A8494),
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
// POST ACTION
// ============================================================================

class _PostAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PostAction({
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius:
          BorderRadius.circular(12),

      child: Padding(
        padding:
            const EdgeInsets.symmetric(
          vertical: 5,
          horizontal: 2,
        ),

        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: active
                  ? const Color(0xFFE53935)
                  : const Color(0xFF687386),
            ),

            const SizedBox(width: 6),

            Text(
              label,
              style:
                  const TextStyle(
                fontSize: 12,
                fontWeight:
                    FontWeight.w500,
                color:
                    Color(0xFF687386),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// COMMENTS SHEET
// ============================================================================

class _CommentsSheet extends StatefulWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final String postId;
  final Future<String> Function() getUserName;

  const _CommentsSheet({
    required this.firestore,
    required this.auth,
    required this.postId,
    required this.getUserName,
  });

  @override
  State<_CommentsSheet> createState() =>
      _CommentsSheetState();
}

class _CommentsSheetState
    extends State<_CommentsSheet> {
  late final TextEditingController
      _commentController;

  bool _isSending = false;

  @override
  void initState() {
    super.initState();

    _commentController =
        TextEditingController();
  }

  @override
  void dispose() {
    _commentController.dispose();

    super.dispose();
  }

  // ============================================================
  // COMMENTS STREAM
  // ============================================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      get _commentsStream {
    return widget.firestore
        .collection('communityPosts')
        .doc(widget.postId)
        .collection('comments')
        .orderBy(
          'createdAt',
          descending: false,
        )
        .snapshots();
  }

  // ============================================================
  // ADD COMMENT
  // ============================================================

  Future<void> _addComment() async {
    final user =
        widget.auth.currentUser;

    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'Please sign in to comment.',
            ),
          ),
        );
      }

      return;
    }

    final text =
        _commentController.text.trim();

    if (text.isEmpty) {
      return;
    }

    if (_isSending) {
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      final userName =
          await widget.getUserName();

      final commentRef =
          widget.firestore
              .collection('communityPosts')
              .doc(widget.postId)
              .collection('comments')
              .doc();

      await commentRef.set({
        'userId': user.uid,
        'userName': userName,
        'comment': text,
        'createdAt':
            FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      _commentController.clear();

      FocusScope.of(context).unfocus();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          SnackBar(
            content: Text(
              'Failed to add comment: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // ============================================================
  // DELETE COMMENT
  // ============================================================

  Future<void> _deleteComment(
    String commentId,
  ) async {
    final user =
        widget.auth.currentUser;

    if (user == null) return;

    try {
      final commentRef =
          widget.firestore
              .collection('communityPosts')
              .doc(widget.postId)
              .collection('comments')
              .doc(commentId);

      final snapshot =
          await commentRef.get();

      if (!snapshot.exists) {
        return;
      }

      final data =
          snapshot.data();

      if (data == null ||
          data['userId'] != user.uid) {
        return;
      }

      await commentRef.delete();

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'Comment deleted.',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint(
        'Error deleting comment: $e',
      );

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to delete comment.',
            ),
          ),
        );
      }
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,

      borderRadius:
          const BorderRadius.vertical(
        top: Radius.circular(26),
      ),

      clipBehavior: Clip.antiAlias,

      child: SafeArea(
        top: false,

        child: SizedBox(
          height:
              MediaQuery.of(context)
                      .size
                      .height *
                  0.72,

          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(
              20,
              12,
              20,
              12,
            ),

            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 5,

                  decoration:
                      BoxDecoration(
                    color:
                        const Color(
                      0xFFD9DEE7,
                    ),
                    borderRadius:
                        BorderRadius.circular(
                      10,
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                StreamBuilder<
                    QuerySnapshot<
                        Map<String, dynamic>>>(
                  stream:
                      widget.firestore
                          .collection(
                              'communityPosts')
                          .doc(
                              widget.postId)
                          .collection(
                              'comments')
                          .snapshots(),

                  builder:
                      (context, snapshot) {
                    final count =
                        snapshot.data
                                ?.docs.length ??
                            0;

                    return Align(
                      alignment:
                          Alignment.centerLeft,

                      child: Text(
                        'Comments ($count)',
                        style:
                            const TextStyle(
                          fontSize: 20,
                          fontWeight:
                              FontWeight.w700,
                          color:
                              Color(0xFF172033),
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 20),

                Expanded(
                  child: StreamBuilder<
                      QuerySnapshot<
                          Map<String,
                              dynamic>>>(
                    stream:
                        _commentsStream,

                    builder:
                        (context, snapshot) {
                      if (snapshot
                              .connectionState ==
                          ConnectionState
                              .waiting) {
                        return const Center(
                          child:
                              CircularProgressIndicator(),
                        );
                      }

                      if (snapshot.hasError) {
                        return const Center(
                          child: Text(
                            'Unable to load comments.',
                            style:
                                TextStyle(
                              color:
                                  Color(
                                0xFF7A8494,
                              ),
                            ),
                          ),
                        );
                      }

                      final comments =
                          snapshot.data
                                  ?.docs ??
                              [];

                      if (comments.isEmpty) {
                        return const Center(
                          child: Text(
                            'No comments yet.\n'
                            'Be the first to comment!',
                            textAlign:
                                TextAlign.center,
                            style:
                                TextStyle(
                              color:
                                  Color(
                                0xFF7A8494,
                              ),
                            ),
                          ),
                        );
                      }

                      return ListView.builder(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior
                                .onDrag,

                        itemCount:
                            comments.length,

                        itemBuilder:
                            (context, index) {
                          final data =
                              comments[index]
                                  .data();

                          final name =
                              (data[
                                          'userName'] ??
                                      'User')
                                  .toString();

                          final comment =
                              (data[
                                          'comment'] ??
                                      '')
                                  .toString();

                          final userId =
                              (data[
                                          'userId'] ??
                                      '')
                                  .toString();

                          Timestamp? createdAt;

                          if (data[
                                  'createdAt']
                              is Timestamp) {
                            createdAt =
                                data[
                                        'createdAt']
                                    as Timestamp;
                          }

                          final initial =
                              name.isNotEmpty
                                  ? name[0]
                                      .toUpperCase()
                                  : 'U';

                          return _CommentTile(
                            initials:
                                initial,
                            name:
                                name,
                            comment:
                                comment,
                            createdAt:
                                createdAt,
                            isOwner:
                                userId ==
                                    widget
                                        .auth
                                        .currentUser
                                        ?.uid,
                            onDelete:
                                () =>
                                    _deleteComment(
                              comments[index]
                                  .id,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),

                const SizedBox(height: 10),

                Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.end,

                  children: [
                    Expanded(
                      child: TextField(
                        controller:
                            _commentController,

                        minLines: 1,
                        maxLines: 4,

                        textInputAction:
                            TextInputAction
                                .newline,

                        keyboardType:
                            TextInputType
                                .multiline,

                        decoration:
                            InputDecoration(
                          hintText:
                              'Write a comment...',
                          filled: true,
                          fillColor:
                              const Color(
                            0xFFF5F7FA,
                          ),

                          border:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius
                                    .circular(
                              24,
                            ),
                            borderSide:
                                BorderSide.none,
                          ),

                          contentPadding:
                              const EdgeInsets
                                  .symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    GestureDetector(
                      onTap: _isSending
                          ? null
                          : _addComment,

                      child: Container(
                        width: 46,
                        height: 46,

                        decoration:
                            BoxDecoration(
                          color: _isSending
                              ? const Color(
                                  0xFF9ABBEF,
                                )
                              : const Color(
                                  0xFF1769E0,
                                ),
                          shape:
                              BoxShape.circle,
                        ),

                        child: _isSending
                            ? const Padding(
                                padding:
                                    EdgeInsets.all(
                                  14,
                                ),

                                child:
                                    CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color:
                                      Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons
                                    .send_rounded,
                                color:
                                    Colors.white,
                                size: 20,
                              ),
                      ),
                    ),
                  ],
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
// COMMENT TILE
// ============================================================================

class _CommentTile
    extends StatelessWidget {
  final String initials;
  final String name;
  final String comment;
  final Timestamp? createdAt;
  final bool isOwner;
  final VoidCallback onDelete;

  const _CommentTile({
    required this.initials,
    required this.name,
    required this.comment,
    required this.createdAt,
    required this.isOwner,
    required this.onDelete,
  });

  String _formatTime() {
    if (createdAt == null) {
      return 'Just now';
    }

    final date =
        createdAt!.toDate();

    final difference =
        DateTime.now()
            .difference(date);

    if (difference.inSeconds < 60) {
      return 'Just now';
    }

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    }

    if (difference.inHours < 24) {
      return '${difference.inHours} hr ago';
    }

    if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  void _confirmDelete(
    BuildContext context,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(18),
          ),

          title: const Text(
            'Delete Comment?',
            style: TextStyle(
              fontWeight:
                  FontWeight.w700,
              color:
                  Color(0xFF172033),
            ),
          ),

          content: const Text(
            'Are you sure you want to delete this comment?',
            style: TextStyle(
              color:
                  Color(0xFF687386),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop();
              },

              child: const Text(
                'Cancel',
                style: TextStyle(
                  color:
                      Color(0xFF687386),
                ),
              ),
            ),

            ElevatedButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop();

                onDelete();
              },

              style:
                  ElevatedButton.styleFrom(
                backgroundColor:
                    const Color(
                  0xFFE53935,
                ),
                foregroundColor:
                    Colors.white,
                elevation: 0,
              ),

              child:
                  const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(
      BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 18,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          CircleAvatar(
            radius: 18,

            backgroundColor:
                const Color(
              0xFFE6F0FF,
            ),

            child: Text(
              initials,
              style:
                  const TextStyle(
                fontSize: 12,
                fontWeight:
                    FontWeight.w700,
                color:
                    Color(0xFF1769E0),
              ),
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Container(
              padding:
                  const EdgeInsets.all(12),

              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xFFF5F7FA,
                ),

                borderRadius:
                    BorderRadius.circular(
                  14,
                ),
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style:
                              const TextStyle(
                            fontSize: 13,
                            fontWeight:
                                FontWeight.w700,
                            color:
                                Color(
                              0xFF172033,
                            ),
                          ),
                        ),
                      ),

                      if (isOwner)
                        InkWell(
                          onTap: () =>
                              _confirmDelete(
                            context,
                          ),

                          child:
                              const Icon(
                            Icons
                                .delete_outline_rounded,
                            size: 18,
                            color:
                                Color(
                              0xFFE53935,
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 4),

                  Text(
                    comment,
                    style:
                        const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color:
                          Color(
                        0xFF687386,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    _formatTime(),
                    style:
                        const TextStyle(
                      fontSize: 10,
                      color:
                          Color(
                        0xFF9AA3B2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}