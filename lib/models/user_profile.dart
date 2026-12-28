enum Gender { male, female }

enum AppLanguage { id, en }

enum SugarUnit { gram, sdt }

class UserProfile {
  final String uid;
  final String name;
  final String email;
  final bool emailVerified;
  final DateTime birthDate;
  final Gender gender;
  final double weightKg;
  final AppLanguage language;
  final SugarUnit unitDisplay;
  final String? photoPath; // path lokal/URL opsional

  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.emailVerified = false,
    required this.birthDate,
    required this.gender,
    required this.weightKg,
    this.language = AppLanguage.id,
    this.unitDisplay = SugarUnit.gram,
    this.photoPath,
  });

  UserProfile copyWith({
    String? uid,
    String? name,
    String? email,
    bool? emailVerified,
    DateTime? birthDate,
    Gender? gender,
    double? weightKg,
    AppLanguage? language,
    SugarUnit? unitDisplay,
    String? photoPath,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      birthDate: birthDate ?? this.birthDate,
      gender: gender ?? this.gender,
      weightKg: weightKg ?? this.weightKg,
      language: language ?? this.language,
      unitDisplay: unitDisplay ?? this.unitDisplay,
      photoPath: photoPath ?? this.photoPath,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'email_verified': emailVerified,
      'birth_date': birthDate.toIso8601String(),
      'gender': gender.name,
      'weight_kg': weightKg,
      'language': language.name,
      'unit_display': unitDisplay.name,
      'photo_path': photoPath,
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      uid: (map['uid'] ?? '') as String,
      name: (map['name'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      emailVerified: (map['email_verified'] ?? false) as bool,
      birthDate:
          DateTime.tryParse('${map['birth_date']}') ?? DateTime(2005, 1, 1),
      gender: Gender.values.firstWhere(
        (g) => g.name == map['gender'],
        orElse: () => Gender.male,
      ),
      weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 60.0,
      language: AppLanguage.values.firstWhere(
        (l) => l.name == map['language'],
        orElse: () => AppLanguage.id,
      ),
      unitDisplay: SugarUnit.values.firstWhere(
        (u) => u.name == map['unit_display'],
        orElse: () => SugarUnit.gram,
      ),
      photoPath: map['photo_path'] as String?,
    );
  }
}
