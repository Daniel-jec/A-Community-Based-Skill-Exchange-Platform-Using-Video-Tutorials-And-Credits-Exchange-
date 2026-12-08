import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class MyVideosScreen extends StatelessWidget {
  const MyVideosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('Please log in to view your contributions.'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        title: const Text(
          'My Contributions',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('videoUploads')
            .where('userId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF1976D2),
              ),
            );
          }

          if (snapshot.hasError) {
            return _MessageState(
              icon: Icons.error_outline_rounded,
              title: 'Something went wrong',
              subtitle: 'Could not load your contributions.',
            );
          }

          final documents = snapshot.data?.docs ?? [];

          if (documents.isEmpty) {
            return _MessageState(
              icon: Icons.video_library_outlined,
              title: 'No contributions yet',
              subtitle:
                  'Upload a skill video and start earning credits.',
            );
          }

          final videos = documents.toList();

          videos.sort((a, b) {
            final aTime = _timestampValue(a.data()['createdAt']);
            final bTime = _timestampValue(b.data()['createdAt']);

            return bTime.compareTo(aTime);
          });

          return RefreshIndicator(
            color: const Color(0xFF1976D2),
            onRefresh: () async {
              await Future.delayed(
                const Duration(milliseconds: 400),
              );
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                16,
                18,
                16,
                30,
              ),
              itemCount: videos.length,
              itemBuilder: (context, index) {
                final data = videos[index].data();

                return _MyVideoCard(
                  videoId: videos[index].id,
                  data: data,
                );
              },
            ),
          );
        },
      ),
    );
  }

  static DateTime _timestampValue(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}

// ============================================================
// VIDEO CARD
// ============================================================

class _MyVideoCard extends StatelessWidget {
  final String videoId;
  final Map<String, dynamic> data;

  const _MyVideoCard({
    required this.videoId,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final title = _stringValue(
      data['title'],
      fallback: 'Untitled Skill Video',
    );

    final description = _stringValue(
      data['description'],
      fallback: '',
    );

    final status = _stringValue(
      data['status'],
      fallback: 'processing',
    ).toLowerCase();

    final skill = _stringValue(
      data['detectedSkill'],
      fallback: 'Skill not detected yet',
    );

    final category = _stringValue(
      data['detectedCategory'],
      fallback: 'Other',
    );

    final confidence = _doubleValue(
      data['aiConfidence'],
    );

    final progress = _doubleValue(
      data['progress'],
    );

    final isApproved = status == 'approved';

    final isRejected = status == 'rejected';

    final isProcessing =
        status == 'processing' ||
        status == 'analyzing' ||
        status == 'uploading';

    final isReview = status == 'review';

    final isError = status == 'error';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --------------------------------------------------
            // TITLE + STATUS
            // --------------------------------------------------

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF172B4D),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _StatusBadge(
                  status: status,
                ),
              ],
            ),

            const SizedBox(height: 10),

            // --------------------------------------------------
            // CATEGORY / SKILL
            // --------------------------------------------------

            if (skill.isNotEmpty)
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 17,
                    color: Color(0xFF1976D2),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      skill,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 7),

            Row(
              children: [
                const Icon(
                  Icons.category_outlined,
                  size: 17,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 7),
                Text(
                  category,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),

            // --------------------------------------------------
            // DESCRIPTION
            // --------------------------------------------------

            if (description.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Color(0xFF64748B),
                ),
              ),
            ],

            const SizedBox(height: 15),

            // --------------------------------------------------
            // PROCESSING
            // --------------------------------------------------

            if (isProcessing) ...[
              _ProcessingSection(
                progress: progress,
                status: status,
              ),
            ]

            // --------------------------------------------------
            // APPROVED
            // --------------------------------------------------

            else if (isApproved) ...[
              _ApprovedSection(
                confidence: confidence,
              ),

              const SizedBox(height: 14),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    final fileName = _stringValue(
                      data['storedFileName'],
                      fallback: '',
                    );

                    final userId = _stringValue(
                      data['userId'],
                      fallback: '',
                    );

                    if (fileName.isEmpty || userId.isEmpty) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Video file is not available.',
                          ),
                        ),
                      );

                      return;
                    }

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MyVideoPlayerScreen(
                          title: title,
                          userId: userId,
                          fileName: fileName,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.play_arrow_rounded,
                  ),
                  label: const Text(
                    'Watch My Video',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1976D2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ]

            // --------------------------------------------------
            // REJECTED
            // --------------------------------------------------

            else if (isRejected) ...[
              _RejectedSection(
                data: data,
              ),
            ]

            // --------------------------------------------------
            // REVIEW
            // --------------------------------------------------

            else if (isReview) ...[
              _ReviewSection(),
            ]

            // --------------------------------------------------
            // ERROR
            // --------------------------------------------------

            else if (isError) ...[
              _ErrorSection(
                data: data,
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _stringValue(
    dynamic value, {
    String fallback = '',
  }) {
    if (value == null) {
      return fallback;
    }

    final result = value.toString().trim();

    if (result.isEmpty) {
      return fallback;
    }

    return result;
  }

  static double _doubleValue(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0.0;
  }
}

// ============================================================
// STATUS BADGE
// ============================================================

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final config = _statusConfig(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: config.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            config.icon,
            size: 14,
            color: config.foreground,
          ),
          const SizedBox(width: 5),
          Text(
            config.label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: config.foreground,
            ),
          ),
        ],
      ),
    );
  }

  static _StatusConfig _statusConfig(String status) {
    switch (status) {
      case 'approved':
        return _StatusConfig(
          label: 'APPROVED',
          foreground: const Color(0xFF15803D),
          background: const Color(0xFFDCFCE7),
          icon: Icons.check_circle_rounded,
        );

      case 'rejected':
        return _StatusConfig(
          label: 'REJECTED',
          foreground: const Color(0xFFB91C1C),
          background: const Color(0xFFFEE2E2),
          icon: Icons.cancel_rounded,
        );

      case 'analyzing':
        return _StatusConfig(
          label: 'ANALYZING',
          foreground: const Color(0xFF0369A1),
          background: const Color(0xFFE0F2FE),
          icon: Icons.psychology_rounded,
        );

      case 'processing':
      case 'uploading':
        return _StatusConfig(
          label: 'PROCESSING',
          foreground: const Color(0xFFB45309),
          background: const Color(0xFFFEF3C7),
          icon: Icons.hourglass_top_rounded,
        );

      case 'review':
        return _StatusConfig(
          label: 'REVIEW',
          foreground: const Color(0xFF6D28D9),
          background: const Color(0xFFEDE9FE),
          icon: Icons.rate_review_rounded,
        );

      case 'error':
        return _StatusConfig(
          label: 'ERROR',
          foreground: const Color(0xFF991B1B),
          background: const Color(0xFFFEE2E2),
          icon: Icons.error_rounded,
        );

      default:
        return _StatusConfig(
          label: status.toUpperCase(),
          foreground: const Color(0xFF475569),
          background: const Color(0xFFE2E8F0),
          icon: Icons.info_outline_rounded,
        );
    }
  }
}

class _StatusConfig {
  final String label;
  final Color foreground;
  final Color background;
  final IconData icon;

  const _StatusConfig({
    required this.label,
    required this.foreground,
    required this.background,
    required this.icon,
  });
}

// ============================================================
// PROCESSING SECTION
// ============================================================

class _ProcessingSection extends StatelessWidget {
  final double progress;
  final String status;

  const _ProcessingSection({
    required this.progress,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final safeProgress =
        progress.clamp(0.0, 100.0);

    final progressValue =
        safeProgress / 100.0;

    final message = status == 'analyzing'
        ? 'AI is analyzing your skill video...'
        : 'Your video is being processed...';

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFDE68A),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius:
                BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progressValue,
              minHeight: 7,
              backgroundColor:
                  const Color(0xFFFDE68A),
              valueColor:
                  const AlwaysStoppedAnimation(
                Color(0xFFF59E0B),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${safeProgress.round()}% complete',
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF92400E),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// APPROVED SECTION
// ============================================================

class _ApprovedSection extends StatelessWidget {
  final double confidence;

  const _ApprovedSection({
    required this.confidence,
  });

  @override
  Widget build(BuildContext context) {
    final percentage =
        (confidence * 100).round();

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFBBF7D0),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.verified_rounded,
            color: Color(0xFF16A34A),
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                const Text(
                  'Skill contribution approved',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF166534),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  confidence > 0
                      ? 'AI confidence: $percentage%'
                      : 'AI validation completed successfully.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF15803D),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            '+10',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: Color(0xFF16A34A),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// REJECTED SECTION
// ============================================================

class _RejectedSection extends StatelessWidget {
  final Map<String, dynamic> data;

  const _RejectedSection({
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final reason =
        data['rejectionReason']?.toString().trim();

    final duplicate =
        data['duplicateContent'] == true;

    String message;

    if (duplicate) {
      message =
          'This exact video has already been contributed to Skill Exchange.';
    } else if (reason != null && reason.isNotEmpty) {
      message = reason;
    } else {
      message =
          'The video did not meet the requirements for a Skill Exchange contribution.';
    }

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFECACA),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFFDC2626),
            size: 23,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                const Text(
                  'No credits awarded',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF991B1B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: Color(0xFFB91C1C),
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

// ============================================================
// REVIEW SECTION
// ============================================================

class _ReviewSection extends StatelessWidget {
  const _ReviewSection();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFDDD6FE),
        ),
      ),
      child: const Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.rate_review_rounded,
            color: Color(0xFF7C3AED),
            size: 23,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'This contribution requires further review before credits can be awarded.',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF6D28D9),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ERROR SECTION
// ============================================================

class _ErrorSection extends StatelessWidget {
  final Map<String, dynamic> data;

  const _ErrorSection({
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final errorMessage =
        data['errorMessage']?.toString().trim();

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFDC2626),
            size: 23,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              errorMessage != null &&
                      errorMessage.isNotEmpty
                  ? errorMessage
                  : 'Something went wrong while processing this video.',
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF991B1B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// EMPTY / MESSAGE STATE
// ============================================================

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _MessageState({
    required this.icon,
    required this.title,
    required this.subtitle,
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
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFE3F2FD),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 42,
                color: const Color(0xFF1976D2),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF172B4D),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// VIDEO PLAYER
// ============================================================

class MyVideoPlayerScreen extends StatefulWidget {
  final String title;
  final String userId;
  final String fileName;

  const MyVideoPlayerScreen({
    super.key,
    required this.title,
    required this.userId,
    required this.fileName,
  });

  @override
  State<MyVideoPlayerScreen> createState() =>
      _MyVideoPlayerScreenState();
}

class _MyVideoPlayerScreenState
    extends State<MyVideoPlayerScreen> {
  static const String _backendUrl =
      'http://10.0.2.2:8000';

  late final VideoPlayerController
      _controller;

  bool _initialized = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    final encodedUserId =
        Uri.encodeComponent(widget.userId);

    final encodedFileName =
        Uri.encodeComponent(widget.fileName);

    final videoUrl =
        '$_backendUrl/videos/'
        '$encodedUserId/'
        '$encodedFileName';

    _controller =
        VideoPlayerController.networkUrl(
      Uri.parse(videoUrl),
    );

    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();

      await _controller.setLooping(true);

      await _controller.play();

      if (!mounted) return;

      setState(() {
        _initialized = true;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Unable to play this video.';
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Center(
        child: _error != null
            ? Text(
                _error!,
                style: const TextStyle(
                  color: Colors.white,
                ),
              )
            : !_initialized
                ? const CircularProgressIndicator(
                    color: Colors.white,
                  )
                : Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      AspectRatio(
                        aspectRatio:
                            _controller.value.aspectRatio,
                        child: VideoPlayer(
                          _controller,
                        ),
                      ),
                      const SizedBox(height: 20),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            if (_controller
                                .value
                                .isPlaying) {
                              _controller.pause();
                            } else {
                              _controller.play();
                            }
                          });
                        },
                        iconSize: 48,
                        color: Colors.white,
                        icon: Icon(
                          _controller.value.isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_filled,
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}