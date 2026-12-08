import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class LearningRequestsScreen extends StatefulWidget {
  const LearningRequestsScreen({super.key});

  @override
  State<LearningRequestsScreen> createState() =>
      _LearningRequestsScreenState();
}

class _LearningRequestsScreenState
    extends State<LearningRequestsScreen> {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  bool _isLoading = true;

  String? _errorMessage;

  List<Map<String, dynamic>> _requests = [];

  @override
  void initState() {
    super.initState();
    _loadLearningRequests();
  }

  // ============================================================
  // LOAD OPEN LEARNING REQUESTS
  // ============================================================

  Future<void> _loadLearningRequests() async {
    try {
      final currentUser = _auth.currentUser;

      if (currentUser == null) {
        throw Exception('User is not logged in.');
      }

      final snapshot = await _firestore
          .collection('learningRequests')
          .where(
            'status',
            isEqualTo: 'open',
          )
          .get();

      final List<Map<String, dynamic>> loadedRequests = [];

      for (final document in snapshot.docs) {
        final data = document.data();

        // --------------------------------------------------------
        // DON'T SHOW THE CURRENT USER'S OWN REQUESTS
        // --------------------------------------------------------

        final String userId =
            (data['userId'] ?? '').toString();

        if (userId == currentUser.uid) {
          continue;
        }

        loadedRequests.add({
          'id': document.id,
          ...data,
        });
      }

      // ----------------------------------------------------------
      // SORT BY CREATED DATE
      // ----------------------------------------------------------

      loadedRequests.sort((a, b) {
        final Timestamp? aTime =
            a['createdAt'] is Timestamp
                ? a['createdAt'] as Timestamp
                : null;

        final Timestamp? bTime =
            b['createdAt'] is Timestamp
                ? b['createdAt'] as Timestamp
                : null;

        if (aTime == null && bTime == null) {
          return 0;
        }

        if (aTime == null) {
          return 1;
        }

        if (bTime == null) {
          return -1;
        }

        return bTime.compareTo(aTime);
      });

      if (!mounted) return;

      setState(() {
        _requests = loadedRequests;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      debugPrint(
        'Learning requests error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Unable to load learning requests right now.';
      });
    }
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    await _loadLearningRequests();
  }

  // ============================================================
  // OPEN REQUEST
  // ============================================================

  void _openRequest(
    Map<String, dynamic> request,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return _RequestDetailsSheet(
          request: request,
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          const Color(0xFFF5F7FB),

      appBar: AppBar(
        backgroundColor:
            const Color(0xFFF5F7FB),

        elevation: 0,

        foregroundColor:
            const Color(0xFF182B49),

        title: const Text(
          'Learning Requests',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),

        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _refresh,

        color:
            const Color(0xFF1769E0),

        child: _buildBody(),
      ),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    // ----------------------------------------------------------
    // LOADING
    // ----------------------------------------------------------

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF1769E0),
        ),
      );
    }

    // ----------------------------------------------------------
    // ERROR
    // ----------------------------------------------------------

    if (_errorMessage != null) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),

        children: [
          const SizedBox(height: 150),

          const Icon(
            Icons.error_outline_rounded,
            size: 55,
            color: Color(0xFF9AA3B2),
          ),

          const SizedBox(height: 16),

          Text(
            _errorMessage!,
            textAlign: TextAlign.center,

            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF7A8494),
            ),
          ),

          const SizedBox(height: 15),

          Center(
            child: TextButton(
              onPressed: _refresh,
              child: const Text(
                'Try Again',
              ),
            ),
          ),
        ],
      );
    }

    // ----------------------------------------------------------
    // NO REQUESTS
    // ----------------------------------------------------------

    if (_requests.isEmpty) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),

        padding:
            const EdgeInsets.all(20),

        children: [
          const SizedBox(height: 80),

          Center(
            child: Container(
              width: 90,
              height: 90,

              decoration:
                  BoxDecoration(
                color:
                    const Color(0xFFEAF2FF),

                borderRadius:
                    BorderRadius.circular(25),
              ),

              child: const Icon(
                Icons.inbox_outlined,
                size: 42,
                color:
                    Color(0xFF1769E0),
              ),
            ),
          ),

          const SizedBox(height: 22),

          const Center(
            child: Text(
              'No learning requests',
              textAlign:
                  TextAlign.center,

              style: TextStyle(
                fontSize: 21,
                fontWeight:
                    FontWeight.w700,
                color:
                    Color(0xFF182230),
              ),
            ),
          ),

          const SizedBox(height: 8),

          const Center(
            child: Text(
              'There are no open requests from other users right now.',
              textAlign:
                  TextAlign.center,

              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color:
                    Color(0xFF7A8494),
              ),
            ),
          ),

          const SizedBox(height: 15),

          const Center(
            child: Text(
              'Check back later to find someone who needs your skills.',
              textAlign:
                  TextAlign.center,

              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color:
                    Color(0xFF9AA3B2),
              ),
            ),
          ),
        ],
      );
    }

    // ----------------------------------------------------------
    // REQUEST LIST
    // ----------------------------------------------------------

    return ListView(
      physics:
          const AlwaysScrollableScrollPhysics(),

      padding:
          const EdgeInsets.fromLTRB(
        14,
        10,
        14,
        30,
      ),

      children: [
        const Padding(
          padding:
              EdgeInsets.symmetric(
            horizontal: 2,
          ),

          child: Text(
            'People looking to learn',
            style: TextStyle(
              fontSize: 21,
              fontWeight:
                  FontWeight.w700,
              color:
                  Color(0xFF182230),
            ),
          ),
        ),

        const SizedBox(height: 5),

        const Padding(
          padding:
              EdgeInsets.symmetric(
            horizontal: 2,
          ),

          child: Text(
            'Find someone who needs a skill you can teach.',
            style: TextStyle(
              fontSize: 13,
              color:
                  Color(0xFF7A8494),
            ),
          ),
        ),

        const SizedBox(height: 20),

        ..._requests.map(
          (request) {
            return _LearningRequestCard(
              request: request,
              onTap: () {
                _openRequest(request);
              },
            );
          },
        ),
      ],
    );
  }
}

// ============================================================================
// LEARNING REQUEST CARD
// ============================================================================

class _LearningRequestCard
    extends StatelessWidget {
  final Map<String, dynamic> request;

  final VoidCallback onTap;

  const _LearningRequestCard({
    required this.request,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String userName =
        (request['userName'] ??
                'Skill Exchange User')
            .toString();

    final String skill =
        (request['skill'] ?? 'Unknown skill')
            .toString();

    final String message =
        (request['message'] ?? '')
            .toString();

    final String initial =
        userName.isNotEmpty
            ? userName[0].toUpperCase()
            : '?';

    return Container(
      margin:
          const EdgeInsets.only(
        bottom: 12,
      ),

      decoration:
          BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(18),

        boxShadow: [
          BoxShadow(
            color:
                Colors.black.withOpacity(
              0.035,
            ),

            blurRadius: 12,

            offset:
                const Offset(0, 4),
          ),
        ],
      ),

      child: Material(
        color: Colors.transparent,

        borderRadius:
            BorderRadius.circular(18),

        child: InkWell(
          borderRadius:
              BorderRadius.circular(18),

          onTap: onTap,

          child: Padding(
            padding:
                const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                // ======================================================
                // USER
                // ======================================================

                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,

                      backgroundColor:
                          const Color(
                        0xFFE5F0FF,
                      ),

                      child: Text(
                        initial,

                        style:
                            const TextStyle(
                          fontSize: 19,
                          fontWeight:
                              FontWeight.w700,
                          color:
                              Color(
                            0xFF1769E0,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      width: 12,
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment
                                .start,

                        children: [
                          Text(
                            userName,

                            maxLines: 1,

                            overflow:
                                TextOverflow
                                    .ellipsis,

                            style:
                                const TextStyle(
                              fontSize: 15,
                              fontWeight:
                                  FontWeight
                                      .w700,
                              color:
                                  Color(
                                0xFF182230,
                              ),
                            ),
                          ),

                          const SizedBox(
                            height: 3,
                          ),

                          const Text(
                            'Wants to learn',
                            style:
                                TextStyle(
                              fontSize: 12,
                              color:
                                  Color(
                                0xFF7A8494,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Icon(
                      Icons.chevron_right_rounded,
                      color:
                          Color(0xFF9AA3B2),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 14,
                ),

                // ======================================================
                // SKILL
                // ======================================================

                Container(
                  padding:
                      const EdgeInsets
                          .symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),

                  decoration:
                      BoxDecoration(
                    color:
                        const Color(
                      0xFFEAF2FF,
                    ),

                    borderRadius:
                        BorderRadius.circular(
                      20,
                    ),
                  ),

                  child: Text(
                    skill,

                    style:
                        const TextStyle(
                      fontSize: 12,
                      fontWeight:
                          FontWeight.w600,
                      color:
                          Color(
                        0xFF1769E0,
                      ),
                    ),
                  ),
                ),

                // ======================================================
                // MESSAGE
                // ======================================================

                if (message
                    .trim()
                    .isNotEmpty) ...[
                  const SizedBox(
                    height: 13,
                  ),

                  Text(
                    message,

                    maxLines: 3,

                    overflow:
                        TextOverflow.ellipsis,

                    style:
                        const TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color:
                          Color(
                        0xFF596579,
                      ),
                    ),
                  ),
                ],

                const SizedBox(
                  height: 14,
                ),

                // ======================================================
                // ACTION
                // ======================================================

                SizedBox(
                  width:
                      double.infinity,

                  height: 42,

                  child:
                      OutlinedButton(
                    onPressed: onTap,

                    style:
                        OutlinedButton
                            .styleFrom(
                      foregroundColor:
                          const Color(
                        0xFF1769E0,
                      ),

                      side:
                          const BorderSide(
                        color:
                            Color(
                          0xFF1769E0,
                        ),
                      ),

                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius
                                .circular(
                          12,
                        ),
                      ),
                    ),

                    child:
                        const Text(
                      'View Request',
                      style:
                          TextStyle(
                        fontWeight:
                            FontWeight
                                .w600,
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
// REQUEST DETAILS SHEET
// ============================================================================

class _RequestDetailsSheet
    extends StatelessWidget {
  final Map<String, dynamic> request;

  const _RequestDetailsSheet({
    required this.request,
  });

  @override
  Widget build(BuildContext context) {
    final String userName =
        (request['userName'] ??
                'Skill Exchange User')
            .toString();

    final String skill =
        (request['skill'] ??
                'Unknown skill')
            .toString();

    final String message =
        (request['message'] ?? '')
            .toString();

    final String initial =
        userName.isNotEmpty
            ? userName[0].toUpperCase()
            : '?';

    return Container(
      decoration:
          const BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),

      padding:
          const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        30,
      ),

      child: SafeArea(
        top: false,

        child: Column(
          mainAxisSize:
              MainAxisSize.min,

          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            // ==========================================================
            // HANDLE
            // ==========================================================

            Center(
              child: Container(
                width: 42,
                height: 4,

                decoration:
                    BoxDecoration(
                  color:
                      const Color(
                    0xFFD5DCE8,
                  ),

                  borderRadius:
                      BorderRadius.circular(
                    10,
                  ),
                ),
              ),
            ),

            const SizedBox(
              height: 22,
            ),

            // ==========================================================
            // TITLE
            // ==========================================================

            const Text(
              'Learning Request',
              style: TextStyle(
                fontSize: 21,
                fontWeight:
                    FontWeight.w700,
                color:
                    Color(0xFF182230),
              ),
            ),

            const SizedBox(
              height: 20,
            ),

            // ==========================================================
            // USER
            // ==========================================================

            Row(
              children: [
                CircleAvatar(
                  radius: 27,

                  backgroundColor:
                      const Color(
                    0xFFE5F0FF,
                  ),

                  child: Text(
                    initial,

                    style:
                        const TextStyle(
                      fontSize: 21,
                      fontWeight:
                          FontWeight.w700,
                      color:
                          Color(
                        0xFF1769E0,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  width: 12,
                ),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment
                            .start,

                    children: [
                      Text(
                        userName,

                        style:
                            const TextStyle(
                          fontSize: 16,
                          fontWeight:
                              FontWeight
                                  .w700,
                          color:
                              Color(
                            0xFF182230,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 3,
                      ),

                      const Text(
                        'Looking for someone to teach',
                        style:
                            TextStyle(
                          fontSize: 12,
                          color:
                              Color(
                            0xFF7A8494,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 20,
            ),

            // ==========================================================
            // SKILL
            // ==========================================================

            const Text(
              'Skill',
              style: TextStyle(
                fontSize: 12,
                fontWeight:
                    FontWeight.w600,
                color:
                    Color(0xFF7A8494),
              ),
            ),

            const SizedBox(
              height: 8,
            ),

            Container(
              width:
                  double.infinity,

              padding:
                  const EdgeInsets
                      .symmetric(
                horizontal: 14,
                vertical: 13,
              ),

              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xFFEAF2FF,
                ),

                borderRadius:
                    BorderRadius.circular(
                  14,
                ),
              ),

              child: Text(
                skill,

                style:
                    const TextStyle(
                  fontSize: 14,
                  fontWeight:
                      FontWeight.w700,
                  color:
                      Color(0xFF1769E0),
                ),
              ),
            ),

            // ==========================================================
            // MESSAGE
            // ==========================================================

            if (message
                .trim()
                .isNotEmpty) ...[
              const SizedBox(
                height: 20,
              ),

              const Text(
                'Message',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      FontWeight.w600,
                  color:
                      Color(0xFF7A8494),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              Container(
                width:
                    double.infinity,

                padding:
                    const EdgeInsets
                        .all(14),

                decoration:
                    BoxDecoration(
                  color:
                      const Color(
                    0xFFF5F7FB,
                  ),

                  borderRadius:
                      BorderRadius.circular(
                    14,
                  ),
                ),

                child: Text(
                  message,

                  style:
                      const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color:
                        Color(
                      0xFF596579,
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(
              height: 24,
            ),

            // ==========================================================
            // NEXT STEP PLACEHOLDER
            // ==========================================================

            SizedBox(
              width:
                  double.infinity,

              height: 50,

              child:
                  ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(
                    context,
                  );

                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'The response feature is coming next.',
                      ),
                    ),
                  );
                },

                icon: const Icon(
                  Icons.school_outlined,
                ),

                label: const Text(
                  'I Can Teach This',
                  style:
                      TextStyle(
                    fontSize: 14,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),

                style:
                    ElevatedButton.styleFrom(
                  backgroundColor:
                      const Color(
                    0xFF1769E0,
                  ),

                  foregroundColor:
                      Colors.white,

                  elevation: 0,

                  shape:
                      RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(
                      14,
                    ),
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