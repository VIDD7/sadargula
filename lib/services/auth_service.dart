import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_profile.dart';

class AuthException implements Exception {
  final String code;
  final String message;

  const AuthException(this.code, this.message);

  @override
  String toString() => message;
}

class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  /// Web OAuth Client ID (client_type: 3) dari google-services.json agar Android
  /// Credential Manager mengembalikan ID Token yang valid untuk Firebase Auth.
  static const String _googleServerClientId =
      '967892163863-1bjni0ob168i3gcn06gsq1i21vtqnkro.apps.googleusercontent.com';

  static Future<void>? _googleInitFuture;

  final FirebaseAuth _auth;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<void> _ensureGoogleInitialized() {
    return _googleInitFuture ??= GoogleSignIn.instance.initialize(
      serverClientId: _googleServerClientId,
    );
  }

  /// Masuk menggunakan akun Google melalui Credential Manager lalu tukar ID Token ke Firebase Auth.
  /// Mengembalikan `null` jika pengguna membatalkan pemilih akun Google.
  Future<UserCredential?> signInWithGoogle({
    AppLanguage language = AppLanguage.id,
  }) async {
    final isId = language == AppLanguage.id;
    try {
      await _ensureGoogleInitialized();
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw AuthException(
          'missing-google-id-token',
          isId
              ? 'Token autentikasi Google tidak ditemukan. Coba lagi.'
              : 'Google authentication token is missing. Please try again.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      return await _auth.signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw AuthException(
        'google-sign-in-${e.code.name}',
        isId
            ? 'Gagal masuk dengan Google (${e.code.name}). Pastikan akun Google aktif di perangkat.'
            : 'Google sign-in failed (${e.code.name}). Check your Google account on this device.',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, _mapAuthError(e.code, language));
    }
  }

  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
    AppLanguage language = AppLanguage.id,
  }) async {
    try {
      return await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, _mapAuthError(e.code, language));
    }
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
    AppLanguage language = AppLanguage.id,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, _mapAuthError(e.code, language));
    }
  }

  Future<void> signOut() async {
    if (_googleInitFuture != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Abaikan bila sesi Google belum aktif atau berjalan di test environment.
      }
    }
    await _auth.signOut();
  }

  Future<void> sendPasswordResetEmail({
    required String email,
    AppLanguage language = AppLanguage.id,
  }) async {
    try {
      await _auth.setLanguageCode(language == AppLanguage.id ? 'id' : 'en');
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, _mapAuthError(e.code, language));
    }
  }

  /// Kirim tautan verifikasi ke email baru. Email akun baru berubah setelah tautan diklik.
  Future<void> requestEmailChange({
    required String currentPassword,
    required String newEmail,
    AppLanguage language = AppLanguage.id,
  }) async {
    final user = _auth.currentUser;
    final currentEmail = user?.email;
    if (user == null || currentEmail == null) {
      throw AuthException(
        'no-current-user',
        language == AppLanguage.id
            ? 'Sesi login tidak ditemukan. Silakan masuk kembali.'
            : 'No active session found. Please sign in again.',
      );
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: currentEmail,
        password: currentPassword,
      );
      await _auth.setLanguageCode(language == AppLanguage.id ? 'id' : 'en');
      await user.reauthenticateWithCredential(credential);
      await user.verifyBeforeUpdateEmail(newEmail.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, _mapAuthError(e.code, language));
    }
  }

  /// Muat ulang data user dari Firebase Auth untuk mendeteksi email baru yang sudah diklik.
  Future<User?> reloadCurrentUser({
    AppLanguage language = AppLanguage.id,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      await user.reload();
      return _auth.currentUser;
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, _mapAuthError(e.code, language));
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    AppLanguage language = AppLanguage.id,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw AuthException(
        'no-current-user',
        language == AppLanguage.id
            ? 'Sesi login tidak ditemukan. Silakan masuk kembali.'
            : 'No active session found. Please sign in again.',
      );
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.code, _mapAuthError(e.code, language));
    }
  }

  String _mapAuthError(String code, AppLanguage language) {
    final isId = language == AppLanguage.id;
    switch (code) {
      case 'invalid-email':
        return isId ? 'Format email tidak valid.' : 'Invalid email format.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return isId
            ? 'Email atau kata sandi salah.'
            : 'Incorrect email or password.';
      case 'email-already-in-use':
        return isId
            ? 'Email ini sudah digunakan oleh akun lain.'
            : 'This email is already in use by another account.';
      case 'weak-password':
        return isId
            ? 'Kata sandi terlalu lemah (minimal 6 karakter).'
            : 'Password is too weak (minimum 6 characters).';
      case 'user-disabled':
        return isId
            ? 'Akun ini telah dinonaktifkan.'
            : 'This account has been disabled.';
      case 'too-many-requests':
        return isId
            ? 'Terlalu banyak percobaan. Coba beberapa saat lagi.'
            : 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return isId
            ? 'Koneksi internet bermasalah. Periksa jaringanmu.'
            : 'Network error. Please check your connection.';
      case 'requires-recent-login':
      case 'user-token-expired':
        return isId
            ? 'Sesi perlu diperbarui. Silakan keluar lalu masuk kembali.'
            : 'Session needs refresh. Please sign out and sign in again.';
      case 'operation-not-allowed':
        return isId
            ? 'Operasi ini belum diaktifkan di konfigurasi Firebase Auth.'
            : 'This operation is not enabled in Firebase Auth.';
      default:
        return isId
            ? 'Gagal memproses autentikasi ($code).'
            : 'Authentication failed ($code).';
    }
  }
}
