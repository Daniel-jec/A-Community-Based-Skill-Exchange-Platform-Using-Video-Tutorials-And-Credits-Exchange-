import 'package:flutter/material.dart';

class SearchBarWidget extends StatelessWidget {
  const SearchBarWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 62,

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),

      child: Row(
        children: [

          const SizedBox(width: 20),

          const Icon(
            Icons.search,
            size: 30,
            color: Colors.grey,
          ),

          const SizedBox(width: 15),

          const Expanded(
            child: TextField(
              decoration: InputDecoration(
                hintText: "Search skills, tutorials, videos...",
                border: InputBorder.none,
              ),
            ),
          ),

          Container(
            margin: const EdgeInsets.only(right: 10),

            decoration: BoxDecoration(
              color: const Color(0xff1565C0).withOpacity(.08),
              borderRadius: BorderRadius.circular(16),
            ),

            child: IconButton(
              onPressed: () {},

              icon: const Icon(
                Icons.tune,
                color: Color(0xff1565C0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}