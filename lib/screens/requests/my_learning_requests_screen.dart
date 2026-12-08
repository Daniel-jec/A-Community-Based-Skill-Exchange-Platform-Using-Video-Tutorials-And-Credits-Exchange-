import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class MyLearningRequestsScreen extends StatefulWidget {
  const MyLearningRequestsScreen({
    super.key,
  });

  @override
  State<MyLearningRequestsScreen> createState() =>
      _MyLearningRequestsScreenState();
}

class _MyLearningRequestsScreenState
    extends State<MyLearningRequestsScreen> {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  bool _isLoading = true;
  String? _errorMessage;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _requests =
      [];

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  // ============================================================
  // LOAD REQUESTS
  // ============================================================

  Future<void> _loadRequests() async {
    final user = _auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Please sign in to view your learning requests.';
      });

      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final snapshot = await _firestore
          .collection('learningRequests')
          .where(
            'userId',
            isEqualTo: user.uid,
          )
          .get();

      final requests = List<
          QueryDocumentSnapshot<Map<String, dynamic>>>.from(
        snapshot.docs,
      );

      // --------------------------------------------------------
      // SORT LOCALLY
      //
      // This avoids requiring a Firestore composite index.
      // --------------------------------------------------------

      requests.sort((a, b) {
        final aTimestamp =
            a.data()['createdAt'] as Timestamp?;

        final bTimestamp =
            b.data()['createdAt'] as Timestamp?;

        if (aTimestamp == null &&
            bTimestamp == null) {
          return 0;
        }

        if (aTimestamp == null) {
          return 1;
        }

        if (bTimestamp == null) {
          return -1;
        }

        return bTimestamp.compareTo(
          aTimestamp,
        );
      });

      if (!mounted) return;

      setState(() {
        _requests = requests;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      debugPrint(
        'Load learning requests error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Unable to load your learning requests.';
      });
    }
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> _refresh() async {
    await _loadRequests();
  }

  // ============================================================
  // CLOSE REQUEST
  // ============================================================

  Future<void> _closeRequest(
    String requestId,
  ) async {
    try {
      await _firestore
          .collection('learningRequests')
          .doc(requestId)
          .update({
        'status': 'closed',
        'closedAt':
            FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Learning request closed.',
          ),
        ),
      );

      await _loadRequests();
    } catch (e) {
      debugPrint(
        'Close learning request error: $e',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to close the request.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // CONFIRM CLOSE
  // ============================================================

  Future<void> _confirmCloseRequest(
    String requestId,
    String skill,
  ) async {
    final shouldClose =
        await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(22),
          ),

          title: const Text(
            'Close Request?',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Color(0xFF182230),
            ),
          ),

          content: Text(
            'Are you sure you want to close your request for $skill?',
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Color(0xFF7A8494),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF7A8494),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              style:
                  ElevatedButton.styleFrom(
                backgroundColor:
                    const Color(0xFFE53935),
                foregroundColor:
                    Colors.white,
                elevation: 0,
                shape:
                    RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Close Request',
                style: TextStyle(
                  fontWeight:
                      FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldClose == true) {
      await _closeRequest(requestId);
    }
  }

  // ============================================================
  // FORMAT DATE
  // ============================================================

  String _formatDate(
    Timestamp? timestamp,
  ) {
    if (timestamp == null) {
      return 'Recently created';
    }

    final date = timestamp.toDate();

    final now = DateTime.now();

    final difference =
        now.difference(date);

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
          'My Learning Requests',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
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

          Padding(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 30,
            ),
            child: Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF7A8494),
              ),
            ),
          ),

          const SizedBox(height: 16),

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
    // EMPTY
    // ----------------------------------------------------------

    if (_requests.isEmpty) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),

        padding:
            const EdgeInsets.all(20),

        children: [
          const SizedBox(height: 90),

          Center(
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color:
                    const Color(0xFFEAF2FF),
                borderRadius:
                    BorderRadius.circular(25),
              ),
              child: const Icon(
                Icons.assignment_outlined,
                color:
                    Color(0xFF1769E0),
                size: 42,
              ),
            ),
          ),

          const SizedBox(height: 20),

          const Center(
            child: Text(
              'No learning requests yet',
              textAlign: TextAlign.center,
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
              'When you cannot find someone to teach a skill, you can create a learning request and let the community know what you are looking for.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color:
                    Color(0xFF7A8494),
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
        12,
        14,
        30,
      ),

      children: [
        Text(
          '${_requests.length} '
          '${_requests.length == 1 ? 'request' : 'requests'}',
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF7A8494),
          ),
        ),

        const SizedBox(height: 16),

        ..._requests.map(
          (document) {
            final data =
                document.data();

            return _LearningRequestCard(
              requestId:
                  document.id,

              skill:
                  (data['skill'] ?? '')
                      .toString(),

              message:
                  (data['message'] ?? '')
                      .toString(),

              status:
                  (data['status'] ?? 'open')
                      .toString(),

              createdAt:
                  data['createdAt']
                      as Timestamp?,

              formatDate:
                  _formatDate,

              onClose:
                  () {
                _confirmCloseRequest(
                  document.id,
                  (data['skill'] ?? '')
                      .toString(),
                );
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
  final String requestId;
  final String skill;
  final String message;
  final String status;
  final Timestamp? createdAt;
  final String Function(Timestamp?) formatDate;
  final VoidCallback onClose;

  const _LearningRequestCard({
    required this.requestId,
    required this.skill,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.formatDate,
    required this.onClose,
  });

  // ============================================================
  // STATUS COLOR
  // ============================================================

  Color get statusColor {
    switch (status.toLowerCase()) {
      case 'accepted':
        return const Color(0xFF2E7D32);

      case 'closed':
        return const Color(0xFF7A8494);

      case 'open':
      default:
        return const Color(0xFF1769E0);
    }
  }

  // ============================================================
  // STATUS BACKGROUND
  // ============================================================

  Color get statusBackgroundColor {
    switch (status.toLowerCase()) {
      case 'accepted':
        return const Color(0xFFE8F5E9);

      case 'closed':
        return const Color(0xFFF0F2F5);

      case 'open':
      default:
        return const Color(0xFFEAF2FF);
    }
  }

  // ============================================================
  // STATUS TEXT
  // ============================================================

  String get statusText {
    switch (status.toLowerCase()) {
      case 'accepted':
        return 'Accepted';

      case 'closed':
        return 'Closed';

      case 'open':
      default:
        return 'Open';
    }
  }

  // ============================================================
  // STATUS ICON
  // ============================================================

  IconData get statusIcon {
    switch (status.toLowerCase()) {
      case 'accepted':
        return Icons.check_circle_outline_rounded;

      case 'closed':
        return Icons.cancel_outlined;

      case 'open':
      default:
        return Icons.schedule_rounded;
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      margin:
          const EdgeInsets.only(
        bottom: 14,
      ),

      padding:
          const EdgeInsets.all(17),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(19),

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

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          // ========================================================
          // TOP ROW
          // ========================================================

          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Container(
                width: 46,
                height: 46,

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

                child: const Icon(
                  Icons.school_outlined,
                  color:
                      Color(0xFF1769E0),
                  size: 24,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      skill.isNotEmpty
                          ? skill
                          : 'Unknown Skill',

                      maxLines: 2,

                      overflow:
                          TextOverflow.ellipsis,

                      style:
                          const TextStyle(
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w700,
                        color:
                            Color(0xFF182230),
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      formatDate(
                        createdAt,
                      ),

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

              const SizedBox(width: 8),

              // ----------------------------------------------------
              // STATUS
              // ----------------------------------------------------

              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),

                decoration:
                    BoxDecoration(
                  color:
                      statusBackgroundColor,

                  borderRadius:
                      BorderRadius.circular(
                    12,
                  ),
                ),

                child: Row(
                  mainAxisSize:
                      MainAxisSize.min,

                  children: [
                    Icon(
                      statusIcon,
                      size: 14,
                      color:
                          statusColor,
                    ),

                    const SizedBox(
                      width: 4,
                    ),

                    Text(
                      statusText,

                      style:
                          TextStyle(
                        fontSize: 10,
                        fontWeight:
                            FontWeight.w700,
                        color:
                            statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ========================================================
          // MESSAGE
          // ========================================================

          if (message.trim().isNotEmpty) ...[
            const SizedBox(height: 15),

            Container(
              width: double.infinity,

              padding:
                  const EdgeInsets.all(13),

              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xFFF5F7FB,
                ),

                borderRadius:
                    BorderRadius.circular(
                  13,
                ),
              ),

              child: Text(
                message,

                style:
                    const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color:
                      Color(0xFF687386),
                ),
              ),
            ),
          ],

          const SizedBox(height: 15),

          const Divider(
            height: 1,
            color: Color(0xFFEDF0F4),
          ),

          const SizedBox(height: 10),

          // ========================================================
          // BOTTOM ACTION
          // ========================================================

          if (status.toLowerCase() ==
              'open')
            SizedBox(
              width: double.infinity,
              height: 42,

              child: OutlinedButton.icon(
                onPressed: onClose,

                icon: const Icon(
                  Icons.close_rounded,
                  size: 17,
                ),

                label: const Text(
                  'Close Request',
                ),

                style:
                    OutlinedButton.styleFrom(
                  foregroundColor:
                      const Color(
                    0xFFE53935,
                  ),

                  side:
                      const BorderSide(
                    color:
                        Color(0xFFE2A0A0),
                  ),

                  shape:
                      RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(
                      12,
                    ),
                  ),
                ),
              ),
            )
          else if (status.toLowerCase() ==
              'accepted')
            Container(
              width: double.infinity,

              padding:
                  const EdgeInsets.symmetric(
                vertical: 11,
              ),

              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xFFE8F5E9,
                ),

                borderRadius:
                    BorderRadius.circular(
                  12,
                ),
              ),

              child: const Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,

                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color:
                        Color(0xFF2E7D32),
                  ),

                  SizedBox(width: 7),

                  Text(
                    'Someone accepted your request',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          FontWeight.w600,
                      color:
                          Color(0xFF2E7D32),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              width: double.infinity,

              padding:
                  const EdgeInsets.symmetric(
                vertical: 11,
              ),

              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xFFF0F2F5,
                ),

                borderRadius:
                    BorderRadius.circular(
                  12,
                ),
              ),

              child: const Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,

                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 17,
                    color:
                        Color(0xFF7A8494),
                  ),

                  SizedBox(width: 7),

                  Text(
                    'This request is closed',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          FontWeight.w600,
                      color:
                          Color(0xFF7A8494),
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