class UserModel {
  final String uid;
  final String name;
  final String email;
  final int credits;
  final String role;
  final String bio;
  final List<String> skillsToTeach;
  final List<String> skillsToLearn;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.credits = 0,
    this.role = "Learner",
    this.bio = "",
    this.skillsToTeach = const [],
    this.skillsToLearn = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      "uid": uid,
      "name": name,
      "email": email,
      "credits": credits,
      "role": role,
      "bio": bio,
      "skillsToTeach": skillsToTeach,
      "skillsToLearn": skillsToLearn,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map["uid"] ?? "",
      name: map["name"] ?? "",
      email: map["email"] ?? "",
      credits: map["credits"] ?? 0,
      role: map["role"] ?? "Learner",
      bio: map["bio"] ?? "",
      skillsToTeach: List<String>.from(
        map["skillsToTeach"] ?? [],
      ),
      skillsToLearn: List<String>.from(
        map["skillsToLearn"] ?? [],
      ),
    );
  }

  UserModel copyWith({
    String? name,
    String? email,
    int? credits,
    String? role,
    String? bio,
    List<String>? skillsToTeach,
    List<String>? skillsToLearn,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      credits: credits ?? this.credits,
      role: role ?? this.role,
      bio: bio ?? this.bio,
      skillsToTeach: skillsToTeach ?? this.skillsToTeach,
      skillsToLearn: skillsToLearn ?? this.skillsToLearn,
    );
  }
}