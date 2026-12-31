import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

class UserSessionDoc {
  final UserProfile? profile;
  final bool emailVerified;
  final bool profileCompleted;

  const UserSessionDoc({
    required this.profile,
    required this.emailVerified,
    required this.profileCompleted,
  });
}

class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    return _firestore.collection('users').doc(uid);
  }

  /// Ambil data sesi user termasuk status verifikasi & kelengkapan profil.
  Future<UserSessionDoc?> getUserSessionData(String uid) async {
    final snapshot = await _userDoc(uid).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;

    final emailVerified = data['email_verified'] == true;
    // Dokumen lama tanpa field `profile_completed` tetap dianggap sudah lengkap.
    final profileCompleted = data['profile_completed'] != false;

    if (!profileCompleted) {
      return UserSessionDoc(
        profile: null,
        emailVerified: emailVerified,
        profileCompleted: false,
      );
    }

    final profile = UserProfile.fromMap(data);
    return UserSessionDoc(
      profile: profile.uid.isEmpty ? profile.copyWith(uid: uid) : profile,
      emailVerified: emailVerified,
      profileCompleted: true,
    );
  }

  /// Ambil profil lengkap dari `users/{uid}`. Null jika belum ada / belum lengkap.
  Future<UserProfile?> getUserProfile(String uid) async {
    final session = await getUserSessionData(uid);
    return session?.profile;
  }

  /// Buat atau lengkapi dokumen profil setelah verifikasi email & setup profil.
  Future<void> createUserProfile(UserProfile profile) async {
    await _userDoc(profile.uid).set({
      ...profile.toMap(),
      'profile_completed': true,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Simpan perubahan profil tanpa menimpa field lain seperti `created_at`.
  Future<void> saveUserProfile(UserProfile profile) async {
    await _userDoc(profile.uid).set({
      ...profile.toMap(),
      'profile_completed': true,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Simpan status verifikasi email setelah OTP awal lolos (bisa dipanggil sebelum Setup Profile).
  Future<void> markEmailVerified({
    required String uid,
    required String email,
    required bool profileCompleted,
  }) async {
    final updates = <String, dynamic>{
      'uid': uid,
      'email': email.trim(),
      'email_verified': true,
      'updated_at': FieldValue.serverTimestamp(),
    };
    if (!profileCompleted) {
      updates['profile_completed'] = false;
    }
    await _userDoc(uid).set(updates, SetOptions(merge: true));
  }

  /// Simpan email baru setelah terverifikasi oleh Firebase Auth.
  Future<void> syncVerifiedEmail({
    required String uid,
    required String newEmail,
  }) async {
    await _userDoc(uid).set({
      'email': newEmail.trim(),
      'email_verified': true,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Simpan preferensi bahasa (`id` / `en`) atau satuan gula (`gram` / `sdt`).
  Future<void> updatePreferences({
    required String uid,
    AppLanguage? language,
    SugarUnit? unitDisplay,
  }) async {
    final updates = <String, dynamic>{
      'updated_at': FieldValue.serverTimestamp(),
    };
    if (language != null) updates['language'] = language.name;
    if (unitDisplay != null) updates['unit_display'] = unitDisplay.name;

    await _userDoc(uid).set(updates, SetOptions(merge: true));
  }

  /// Menghapus seluruh data milik pengguna di Firestore (riwayat scan, riwayat chat, dan profil).
  Future<void> deleteAllUserData(String uid) async {
    if (uid.trim().isEmpty) return;

    await _deleteCollectionInBatches(_userDoc(uid).collection('scan_history'));
    await _deleteCollectionInBatches(_userDoc(uid).collection('chat_sessions'));
    await _userDoc(uid).delete();
  }

  Future<void> _deleteCollectionInBatches(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    const batchLimit = 300;
    while (true) {
      final snapshot = await collection.limit(batchLimit).get();
      if (snapshot.docs.isEmpty) break;

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (snapshot.docs.length < batchLimit) break;
    }
  }
}
