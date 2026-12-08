import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_model.dart';

class PublicProfileScreen extends StatelessWidget {
  final UserModel user;

  // The skill the current user searched for.
  final String requestedSkill;

  const PublicProfileScreen({
    super.key,
    required this.user,
    required this.requestedSkill,
  });

  @override
  Widget build(BuildContext context) {
    final String name =
        user.name.isNotEmpty ? user.name : 'Skill Exchange User';

    final String initial = name[0].toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),

      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        elevation: 0,
        foregroundColor: const Color(0xFF182B49),
        title: const Text(
          'Profile',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          16,
          10,
          16,
          30,
        ),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ============================================================
            // PROFILE HEADER
            // ============================================================

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),

              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),

                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.035),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),

              child: Column(
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: const Color(0xFFE5F0FF),

                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1769E0),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  Text(
                    name,
                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF182230),
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    user.role,

                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7A8494),
                    ),
                  ),

                  if (user.bio.isNotEmpty) ...[
                    const SizedBox(height: 15),

                    Text(
                      user.bio,
                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: Color(0xFF626B79),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ============================================================
            // SKILLS THEY TEACH
            // ============================================================

            const Text(
              'Skills They Teach',

              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Color(0xFF182230),
              ),
            ),

            const SizedBox(height: 12),

            _SkillSection(
              skills: user.skillsToTeach,
              emptyText: 'No teaching skills listed yet.',
            ),

            const SizedBox(height: 24),

            // ============================================================
            // SKILLS THEY WANT TO LEARN
            // ============================================================

            const Text(
              'Skills They Want to Learn',

              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Color(0xFF182230),
              ),
            ),

            const SizedBox(height: 12),

            _SkillSection(
              skills: user.skillsToLearn,
              emptyText: 'No learning skills listed yet.',
            ),

            const SizedBox(height: 28),

            // ============================================================
            // REQUEST EXCHANGE
            // ============================================================

            SizedBox(
              width: double.infinity,
              height: 52,

              child: ElevatedButton.icon(
                onPressed: () {
                  _showRequestDialog(context);
                },

                icon: const Icon(
                  Icons.swap_horiz_rounded,
                ),

                label: const Text(
                  'Request Exchange',

                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1769E0),
                  foregroundColor: Colors.white,
                  elevation: 0,

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // REQUEST DIALOG
  // ==========================================================================

  Future<void> _showRequestDialog(BuildContext context) async {
    final FirebaseAuth auth = FirebaseAuth.instance;

    final currentUser = auth.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You must be logged in to request an exchange.',
          ),
        ),
      );

      return;
    }

    // Prevent requesting yourself.
    if (currentUser.uid == user.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You cannot request an exchange with yourself.',
          ),
        ),
      );

      return;
    }

    // ------------------------------------------------------------------------
    // Load the current user's skills.
    // ------------------------------------------------------------------------

    try {
      final DocumentSnapshot<Map<String, dynamic>> snapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();

      if (!snapshot.exists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your profile could not be found.',
            ),
          ),
        );

        return;
      }

      final Map<String, dynamic> data =
          snapshot.data() ?? <String, dynamic>{};

      final List<String> myTeachingSkills =
          List<String>.from(
        data['skillsToTeach'] ?? <dynamic>[],
      );

      final String senderName =
          (data['name'] ?? 'Skill Exchange User').toString();

      // ----------------------------------------------------------------------
      // A user needs at least one skill to offer for an exchange.
      // ----------------------------------------------------------------------

      if (myTeachingSkills.isEmpty) {
        _showNoSkillDialog(context);
        return;
      }

      if (!context.mounted) return;

      _displayExchangeDialog(
        context,
        currentUser: currentUser,
        senderName: senderName,
        myTeachingSkills: myTeachingSkills,
      );
    } catch (e) {
      debugPrint(
        'Error loading current user skills: $e',
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to load your skills right now.',
          ),
        ),
      );
    }
  }

  // ==========================================================================
  // NO SKILLS DIALOG
  // ==========================================================================

  void _showNoSkillDialog(BuildContext context) {
    showDialog<void>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),

          title: const Text(
            'No teaching skills yet',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF182230),
            ),
          ),

          content: const Text(
            'To request a skill exchange, you need at least one '
            'skill that you can offer in return.',
            style: TextStyle(
              height: 1.5,
              color: Color(0xFF626B79),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },

              child: const Text(
                'OK',
                style: TextStyle(
                  color: Color(0xFF1769E0),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // EXCHANGE DIALOG
  // ==========================================================================

  void _displayExchangeDialog(
    BuildContext context, {
    required User currentUser,
    required String senderName,
    required List<String> myTeachingSkills,
  }) {
    String? selectedSkill;

    showDialog<void>(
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
                'Request Skill Exchange',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF182230),
                ),
              ),

              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  mainAxisSize: MainAxisSize.min,

                  children: [
                    // --------------------------------------------------------
                    // REQUESTED SKILL
                    // --------------------------------------------------------

                    const Text(
                      'You want to learn',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7A8494),
                      ),
                    ),

                    const SizedBox(height: 9),

                    Container(
                      width: double.infinity,

                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),

                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF2FF),
                        borderRadius:
                            BorderRadius.circular(14),
                      ),

                      child: Text(
                        requestedSkill,

                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1769E0),
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // --------------------------------------------------------
                    // OFFERED SKILL
                    // --------------------------------------------------------

                    const Text(
                      'What will you offer in return?',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7A8494),
                      ),
                    ),

                    const SizedBox(height: 10),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,

                      children: myTeachingSkills.map(
                        (skill) {
                          final bool isSelected =
                              selectedSkill == skill;

                          return ChoiceChip(
                            label: Text(skill),

                            selected: isSelected,

                            onSelected: (_) {
                              setDialogState(() {
                                selectedSkill = skill;
                              });
                            },

                            selectedColor:
                                const Color(0xFF1769E0),

                            backgroundColor:
                                const Color(0xFFEAF2FF),

                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,

                              color: isSelected
                                  ? Colors.white
                                  : const Color(
                                      0xFF1769E0,
                                    ),
                            ),

                            shape:
                                RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(20),

                              side: BorderSide.none,
                            ),
                          );
                        },
                      ).toList(),
                    ),

                    const SizedBox(height: 20),

                    // --------------------------------------------------------
                    // INFORMATION
                    // --------------------------------------------------------

                    Text(
                      'This will send a request to ${user.name.isNotEmpty ? user.name : 'this user'}.',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: Color(0xFF7A8494),
                      ),
                    ),
                  ],
                ),
              ),

              actionsPadding:
                  const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                16,
              ),

              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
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
                  onPressed: selectedSkill == null
                      ? null
                      : () async {
                          await _sendExchangeRequest(
                            context,
                            dialogContext,
                            currentUser: currentUser,
                            senderName: senderName,
                            skillOffered: selectedSkill!,
                          );
                        },

                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(0xFF1769E0),

                    foregroundColor: Colors.white,

                    disabledBackgroundColor:
                        const Color(0xFFD5DCE8),

                    disabledForegroundColor:
                        Colors.white,

                    elevation: 0,

                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),

                  child: const Text(
                    'Send Request',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================================================
  // SEND REQUEST
  // ==========================================================================

  Future<void> _sendExchangeRequest(
    BuildContext context,
    BuildContext dialogContext, {
    required User currentUser,
    required String senderName,
    required String skillOffered,
  }) async {
    try {
      // ----------------------------------------------------------------------
      // Check whether an identical pending request already exists.
      // ----------------------------------------------------------------------

      final QuerySnapshot<Map<String, dynamic>> existingRequests =
          await FirebaseFirestore.instance
              .collection('exchangeRequests')
              .where(
                'senderId',
                isEqualTo: currentUser.uid,
              )
              .where(
                'receiverId',
                isEqualTo: user.uid,
              )
              .where(
                'skillRequested',
                isEqualTo: requestedSkill,
              )
              .where(
                'skillOffered',
                isEqualTo: skillOffered,
              )
              .where(
                'status',
                isEqualTo: 'pending',
              )
              .limit(1)
              .get();

      if (existingRequests.docs.isNotEmpty) {
        if (dialogContext.mounted) {
          Navigator.pop(dialogContext);
        }

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'You already have a pending request for this exchange.',
              ),
            ),
          );
        }

        return;
      }

      // ----------------------------------------------------------------------
      // Create the exchange request.
      // ----------------------------------------------------------------------

      await FirebaseFirestore.instance
          .collection('exchangeRequests')
          .add({
        'senderId': currentUser.uid,
        'senderName': senderName,

        'receiverId': user.uid,
        'receiverName': user.name,

        'skillRequested': requestedSkill,
        'skillOffered': skillOffered,

        'status': 'pending',

        'createdAt': FieldValue.serverTimestamp(),
      });

      if (dialogContext.mounted) {
        Navigator.pop(dialogContext);
      }

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Exchange request sent successfully.',
          ),
        ),

        );
    } catch (e) {
      debugPrint(
        'Exchange request error: $e',
      );

      if (dialogContext.mounted) {
        Navigator.pop(dialogContext);
      }

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to send the exchange request.',
          ),
        ),
      );
    }
  }
}

// ============================================================================
// SKILL SECTION
// ============================================================================

class _SkillSection extends StatelessWidget {
  final List<String> skills;
  final String emptyText;

  const _SkillSection({
    required this.skills,
    required this.emptyText,
  });

  @override
  Widget build(BuildContext context) {
    if (skills.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),

        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),

        child: Text(
          emptyText,

          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF7A8494),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 9,
      runSpacing: 9,

      children: skills.map(
        (skill) {
          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 9,
            ),

            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(20),
            ),

            child: Text(
              skill,

              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1769E0),
              ),
            ),
          );
        },
      ).toList(),
    );
  }
}