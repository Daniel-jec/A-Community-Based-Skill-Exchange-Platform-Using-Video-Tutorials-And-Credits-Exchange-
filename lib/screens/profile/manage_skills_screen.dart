import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/firestore_service.dart';

class ManageSkillsScreen extends StatefulWidget {
  final UserModel user;
  final bool isTeaching;

  const ManageSkillsScreen({
    super.key,
    required this.user,
    required this.isTeaching,
  });

  @override
  State<ManageSkillsScreen> createState() =>
      _ManageSkillsScreenState();
}

class _ManageSkillsScreenState
    extends State<ManageSkillsScreen> {
  final FirestoreService _firestoreService =
      FirestoreService();

  final TextEditingController _customSkillController =
      TextEditingController();

  late List<String> _selectedSkills;

  bool _isSaving = false;

  // Common skills for the platform.
  final List<String> _availableSkills = [
    'Flutter',
    'Dart',
    'Python',
    'Java',
    'JavaScript',
    'React',
    'HTML',
    'CSS',
    'C++',
    'SQL',
    'Firebase',
    'UI/UX Design',
    'Graphic Design',
    'Photography',
    'Video Editing',
    'Digital Marketing',
    'Content Writing',
    'Public Speaking',
    'Music',
    'Cooking',
    'Business',
    'Data Science',
    'Machine Learning',
    'Artificial Intelligence',
  ];

  @override
  void initState() {
    super.initState();

    _selectedSkills = List<String>.from(
      widget.isTeaching
          ? widget.user.skillsToTeach
          : widget.user.skillsToLearn,
    );
  }

  @override
  void dispose() {
    _customSkillController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────
  // TOGGLE SKILL
  // ─────────────────────────────────────────────────────────────

  void _toggleSkill(String skill) {
    setState(() {
      if (_selectedSkills.contains(skill)) {
        _selectedSkills.remove(skill);
      } else {
        _selectedSkills.add(skill);
      }
    });
  }

  // ─────────────────────────────────────────────────────────────
  // ADD CUSTOM SKILL
  // ─────────────────────────────────────────────────────────────

  void _addCustomSkill() {
    final String skill =
        _customSkillController.text.trim();

    if (skill.isEmpty) return;

    if (_selectedSkills.any(
      (item) => item.toLowerCase() == skill.toLowerCase(),
    )) {
      _customSkillController.clear();
      return;
    }

    setState(() {
      _selectedSkills.add(skill);
      _customSkillController.clear();
    });
  }

  // ─────────────────────────────────────────────────────────────
  // SAVE
  // ─────────────────────────────────────────────────────────────

  Future<void> _saveSkills() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final UserModel updatedUser;

      if (widget.isTeaching) {
        updatedUser = widget.user.copyWith(
          skillsToTeach: _selectedSkills,
        );
      } else {
        updatedUser = widget.user.copyWith(
          skillsToLearn: _selectedSkills,
        );
      }

      await _firestoreService.updateUser(updatedUser);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Skills updated successfully!',
          ),
        ),
      );

      Navigator.pop(context, updatedUser);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to save skills: $e',
          ),
          backgroundColor: Colors.red,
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

  // ─────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final String title = widget.isTeaching
        ? 'Skills I Teach'
        : 'Skills I Want to Learn';

    final String description = widget.isTeaching
        ? 'Select the skills you can teach other learners.'
        : 'Select the skills you want to learn from others.';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),

      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FA),
        elevation: 0,
        foregroundColor: const Color(0xFF182B49),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  20,
                ),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF7A8494),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ─────────────────────────────────────
                    // SELECTED SKILLS
                    // ─────────────────────────────────────

                    if (_selectedSkills.isNotEmpty) ...[
                      const Text(
                        'Selected Skills',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF182230),
                        ),
                      ),

                      const SizedBox(height: 12),

                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _selectedSkills.map(
                          (skill) {
                            return Chip(
                              label: Text(skill),
                              deleteIcon: const Icon(
                                Icons.close,
                                size: 17,
                              ),
                              onDeleted: () {
                                setState(() {
                                  _selectedSkills
                                      .remove(skill);
                                });
                              },
                              backgroundColor:
                                  const Color(0xFFE5F0FF),
                              labelStyle:
                                  const TextStyle(
                                color: Color(0xFF1769E0),
                                fontWeight:
                                    FontWeight.w500,
                              ),
                            );
                          },
                        ).toList(),
                      ),

                      const SizedBox(height: 28),
                    ],

                    // ─────────────────────────────────────
                    // ADD CUSTOM SKILL
                    // ─────────────────────────────────────

                    const Text(
                      'Add your own skill',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF182230),
                      ),
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller:
                                _customSkillController,
                            textCapitalization:
                                TextCapitalization.words,
                            onSubmitted: (_) =>
                                _addCustomSkill(),
                            decoration:
                                InputDecoration(
                              hintText:
                                  'e.g. 3D Modelling',
                              filled: true,
                              fillColor: Colors.white,
                              border:
                                  OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(
                                  14,
                                ),
                                borderSide:
                                    BorderSide.none,
                              ),
                              enabledBorder:
                                  OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(
                                  14,
                                ),
                                borderSide:
                                    BorderSide.none,
                              ),
                              focusedBorder:
                                  OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(
                                  14,
                                ),
                                borderSide:
                                    const BorderSide(
                                  color:
                                      Color(0xFF1769E0),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 10),

                        SizedBox(
                          height: 52,
                          width: 52,
                          child: ElevatedButton(
                            onPressed:
                                _addCustomSkill,
                            style:
                                ElevatedButton.styleFrom(
                              backgroundColor:
                                  const Color(
                                0xFF1769E0,
                              ),
                              foregroundColor:
                                  Colors.white,
                              padding: EdgeInsets.zero,
                              shape:
                                  RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(
                                  14,
                                ),
                              ),
                              elevation: 0,
                            ),
                            child: const Icon(
                              Icons.add,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // ─────────────────────────────────────
                    // AVAILABLE SKILLS
                    // ─────────────────────────────────────

                    const Text(
                      'Choose from popular skills',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF182230),
                      ),
                    ),

                    const SizedBox(height: 14),

                    Wrap(
                      spacing: 8,
                      runSpacing: 10,
                      children:
                          _availableSkills.map((skill) {
                        final bool selected =
                            _selectedSkills.contains(
                          skill,
                        );

                        return FilterChip(
                          label: Text(skill),
                          selected: selected,
                          onSelected: (_) {
                            _toggleSkill(skill);
                          },
                          selectedColor:
                              const Color(0xFFE5F0FF),
                          checkmarkColor:
                              const Color(0xFF1769E0),
                          labelStyle: TextStyle(
                            color: selected
                                ? const Color(
                                    0xFF1769E0,
                                  )
                                : const Color(
                                    0xFF182230,
                                  ),
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            // ─────────────────────────────────────────────
            // SAVE BUTTON
            // ─────────────────────────────────────────────

            Container(
              padding: const EdgeInsets.fromLTRB(
                20,
                12,
                20,
                20,
              ),
              color: const Color(0xFFF5F7FA),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed:
                      _isSaving ? null : _saveSkills,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(0xFF1769E0),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        const Color(0xFF9DBCE8),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child:
                              CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Save ${widget.isTeaching ? 'Teaching' : 'Learning'} Skills',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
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