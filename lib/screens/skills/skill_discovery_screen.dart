import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/skill_service.dart';

import '../profile/public_profile_screen.dart';
import '../requests/my_learning_requests_screen.dart';

class SkillDiscoveryScreen extends StatefulWidget {
  final String skill;

  const SkillDiscoveryScreen({
    super.key,
    required this.skill,
  });

  @override
  State<SkillDiscoveryScreen> createState() =>
      _SkillDiscoveryScreenState();
}

class _SkillDiscoveryScreenState
    extends State<SkillDiscoveryScreen> {
  final SkillService _skillService = SkillService();

  List<UserModel> teachers = [];

  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _loadTeachers();
  }

  // ============================================================
  // LOAD TEACHERS
  // ============================================================

  Future<void> _loadTeachers() async {
    try {
      final currentUser =
          FirebaseAuth.instance.currentUser;

      if (currentUser == null) {
        throw Exception(
          'You must be logged in to discover skills.',
        );
      }

      final results =
          await _skillService.getOtherUsersTeachingSkill(
        skill: widget.skill,
        currentUserId: currentUser.uid,
      );

      if (!mounted) return;

      setState(() {
        teachers = results;
        isLoading = false;
        errorMessage = null;
      });
    } catch (e) {
      debugPrint(
        'Skill discovery error: $e',
      );

      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage =
            'Unable to load teachers right now.';
      });
    }
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> _refresh() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    await _loadTeachers();
  }

  // ============================================================
  // OPEN PUBLIC PROFILE
  // ============================================================

  Future<void> _openProfile(
    UserModel teacher,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen(
          user: teacher,
          requestedSkill: widget.skill,
        ),
      ),
    );
  }

  // ============================================================
  // OPEN MY LEARNING REQUESTS
  // ============================================================

  Future<void> _openMyRequests() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const MyLearningRequestsScreen(),
      ),
    );

    // Refresh when the user comes back.
    if (!mounted) return;

    await _refresh();
  }

  // ============================================================
  // CREATE LEARNING REQUEST DIALOG
  // ============================================================

  Future<void> _showLearningRequestDialog() async {
    final currentUser =
        FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You must be logged in to create a learning request.',
          ),
        ),
      );

      return;
    }

    final TextEditingController messageController =
        TextEditingController();

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) {
          bool isSubmitting = false;

          return StatefulBuilder(
            builder: (
              context,
              setDialogState,
            ) {
              return AlertDialog(
                insetPadding:
                    const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),

                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(22),
                ),

                titlePadding:
                    const EdgeInsets.fromLTRB(
                  22,
                  22,
                  22,
                  10,
                ),

                contentPadding:
                    const EdgeInsets.fromLTRB(
                  22,
                  8,
                  22,
                  8,
                ),

                actionsPadding:
                    const EdgeInsets.fromLTRB(
                  16,
                  4,
                  16,
                  16,
                ),

                title: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color:
                            const Color(0xFFEAF2FF),
                        borderRadius:
                            BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons
                            .add_circle_outline_rounded,
                        color:
                            Color(0xFF1769E0),
                        size: 22,
                      ),
                    ),

                    const SizedBox(width: 12),

                    const Expanded(
                      child: Text(
                        'Create Learning Request',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight:
                              FontWeight.w700,
                          color:
                              Color(0xFF182230),
                        ),
                      ),
                    ),
                  ],
                ),

                content: ConstrainedBox(
                  constraints:
                      BoxConstraints(
                    maxHeight:
                        MediaQuery.of(context)
                                .size
                                .height *
                            0.55,
                  ),

                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior
                            .onDrag,

                    child: Column(
                      mainAxisSize:
                          MainAxisSize.min,

                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        // ==================================================
                        // INTRODUCTION
                        // ==================================================

                        const Text(
                          'Let other members know that you are looking for someone who can help you learn this skill.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color:
                                Color(0xFF7A8494),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // ==================================================
                        // SKILL
                        // ==================================================

                        const Text(
                          'Skill you want to learn',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                FontWeight.w600,
                            color:
                                Color(0xFF7A8494),
                          ),
                        ),

                        const SizedBox(height: 9),

                        Container(
                          width: double.infinity,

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
                                BorderRadius
                                    .circular(
                              14,
                            ),
                          ),

                          child: Row(
                            children: [
                              const Icon(
                                Icons
                                    .school_outlined,
                                size: 20,
                                color:
                                    Color(
                                  0xFF1769E0,
                                ),
                              ),

                              const SizedBox(
                                width: 10,
                              ),

                              Expanded(
                                child: Text(
                                  widget.skill,
                                  style:
                                      const TextStyle(
                                    fontSize: 14,
                                    fontWeight:
                                        FontWeight
                                            .w700,
                                    color:
                                        Color(
                                      0xFF1769E0,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // ==================================================
                        // OPTIONAL MESSAGE
                        // ==================================================

                        const Text(
                          'Message (optional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                FontWeight.w600,
                            color:
                                Color(0xFF7A8494),
                          ),
                        ),

                        const SizedBox(height: 9),

                        TextField(
                          controller:
                              messageController,

                          enabled:
                              !isSubmitting,

                          minLines: 3,
                          maxLines: 5,

                          maxLength: 250,

                          keyboardType:
                              TextInputType
                                  .multiline,

                          textInputAction:
                              TextInputAction
                                  .newline,

                          decoration:
                              InputDecoration(
                            hintText:
                                'Example: I am a beginner and would like help learning the basics.',

                            hintStyle:
                                const TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color:
                                  Color(
                                0xFF9AA3B2,
                              ),
                            ),

                            filled: true,

                            fillColor:
                                const Color(
                              0xFFF5F7FB,
                            ),

                            counterStyle:
                                const TextStyle(
                              fontSize: 10,
                              color:
                                  Color(
                                0xFF9AA3B2,
                              ),
                            ),

                            border:
                                OutlineInputBorder(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                14,
                              ),
                              borderSide:
                                  BorderSide.none,
                            ),

                            enabledBorder:
                                OutlineInputBorder(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                14,
                              ),
                              borderSide:
                                  BorderSide.none,
                            ),

                            focusedBorder:
                                OutlineInputBorder(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                14,
                              ),
                              borderSide:
                                  const BorderSide(
                                color:
                                    Color(
                                  0xFF1769E0,
                                ),
                              ),
                            ),

                            contentPadding:
                                const EdgeInsets
                                    .all(14),
                          ),
                        ),

                        const SizedBox(height: 3),

                        const Text(
                          'Your request will be visible to members who may be able to teach you.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.4,
                            color:
                                Color(0xFF9AA3B2),
                          ),
                        ),

                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),

                actions: [
                  // ========================================================
                  // CANCEL
                  // ========================================================

                  TextButton(
                    onPressed:
                        isSubmitting
                            ? null
                            : () {
                                Navigator.pop(
                                  dialogContext,
                                );
                              },

                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        color:
                            Color(0xFF7A8494),
                        fontWeight:
                            FontWeight.w600,
                      ),
                    ),
                  ),

                  // ========================================================
                  // POST
                  // ========================================================

                  ElevatedButton(
                    onPressed:
                        isSubmitting
                            ? null
                            : () async {
                                setDialogState(() {
                                  isSubmitting =
                                      true;
                                });

                                final bool success =
                                    await _createLearningRequest(
                                  currentUser,
                                  messageController
                                      .text,
                                );

                                if (!dialogContext
                                    .mounted) {
                                  return;
                                }

                                if (success) {
                                  Navigator.pop(
                                    dialogContext,
                                  );
                                } else {
                                  setDialogState(() {
                                    isSubmitting =
                                        false;
                                  });
                                }
                              },

                    style:
                        ElevatedButton.styleFrom(
                      backgroundColor:
                          const Color(
                        0xFF1769E0,
                      ),

                      foregroundColor:
                          Colors.white,

                      disabledBackgroundColor:
                          const Color(
                        0xFFD5DCE8,
                      ),

                      elevation: 0,

                      padding:
                          const EdgeInsets
                              .symmetric(
                        horizontal: 18,
                        vertical: 12,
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

                    child: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2,
                              color:
                                  Colors.white,
                            ),
                          )
                        : const Text(
                            'Post Request',
                            style: TextStyle(
                              fontWeight:
                                  FontWeight
                                      .w600,
                            ),
                          ),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      messageController.dispose();
    }
  }

  // ============================================================
  // CREATE LEARNING REQUEST IN FIRESTORE
  // ============================================================

  Future<bool> _createLearningRequest(
    User currentUser,
    String message,
  ) async {
    try {
      final FirebaseFirestore firestore =
          FirebaseFirestore.instance;

      final CollectionReference<
          Map<String, dynamic>> usersCollection =
          firestore.collection('users');

      final CollectionReference<
          Map<String, dynamic>>
          learningRequestsCollection =
          firestore.collection(
        'learningRequests',
      );

      // ==========================================================
      // GET CURRENT USER
      // ==========================================================

      final userSnapshot =
          await usersCollection
              .doc(currentUser.uid)
              .get();

      if (!userSnapshot.exists) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(
            const SnackBar(
              content: Text(
                'Your profile could not be found.',
              ),
            ),
          );
        }

        return false;
      }

      final Map<String, dynamic> userData =
          userSnapshot.data() ??
              <String, dynamic>{};

      final String userName =
          (userData['name'] ??
                  'Skill Exchange User')
              .toString();

      // ==========================================================
      // CHECK EXISTING REQUESTS
      // ==========================================================

      final QuerySnapshot<
          Map<String, dynamic>>
          existingRequests =
          await learningRequestsCollection
              .where(
                'userId',
                isEqualTo: currentUser.uid,
              )
              .get();

      for (final document
          in existingRequests.docs) {
        final Map<String, dynamic> data =
            document.data();

        final String existingSkill =
            (data['skill'] ?? '').toString();

        final String existingStatus =
            (data['status'] ?? '').toString();

        if (existingSkill ==
                widget.skill &&
            existingStatus == 'open') {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(
              SnackBar(
                content: Text(
                  'You already have an open request for ${widget.skill}.',
                ),
                action: SnackBarAction(
                  label: 'VIEW',
                  onPressed:
                      _openMyRequests,
                ),
              ),
            );
          }

          return false;
        }
      }

      // ==========================================================
      // CREATE REQUEST
      // ==========================================================

      await learningRequestsCollection.add({
        'userId': currentUser.uid,
        'userName': userName,
        'skill': widget.skill,
        'message': message.trim(),
        'status': 'open',
        'createdAt':
            FieldValue.serverTimestamp(),
      });

      // ==========================================================
      // SUCCESS
      // ==========================================================

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          SnackBar(
            content: Text(
              'Your request to learn ${widget.skill} has been posted.',
            ),
            action: SnackBarAction(
              label: 'VIEW',
              onPressed: _openMyRequests,
            ),
          ),
        );
      }

      return true;
    } catch (e) {
      debugPrint(
        'Create learning request error: $e',
      );

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to create the learning request.',
            ),
          ),
        );
      }

      return false;
    }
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

        title: Text(
          widget.skill,
          style: const TextStyle(
            fontSize: 20,
            fontWeight:
                FontWeight.w700,
          ),
        ),

        actions: [
          // ========================================================
          // MY REQUESTS
          // ========================================================

          Padding(
            padding:
                const EdgeInsets.only(
              right: 8,
            ),

            child: IconButton(
              tooltip:
                  'My Learning Requests',

              onPressed:
                  _openMyRequests,

              icon: Container(
                width: 40,
                height: 40,

                decoration:
                    BoxDecoration(
                  color:
                      Colors.white,

                  borderRadius:
                      BorderRadius
                          .circular(
                    12,
                  ),
                ),

                child: const Icon(
                  Icons
                      .assignment_outlined,

                  color:
                      Color(
                    0xFF1769E0,
                  ),

                  size: 21,
                ),
              ),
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
    // ==========================================================
    // LOADING
    // ==========================================================

    if (isLoading) {
      return const Center(
        child:
            CircularProgressIndicator(
          color:
              Color(0xFF1769E0),
        ),
      );
    }

    // ==========================================================
    // ERROR
    // ==========================================================

    if (errorMessage != null) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),

        children: [
          const SizedBox(height: 150),

          const Icon(
            Icons
                .error_outline_rounded,
            size: 55,
            color:
                Color(0xFF9AA3B2),
          ),

          const SizedBox(height: 15),

          Padding(
            padding:
                const EdgeInsets
                    .symmetric(
              horizontal: 30,
            ),

            child: Text(
              errorMessage!,
              textAlign:
                  TextAlign.center,

              style:
                  const TextStyle(
                fontSize: 14,
                color:
                    Color(0xFF7A8494),
              ),
            ),
          ),

          const SizedBox(height: 15),

          Center(
            child:
                TextButton(
              onPressed:
                  _refresh,

              child:
                  const Text(
                'Try Again',
              ),
            ),
          ),
        ],
      );
    }

    // ==========================================================
    // NO TEACHERS
    // ==========================================================

    if (teachers.isEmpty) {
      return _buildNoTeachersState();
    }

    // ==========================================================
    // TEACHER LIST
    // ==========================================================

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
        // ========================================================
        // HEADER
        // ========================================================

        Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Text(
                    '${teachers.length} '
                    '${teachers.length == 1 ? 'person' : 'people'} '
                    'can teach ${widget.skill}',

                    style:
                        const TextStyle(
                      fontSize: 14,
                      color:
                          Color(
                        0xFF7A8494,
                      ),
                    ),
                  ),

                  const SizedBox(height: 4),

                  const Text(
                    'Choose someone to learn from.',
                    style:
                        TextStyle(
                      fontSize: 12,
                      color:
                          Color(
                        0xFF9AA3B2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // ========================================================
        // CREATE REQUEST BUTTON
        // ========================================================

        SizedBox(
          width: double.infinity,
          height: 46,

          child:
              OutlinedButton.icon(
            onPressed:
                _showLearningRequestDialog,

            icon:
                const Icon(
              Icons
                  .add_circle_outline_rounded,
              size: 19,
            ),

            label:
                const Text(
              'Post a Learning Request',
              style:
                  TextStyle(
                fontWeight:
                    FontWeight.w600,
              ),
            ),

            style:
                OutlinedButton.styleFrom(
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
                  13,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 20),

        // ========================================================
        // TEACHERS
        // ========================================================

        ...teachers.map(
          (teacher) =>
              _TeacherCard(
            teacher:
                teacher,

            skill:
                widget.skill,

            onViewProfile:
                () {
              _openProfile(
                teacher,
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================
  // NO TEACHERS STATE
  // ============================================================

  Widget _buildNoTeachersState() {
    return ListView(
      physics:
          const AlwaysScrollableScrollPhysics(),

      padding:
          const EdgeInsets.all(20),

      children: [
        const SizedBox(height: 55),

        // ========================================================
        // ICON
        // ========================================================

        Center(
          child:
              Container(
            width: 90,
            height: 90,

            decoration:
                BoxDecoration(
              color:
                  const Color(
                0xFFEAF2FF,
              ),

              borderRadius:
                  BorderRadius
                      .circular(
                25,
              ),
            ),

            child:
                const Icon(
              Icons
                  .search_off_rounded,

              color:
                  Color(
                0xFF1769E0,
              ),

              size: 42,
            ),
          ),
        ),

        const SizedBox(height: 20),

        // ========================================================
        // TITLE
        // ========================================================

        const Center(
          child:
              Text(
            'No teachers found',

            style:
                TextStyle(
              fontSize: 21,
              fontWeight:
                  FontWeight.w700,
              color:
                  Color(
                0xFF182230,
              ),
            ),
          ),
        ),

        const SizedBox(height: 8),

        // ========================================================
        // DESCRIPTION
        // ========================================================

        Center(
          child:
              Text(
            'Nobody is teaching ${widget.skill} yet.',

            textAlign:
                TextAlign.center,

            style:
                const TextStyle(
              fontSize: 14,
              color:
                  Color(
                0xFF7A8494,
              ),
              height: 1.5,
            ),
          ),
        ),

        const SizedBox(height: 8),

        const Center(
          child:
              Text(
            'You can post a learning request and let the community know that you are looking for someone to help you.',

            textAlign:
                TextAlign.center,

            style:
                TextStyle(
              fontSize: 12,
              color:
                  Color(
                0xFF9AA3B2,
              ),
              height: 1.5,
            ),
          ),
        ),

        const SizedBox(height: 24),

        // ========================================================
        // CREATE REQUEST
        // ========================================================

        SizedBox(
          height: 50,
          width: double.infinity,

          child:
              ElevatedButton.icon(
            onPressed:
                _showLearningRequestDialog,

            icon:
                const Icon(
              Icons
                  .add_circle_outline_rounded,
              size: 20,
            ),

            label:
                const Text(
              'Create Learning Request',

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
                    BorderRadius
                        .circular(
                  14,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // ========================================================
        // VIEW MY REQUESTS
        // ========================================================

        SizedBox(
          height: 48,
          width: double.infinity,

          child:
              OutlinedButton.icon(
            onPressed:
                _openMyRequests,

            icon:
                const Icon(
              Icons
                  .assignment_outlined,
              size: 19,
            ),

            label:
                const Text(
              'View My Learning Requests',

              style:
                  TextStyle(
                fontSize: 13,
                fontWeight:
                    FontWeight.w600,
              ),
            ),

            style:
                OutlinedButton.styleFrom(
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
                  14,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),

        const Center(
          child:
              Text(
            'You can manage or close your requests later.',

            textAlign:
                TextAlign.center,

            style:
                TextStyle(
              fontSize: 11,
              color:
                  Color(
                0xFF9AA3B2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// TEACHER CARD
// ============================================================================

class _TeacherCard
    extends StatelessWidget {
  final UserModel teacher;
  final String skill;
  final VoidCallback onViewProfile;

  const _TeacherCard({
    required this.teacher,
    required this.skill,
    required this.onViewProfile,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final String name =
        teacher.name.isNotEmpty
            ? teacher.name
            : 'Skill Exchange User';

    final String initial =
        name.isNotEmpty
            ? name[0].toUpperCase()
            : '?';

    return Container(
      margin:
          const EdgeInsets.only(
        bottom: 12,
      ),

      padding:
          const EdgeInsets.all(16),

      decoration:
          BoxDecoration(
        color:
            Colors.white,

        borderRadius:
            BorderRadius.circular(
          18,
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withOpacity(
              0.035,
            ),

            blurRadius: 12,

            offset:
                const Offset(
              0,
              4,
            ),
          ),
        ],
      ),

      child:
          Column(
        children: [
          // ========================================================
          // PROFILE INFORMATION
          // ========================================================

          Row(
            crossAxisAlignment:
                CrossAxisAlignment
                    .start,

            children: [
              CircleAvatar(
                radius: 29,

                backgroundColor:
                    const Color(
                  0xFFE5F0FF,
                ),

                child:
                    Text(
                  initial,

                  style:
                      const TextStyle(
                    fontSize: 22,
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
                width: 13,
              ),

              Expanded(
                child:
                    Column(
                  crossAxisAlignment:
                      CrossAxisAlignment
                          .start,

                  children: [
                    Text(
                      name,

                      maxLines:
                          1,

                      overflow:
                          TextOverflow
                              .ellipsis,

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
                      height: 4,
                    ),

                    Text(
                      teacher.role
                              .isNotEmpty
                          ? teacher
                              .role
                          : 'Learner',

                      maxLines:
                          1,

                      overflow:
                          TextOverflow
                              .ellipsis,

                      style:
                          const TextStyle(
                        fontSize: 12,
                        color:
                            Color(
                          0xFF7A8494,
                        ),
                      ),
                    ),

                    if (teacher
                        .bio
                        .isNotEmpty) ...[
                      const SizedBox(
                        height: 7,
                      ),

                      Text(
                        teacher.bio,

                        maxLines:
                            2,

                        overflow:
                            TextOverflow
                                .ellipsis,

                        style:
                            const TextStyle(
                          fontSize: 12,
                          color:
                              Color(
                            0xFF7A8494,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 14,
          ),

          // ========================================================
          // SKILL CHIP
          // ========================================================

          Align(
            alignment:
                Alignment.centerLeft,

            child:
                Container(
              padding:
                  const EdgeInsets
                      .symmetric(
                horizontal: 11,
                vertical: 7,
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

              child:
                  Text(
                skill,

                style:
                    const TextStyle(
                  fontSize: 11,
                  fontWeight:
                      FontWeight.w600,
                  color:
                      Color(
                    0xFF1769E0,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(
            height: 14,
          ),

          // ========================================================
          // VIEW PROFILE
          // ========================================================

          SizedBox(
            width:
                double.infinity,

            height: 44,

            child:
                OutlinedButton(
              onPressed:
                  onViewProfile,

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
                'View Profile',

                style:
                    TextStyle(
                  fontWeight:
                      FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}