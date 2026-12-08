import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class SkillService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  // ------------------------------------------------------------
  // GET USERS WHO TEACH A PARTICULAR SKILL
  // ------------------------------------------------------------

  Future<List<UserModel>> getUsersTeachingSkill(
    String skill,
  ) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot =
        await _firestore
            .collection('users')
            .where(
              'skillsToTeach',
              arrayContains: skill,
            )
            .get();

    return snapshot.docs
        .map(
          (doc) => UserModel.fromMap(doc.data()),
        )
        .toList();
  }

  // ------------------------------------------------------------
  // GET USERS WHO TEACH A SKILL, EXCLUDING CURRENT USER
  // ------------------------------------------------------------

  Future<List<UserModel>> getOtherUsersTeachingSkill({
    required String skill,
    required String currentUserId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot =
        await _firestore
            .collection('users')
            .where(
              'skillsToTeach',
              arrayContains: skill,
            )
            .get();

    return snapshot.docs
        .map(
          (doc) => UserModel.fromMap(doc.data()),
        )
        .where(
          (user) => user.uid != currentUserId,
        )
        .toList();
  }
}