import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

class MarketplaceScreen extends StatelessWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),

      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: const Color(0xFF182230),
        title: const Text(
          "Skill Exchange",
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('videoUploads')
            .where(
              'status',
              isEqualTo: 'approved',
            )
            .snapshots(),

        builder: (context, snapshot) {
          if (snapshot.hasError) {
            debugPrint(
              "==================================================",
            );
            debugPrint(
              "MARKETPLACE FIRESTORE ERROR",
            );
            debugPrint(
              snapshot.error.toString(),
            );
            debugPrint(
              "==================================================",
            );

            return const _ErrorState(
              message: "Unable to load skill videos.",
            );
          }

          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF1769E0),
              ),
            );
          }

          final documents = snapshot.data?.docs ?? [];

          if (documents.isEmpty) {
            return const _EmptyMarketplaceState();
          }

          return RefreshIndicator(
            color: const Color(0xFF1769E0),

            onRefresh: () async {
              await Future<void>.delayed(
                const Duration(milliseconds: 400),
              );
            },

            child: ListView.builder(
              physics:
                  const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.fromLTRB(
                14,
                12,
                14,
                28,
              ),

              itemCount: documents.length,

              itemBuilder: (context, index) {
                final document = documents[index];

                final data = document.data();

                return _MarketplaceVideoCard(
                  videoId: document.id,
                  data: data,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// ============================================================================
// MARKETPLACE VIDEO CARD
// ============================================================================

class _MarketplaceVideoCard extends StatefulWidget {
  final String videoId;
  final Map<String, dynamic> data;

  const _MarketplaceVideoCard({
    required this.videoId,
    required this.data,
  });

  @override
  State<_MarketplaceVideoCard> createState() =>
      _MarketplaceVideoCardState();
}

class _MarketplaceVideoCardState
    extends State<_MarketplaceVideoCard> {
  static const String _backendUrl =
      "http://10.0.2.2:8000";

  bool _purchasing = false;

  String _stringValue(
    dynamic value,
    String fallback,
  ) {
    if (value == null) return fallback;

    final result = value.toString().trim();

    return result.isEmpty
        ? fallback
        : result;
  }

  String get _currentUserId =>
      FirebaseAuth.instance.currentUser?.uid ?? '';

  String get _creatorUserId =>
      _stringValue(
        widget.data['userId'],
        '',
      );

  bool get _isOwnVideo =>
      _currentUserId.isNotEmpty &&
      _currentUserId == _creatorUserId;

  String get _purchaseDocumentId =>
      '${_currentUserId}_${widget.videoId}';

  Future<bool> _isPurchased() async {
    if (_currentUserId.isEmpty ||
        _isOwnVideo) {
      return _isOwnVideo;
    }

    final document =
        await FirebaseFirestore.instance
            .collection('videoPurchases')
            .doc(_purchaseDocumentId)
            .get();

    return document.exists;
  }

  Future<void> _handleOpenVideo() async {
    final title = _stringValue(
      widget.data['title'],
      'Untitled Skill',
    );

    final storedFileName =
        _stringValue(
      widget.data['storedFileName'],
      _stringValue(
        widget.data['fileName'],
        '',
      ),
    );

    if (_creatorUserId.isEmpty ||
        storedFileName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Video file information is unavailable.',
          ),
        ),
      );

      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MarketplaceVideoPlayerScreen(
          title: title,
          userId: _creatorUserId,
          fileName: storedFileName,
        ),
      ),
    );
  }

  Future<void> _purchaseVideo() async {
    if (_purchasing) return;

    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please log in to purchase videos.',
          ),
        ),
      );

      return;
    }

    if (_isOwnVideo) {
      await _handleOpenVideo();
      return;
    }

    final shouldPurchase =
        await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Unlock Skill Video',
          ),

          content: const Text(
            'Unlock this video for 5 credits?\n\n'
            'The creator will receive 5 credits.',
          ),

          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                dialogContext,
                false,
              ),

              child: const Text(
                'Cancel',
              ),
            ),

            FilledButton(
              onPressed: () =>
                  Navigator.pop(
                dialogContext,
                true,
              ),

              child: const Text(
                'Unlock for 5',
              ),
            ),
          ],
        );
      },
    );

    if (shouldPurchase != true ||
        !mounted) {
      return;
    }

    setState(() {
      _purchasing = true;
    });

    try {
      final request =
          http.MultipartRequest(
        'POST',
        Uri.parse(
          '$_backendUrl/purchase-video',
        ),
      );

      request.fields[
          'buyer_user_id'] = user.uid;

      request.fields[
          'video_id'] = widget.videoId;

      final streamedResponse =
          await request.send();

      final response =
          await http.Response.fromStream(
        streamedResponse,
      );

      Map<String, dynamic>
          responseData = {};

      if (response.body.isNotEmpty) {
        final decoded =
            jsonDecode(response.body);

        if (decoded
            is Map<String, dynamic>) {
          responseData = decoded;
        }
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        if (!mounted) return;

        final alreadyPurchased =
            responseData[
                    'alreadyPurchased'] ==
                true;

        ScaffoldMessenger.of(context)
            .showSnackBar(
          SnackBar(
            content: Text(
              alreadyPurchased
                  ? 'Video already unlocked.'
                  : 'Video unlocked for 5 credits.',
            ),
          ),
        );

        setState(() {});

        return;
      }

      String message =
          'Unable to unlock this video.';

      final detail =
          responseData['detail'];

      if (detail != null &&
          detail
              .toString()
              .trim()
              .isNotEmpty) {
        message = detail.toString();
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } catch (error) {
      debugPrint(
        'VIDEO PURCHASE ERROR: $error',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Could not connect to the video server.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _purchasing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String title = _stringValue(
      widget.data['title'],
      "Untitled Skill",
    );

    final String description =
        _stringValue(
      widget.data['description'],
      "",
    );

    final String category =
        _stringValue(
      widget.data['category'],
      "Other",
    );

    final String detectedSkill =
        _stringValue(
      widget.data['detectedSkill'],
      category,
    );

    return Container(
      margin: const EdgeInsets.only(
        bottom: 14,
      ),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(20),

        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withOpacity(0.035),

            blurRadius: 12,

            offset:
                const Offset(0, 4),
          ),
        ],
      ),

      child: Material(
        color: Colors.transparent,

        borderRadius:
            BorderRadius.circular(20),

        child: InkWell(
          borderRadius:
              BorderRadius.circular(20),

          onTap: () async {
            final purchased =
                await _isPurchased();

            if (purchased && mounted) {
              await _handleOpenVideo();
            }
          },

          child: Padding(
            padding:
                const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,

                      decoration:
                          BoxDecoration(
                        color:
                            const Color(
                          0xFFEAF2FF,
                        ),

                        borderRadius:
                            BorderRadius
                                .circular(
                          16,
                        ),
                      ),

                      child:
                          const Icon(
                        Icons
                            .play_circle_outline_rounded,

                        color:
                            Color(
                          0xFF1769E0,
                        ),

                        size: 31,
                      ),
                    ),

                    const SizedBox(
                      width: 13,
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment
                                .start,

                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow:
                                TextOverflow
                                    .ellipsis,

                            style:
                                const TextStyle(
                              fontSize: 17,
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
                            height: 5,
                          ),

                          Text(
                            "By $_creatorUserId",

                            maxLines: 1,

                            overflow:
                                TextOverflow
                                    .ellipsis,

                            style:
                                const TextStyle(
                              fontSize: 11,
                              color:
                                  Color(
                                0xFF8A93A3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Icon(
                      Icons
                          .chevron_right_rounded,

                      color:
                          Color(0xFF9AA3B2),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 14,
                ),

                Row(
                  children: [
                    _Tag(
                      icon: Icons
                          .auto_awesome_outlined,

                      text:
                          detectedSkill,
                    ),

                    const SizedBox(
                      width: 8,
                    ),

                    _Tag(
                      icon: Icons
                          .category_outlined,

                      text: category,
                    ),
                  ],
                ),

                if (description.isNotEmpty) ...[
                  const SizedBox(
                    height: 12,
                  ),

                  Text(
                    description,

                    maxLines: 2,

                    overflow:
                        TextOverflow.ellipsis,

                    style:
                        const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color:
                          Color(0xFF6F7785),
                    ),
                  ),
                ],

                const SizedBox(
                  height: 14,
                ),

                FutureBuilder<bool>(
                  future: _isPurchased(),

                  builder: (
                    context,
                    purchaseSnapshot,
                  ) {
                    final purchased =
                        purchaseSnapshot
                                .data ==
                            true;

                    final loadingPurchase =
                        purchaseSnapshot
                                .connectionState ==
                            ConnectionState
                                .waiting;

                    final label =
                        _isOwnVideo
                            ? 'Your Video'
                            : purchased
                                ? 'Watch Video'
                                : 'Unlock for 5 Credits';

                    final icon =
                        _isOwnVideo ||
                                purchased
                            ? Icons
                                .play_arrow_rounded
                            : Icons
                                .lock_open_rounded;

                    return GestureDetector(
                      onTap:
                          loadingPurchase
                              ? null
                              : (_isOwnVideo ||
                                      purchased)
                                  ? _handleOpenVideo
                                  : _purchaseVideo,

                      child: Container(
                        width:
                            double.infinity,

                        height: 45,

                        decoration:
                            BoxDecoration(
                          color:
                              const Color(
                            0xFFEAF2FF,
                          ),

                          borderRadius:
                              BorderRadius
                                  .circular(
                            14,
                          ),
                        ),

                        child: Center(
                          child: _purchasing
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,

                                  child:
                                      CircularProgressIndicator(
                                    strokeWidth:
                                        2.2,

                                    color:
                                        Color(
                                      0xFF1769E0,
                                    ),
                                  ),
                                )
                              : Row(
                                  mainAxisSize:
                                      MainAxisSize
                                          .min,

                                  children: [
                                    Icon(
                                      icon,

                                      color:
                                          const Color(
                                        0xFF1769E0,
                                      ),

                                      size: 21,
                                    ),

                                    const SizedBox(
                                      width: 6,
                                    ),

                                    Text(
                                      loadingPurchase
                                          ? 'Checking access...'
                                          : label,

                                      style:
                                          const TextStyle(
                                        color:
                                            Color(
                                          0xFF1769E0,
                                        ),

                                        fontSize:
                                            13,

                                        fontWeight:
                                            FontWeight
                                                .w700,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    );
                  },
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
// TAG
// ============================================================================

class _Tag extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Tag({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        padding:
            const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 7,
        ),

        decoration: BoxDecoration(
          color:
              const Color(0xFFF5F7FB),

          borderRadius:
              BorderRadius.circular(10),
        ),

        child: Row(
          mainAxisSize:
              MainAxisSize.min,

          children: [
            Icon(
              icon,
              size: 14,
              color:
                  const Color(0xFF1769E0),
            ),

            const SizedBox(
              width: 5,
            ),

            Flexible(
              child: Text(
                text,

                maxLines: 1,

                overflow:
                    TextOverflow.ellipsis,

                style:
                    const TextStyle(
                  fontSize: 10,
                  fontWeight:
                      FontWeight.w600,

                  color:
                      Color(0xFF596273),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// EMPTY STATE
// ============================================================================

class _EmptyMarketplaceState
    extends StatelessWidget {
  const _EmptyMarketplaceState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding:
            const EdgeInsets.all(32),

        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,

          children: [
            Container(
              width: 80,
              height: 80,

              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xFFEAF2FF,
                ),

                borderRadius:
                    BorderRadius.circular(
                  24,
                ),
              ),

              child: const Icon(
                Icons
                    .video_library_outlined,

                color:
                    Color(0xFF1769E0),

                size: 40,
              ),
            ),

            const SizedBox(
              height: 18,
            ),

            const Text(
              "No skill videos yet",

              textAlign:
                  TextAlign.center,

              style:
                  TextStyle(
                fontSize: 19,

                fontWeight:
                    FontWeight.w700,

                color:
                    Color(0xFF182230),
              ),
            ),

            const SizedBox(
              height: 7,
            ),

            const Text(
              "Approved skill videos will appear here "
              "as the community contributes.",

              textAlign:
                  TextAlign.center,

              style:
                  TextStyle(
                fontSize: 13,
                height: 1.5,

                color:
                    Color(0xFF8A93A3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// ERROR STATE
// ============================================================================

class _ErrorState
    extends StatelessWidget {
  final String message;

  const _ErrorState({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding:
            const EdgeInsets.all(28),

        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,

          children: [
            const Icon(
              Icons
                  .error_outline_rounded,

              color:
                  Color(0xFF9AA3B2),

              size: 48,
            ),

            const SizedBox(
              height: 14,
            ),

            Text(
              message,

              textAlign:
                  TextAlign.center,

              style:
                  const TextStyle(
                fontSize: 14,

                color:
                    Color(0xFF6F7785),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// VIDEO PLAYER
// ============================================================================

class MarketplaceVideoPlayerScreen
    extends StatefulWidget {
  final String title;
  final String userId;
  final String fileName;

  const MarketplaceVideoPlayerScreen({
    super.key,
    required this.title,
    required this.userId,
    required this.fileName,
  });

  @override
  State<
      MarketplaceVideoPlayerScreen>
      createState() =>
          _MarketplaceVideoPlayerScreenState();
}

class _MarketplaceVideoPlayerScreenState
    extends State<
        MarketplaceVideoPlayerScreen> {
  VideoPlayerController? _controller;

  bool _loading = true;

  String? _error;

  static const String _backendUrl =
      "http://10.0.2.2:8000";

  @override
  void initState() {
    super.initState();

    _initializeVideo();
  }

  Future<void> _initializeVideo()
      async {
    final encodedUserId =
        Uri.encodeComponent(
      widget.userId,
    );

    final encodedFileName =
        Uri.encodeComponent(
      widget.fileName,
    );

    final videoUrl =
        "$_backendUrl/videos/"
        "$encodedUserId/"
        "$encodedFileName";

    debugPrint(
      "==================================================",
    );

    debugPrint(
      "MARKETPLACE VIDEO",
    );

    debugPrint(
      "Video URL: $videoUrl",
    );

    debugPrint(
      "==================================================",
    );

    try {
      final controller =
          VideoPlayerController
              .networkUrl(
        Uri.parse(videoUrl),
      );

      _controller = controller;

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();

        return;
      }

      setState(() {
        _loading = false;
      });

      await controller.play();
    } catch (e) {
      debugPrint(
        "==================================================",
      );

      debugPrint(
        "MARKETPLACE VIDEO ERROR",
      );

      debugPrint(
        e.toString(),
      );

      debugPrint(
        "==================================================",
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;

        _error =
            "Unable to play this video.";
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();

    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor:
          Colors.black,

      appBar: AppBar(
        backgroundColor:
            Colors.black,

        foregroundColor:
            Colors.white,

        elevation: 0,

        title: Text(
          widget.title,

          maxLines: 1,

          overflow:
              TextOverflow.ellipsis,

          style:
              const TextStyle(
            fontSize: 17,

            fontWeight:
                FontWeight.w600,
          ),
        ),
      ),

      body: Center(
        child: _buildPlayer(),
      ),
    );
  }

  Widget _buildPlayer() {
    if (_loading) {
      return const CircularProgressIndicator(
        color: Colors.white,
      );
    }

    if (_error != null) {
      return Padding(
        padding:
            const EdgeInsets.all(30),

        child: Text(
          _error!,

          textAlign:
              TextAlign.center,

          style:
              const TextStyle(
            color: Colors.white,
            fontSize: 14,
          ),
        ),
      );
    }

    final controller =
        _controller;

    if (controller == null ||
        !controller
            .value
            .isInitialized) {
      return const CircularProgressIndicator(
        color: Colors.white,
      );
    }

    return GestureDetector(
      onTap: () {
        setState(() {
          if (controller
              .value
              .isPlaying) {
            controller.pause();
          } else {
            controller.play();
          }
        });
      },

      child: Stack(
        alignment:
            Alignment.center,

        children: [
          AspectRatio(
            aspectRatio:
                controller
                    .value
                    .aspectRatio,

            child:
                VideoPlayer(
              controller,
            ),
          ),

          if (!controller
              .value
              .isPlaying)
            Container(
              width: 64,
              height: 64,

              decoration:
                  BoxDecoration(
                color:
                    Colors.black
                        .withOpacity(
                  0.55,
                ),

                shape:
                    BoxShape.circle,
              ),

              child:
                  const Icon(
                Icons
                    .play_arrow_rounded,

                color:
                    Colors.white,

                size: 42,
              ),
            ),
        ],
      ),
    );
  }
}