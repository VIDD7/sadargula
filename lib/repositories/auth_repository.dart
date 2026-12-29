import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

class AuthSessionResult {
  final String uid;
  final String email;
  final UserProfile? profile;
  final bool emailVerified;

  const AuthSessionResult({
    required this.uid,
    required this.email,
    required this.profile,
    required this.emailVerified,
  });

  bool get needsProfileSetup => profile == null;
}

class AuthRepository {
  AuthRepository({
    AuthService? authService,
    FirestoreService? firestoreService,
    ApiService? apiService,
  }) : _authService = authService ?? AuthService(),
       _firestoreService = firestoreService ?? FirestoreService(),
       _apiService = apiService ?? ApiService();

  final AuthService _authService;
  final FirestoreService _firestoreService;
  final ApiService _apiService;

  bool get hasActiveSession => _authService.currentUser != null;
  String? get currentUid => _authService.currentUser?.uid;
  String? get currentEmail => _authService.currentUser?.email;

  Future<AuthSessionResult?> restoreSession() async {
    final user = _authService.currentUser;
    if (user == null) return null;

    return _buildSessionResult(uid: user.uid, authEmail: user.email ?? '');
  }

  Future<AuthSessionResult> register({
    required String email,
    required String password,
    AppLanguage language = AppLanguage.id,
  }) async {
    final credential = await _authService.registerWithEmail(
      email: email,
      password: password,
      language: language,
    );
    final user = credential.user;
    if (user == null) {
      throw AuthException(
        'null-user',
        language == AppLanguage.id
            ? 'Akun berhasil dibuat, tetapi data sesi tidak ditemukan.'
            : 'Account created, but session data is unavailable.',
      );
    }

    return AuthSessionResult(
      uid: user.uid,
      email: user.email ?? email.trim(),
      profile: null,
      emailVerified: false,
    );
  }

  Future<AuthSessionResult> login({
    required String email,
    required String password,
    AppLanguage language = AppLanguage.id,
  }) async {
    final credential = await _authService.signInWithEmail(
      email: email,
      password: password,
      language: language,
    );
    final user = credential.user;
    if (user == null) {
      throw AuthException(
        'null-user',
        language == AppLanguage.id
            ? 'Login berhasil, tetapi data sesi tidak ditemukan.'
            : 'Sign-in succeeded, but session data is unavailable.',
      );
    }

    return _buildSessionResult(
      uid: user.uid,
      authEmail: user.email ?? email.trim(),
    );
  }

  Future<AuthSessionResult> _buildSessionResult({
    required String uid,
    required String authEmail,
  }) async {
    final doc = await _firestoreService.getUserSessionData(uid);
    if (doc == null) {
      return AuthSessionResult(
        uid: uid,
        email: authEmail,
        profile: null,
        emailVerified: false,
      );
    }

    final cleanAuthEmail = authEmail.trim();
    final profile = doc.profile;
    if (profile != null &&
        cleanAuthEmail.isNotEmpty &&
        cleanAuthEmail.toLowerCase() != profile.email.trim().toLowerCase()) {
      // Sinkron otomatis jika user selesai klik link ganti email saat app tertutup.
      await _firestoreService.syncVerifiedEmail(
        uid: uid,
        newEmail: cleanAuthEmail,
      );
      return AuthSessionResult(
        uid: uid,
        email: cleanAuthEmail,
        profile: profile.copyWith(email: cleanAuthEmail, emailVerified: true),
        emailVerified: true,
      );
    }

    return AuthSessionResult(
      uid: uid,
      email: cleanAuthEmail.isNotEmpty
          ? cleanAuthEmail
          : (profile?.email ?? ''),
      profile: profile,
      emailVerified: doc.emailVerified,
    );
  }

  Future<UserProfile> completeProfileSetup({
    required String uid,
    required String email,
    required bool emailVerified,
    required String name,
    required DateTime birthDate,
    required Gender gender,
    required double weightKg,
    required AppLanguage language,
    required SugarUnit unitDisplay,
  }) async {
    final profile = UserProfile(
      uid: uid,
      name: name.trim(),
      email: email.trim(),
      emailVerified: emailVerified,
      birthDate: birthDate,
      gender: gender,
      weightKg: weightKg,
      language: language,
      unitDisplay: unitDisplay,
    );
    await _firestoreService.createUserProfile(profile);
    return profile;
  }

  Future<void> saveProfile(UserProfile profile) {
    return _firestoreService.saveUserProfile(profile);
  }

  Future<void> markEmailVerified({
    required String uid,
    required String email,
    required bool profileCompleted,
  }) {
    return _firestoreService.markEmailVerified(
      uid: uid,
      email: email,
      profileCompleted: profileCompleted,
    );
  }

  Future<void> requestEmailChange({
    required String currentPassword,
    required String newEmail,
    AppLanguage language = AppLanguage.id,
  }) {
    return _authService.requestEmailChange(
      currentPassword: currentPassword,
      newEmail: newEmail,
      language: language,
    );
  }

  /// Kembalikan email baru jika Firebase Auth sudah menerapkan pergantian email.
  Future<String?> refreshVerifiedEmailChange({
    required String uid,
    required String previousEmail,
    AppLanguage language = AppLanguage.id,
  }) async {
    final user = await _authService.reloadCurrentUser(language: language);
    final updatedEmail = user?.email?.trim();
    if (updatedEmail == null || updatedEmail.isEmpty) return null;

    if (updatedEmail.toLowerCase() != previousEmail.trim().toLowerCase()) {
      await _firestoreService.syncVerifiedEmail(
        uid: uid,
        newEmail: updatedEmail,
      );
      return updatedEmail;
    }
    return null;
  }

  Future<void> updatePreferences({
    required String uid,
    AppLanguage? language,
    SugarUnit? unitDisplay,
  }) {
    return _firestoreService.updatePreferences(
      uid: uid,
      language: language,
      unitDisplay: unitDisplay,
    );
  }

  Future<void> sendPasswordReset({
    required String email,
    AppLanguage language = AppLanguage.id,
  }) async {
    try {
      await _apiService.sendPasswordResetEmail(
        email: email,
        language: language,
      );
      return;
    } on ApiException catch (e) {
      // Cooldown atau validasi email langsung diteruskan agar pesan tetap jelas.
      if (e.statusCode == 429 || e.statusCode == 422) {
        throw AuthException('password-reset-failed', e.message);
      }
      // Jika backend lokal mati atau SMTP belum dikonfigurasi, fallback ke Firebase bawaan.
    } catch (_) {
      // Fallback aman ke Firebase bawaan.
    }

    await _authService.sendPasswordResetEmail(
      email: email,
      language: language,
    );
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    AppLanguage language = AppLanguage.id,
  }) {
    return _authService.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      language: language,
    );
  }

  Future<void> logout() => _authService.signOut();
}
