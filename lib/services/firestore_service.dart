import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Save user to Firestore
  Future<void> saveUser(UserModel user) async {
    await _firestore
        .collection("users")
        .doc(user.uid)
        .set(user.toMap());
  }

  /// Get user from Firestore
  Future<UserModel?> getUser(String uid) async {
    final doc = await _firestore
        .collection("users")
        .doc(uid)
        .get();

    if (!doc.exists) {
      return null;
    }

    return UserModel.fromMap(doc.data()!);
  }

  /// Update user
  Future<void> updateUser(UserModel user) async {
    await _firestore
        .collection("users")
        .doc(user.uid)
        .update(user.toMap());
  }
}