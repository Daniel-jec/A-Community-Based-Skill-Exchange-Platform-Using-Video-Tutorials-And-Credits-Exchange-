import 'package:flutter/material.dart';

import 'skill_discovery_screen.dart';

class CategorySkillsScreen extends StatelessWidget {
  final String category;

  const CategorySkillsScreen({
    super.key,
    required this.category,
  });

  // ------------------------------------------------------------
  // CATEGORY → SKILLS
  // ------------------------------------------------------------

  static const Map<String, List<String>>
      categorySkills = {
    'Programming': [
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
    ],

    'Design': [
      'UI/UX Design',
      'Graphic Design',
      'Figma',
      'Logo Design',
      'Illustration',
    ],

    'AI & Data Science': [
      'Artificial Intelligence',
      'Machine Learning',
      'Data Science',
      'Python',
    ],

    'Photography': [
      'Photography',
      'Photo Editing',
      'Portrait Photography',
      'Mobile Photography',
    ],

    'Music': [
      'Music',
      'Guitar',
      'Piano',
      'Singing',
      'Music Production',
    ],

    'Business': [
      'Business',
      'Digital Marketing',
      'Entrepreneurship',
      'Public Speaking',
      'Content Writing',
    ],

    'Cooking': [
      'Cooking',
      'Baking',
      'Indian Cooking',
      'Desserts',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final skills =
        categorySkills[category] ?? [];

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
          category,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      body: skills.isEmpty
          ? const Center(
              child: Text(
                'More categories coming soon.',
                style: TextStyle(
                  color: Color(0xFF7A8494),
                ),
              ),
            )
          : ListView(
              padding:
                  const EdgeInsets.all(16),

              children: [
                Text(
                  'Choose a skill',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight:
                        FontWeight.w700,
                    color:
                        Color(0xFF182230),
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  'Find people who can teach you.',
                  style: const TextStyle(
                    fontSize: 13,
                    color:
                        Color(0xFF7A8494),
                  ),
                ),

                const SizedBox(height: 20),

                ...skills.map(
                  (skill) => _SkillTile(
                    skill: skill,
                  ),
                ),
              ],
            ),
    );
  }
}

// ============================================================================
// SKILL TILE
// ============================================================================

class _SkillTile extends StatelessWidget {
  final String skill;

  const _SkillTile({
    required this.skill,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin:
          const EdgeInsets.only(bottom: 10),

      child: Material(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(16),

        child: InkWell(
          borderRadius:
              BorderRadius.circular(16),

          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    SkillDiscoveryScreen(
                  skill: skill,
                ),
              ),
            );
          },

          child: Padding(
            padding:
                const EdgeInsets.all(16),

            child: Row(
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
                      13,
                    ),
                  ),

                  child: const Icon(
                    Icons.school_outlined,
                    color:
                        Color(0xFF1769E0),
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Text(
                    skill,
                    style:
                        const TextStyle(
                      fontSize: 15,
                      fontWeight:
                          FontWeight.w600,
                      color:
                          Color(0xFF182230),
                    ),
                  ),
                ),

                const Icon(
                  Icons.chevron_right,
                  color:
                      Color(0xFF9AA3B2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}