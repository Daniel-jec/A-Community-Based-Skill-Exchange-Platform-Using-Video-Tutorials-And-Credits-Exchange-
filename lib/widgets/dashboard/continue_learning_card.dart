import 'package:flutter/material.dart';

class ContinueLearningCard extends StatelessWidget {
  final String title;
  final String imagePath;
  final double progress;
  final String lastWatched;

  const ContinueLearningCard({
    super.key,
    required this.title,
    required this.imagePath,
    required this.progress,
    required this.lastWatched,
  });

  @override
  Widget build(BuildContext context) {
    final percentage = (progress * 100).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          // Course thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              imagePath,
              width: 105,
              height: 105,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 105,
                  height: 105,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xff1557D6),
                        Color(0xff3FA9F5),
                      ],
                    ),
                  ),
                  child: const Icon(
                    Icons.play_circle_fill,
                    color: Colors.white,
                    size: 42,
                  ),
                );
              },
            ),
          ),

          const SizedBox(width: 14),

          // Course information
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xff101828),
                          height: 1.2,
                        ),
                      ),
                    ),

                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.more_vert,
                        color: Color(0xff667085),
                      ),
                      onSelected: (value) {},
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: "remove",
                          child: Text("Remove"),
                        ),
                        PopupMenuItem(
                          value: "details",
                          child: Text("Course details"),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Progress bar
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: const Color(0xffE5E7EB),
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(
                            Color(0xff1557D6),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    Text(
                      "$percentage% Complete",
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xff667085),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 16,
                      color: Color(0xff667085),
                    ),

                    const SizedBox(width: 5),

                    Expanded(
                      child: Text(
                        "Last watched: $lastWatched",
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xff667085),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Continue button
                    ElevatedButton(
                      onPressed: () {
                        // Course player will be connected here later.
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff1557D6),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        "Continue",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}