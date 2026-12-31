import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../models/chat_models.dart';

/// Menyimpan, memuat, dan membersihkan otomatis (retensi 30 hari) riwayat chat AI
/// langsung di Cloud Firestore (`users/{uid}/chat_sessions/{sessionId}`).
///
/// SDK Cloud Firestore di Android/iOS sudah memiliki cache lokal & dukungan offline
/// bawaan, sehingga tidak perlu duplikasi file JSON manual di perangkat.
class ChatRepository {
  ChatRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  // Akses instance Firestore secara lazy agar aman saat dipakai di unit test
  FirebaseFirestore get _db =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _sessionsRef(String uid) {
    return _db.collection('users').doc(uid).collection('chat_sessions');
  }

  /// Ambil sesi chat milik user dari `users/{uid}/chat_sessions` (terbaru di atas).
  /// Sesi yang melewati batas retensi 30 hari otomatis dihapus dari Cloud Firestore.
  Future<List<ChatSession>> fetchSessions(
    String uid, {
    int limit = 30,
  }) async {
    if (uid.trim().isEmpty) return const [];

    final snapshot = await _sessionsRef(
      uid,
    ).orderBy('updated_at', descending: true).limit(limit).get();

    final activeSessions = <ChatSession>[];
    final expiredIds = <String>[];

    for (final doc in snapshot.docs) {
      final parsed = ChatSession.fromMap(doc.data());
      final session = parsed.id.isEmpty ? parsed.copyWith(id: doc.id) : parsed;
      if (session.isExpired) {
        expiredIds.add(doc.id);
      } else {
        activeSessions.add(session);
      }
    }

    // Hapus otomatis dokumen kedaluwarsa (> 30 hari) di Cloud Firestore
    if (expiredIds.isNotEmpty) {
      await _deleteExpiredDocs(uid, expiredIds);
    }

    return activeSessions;
  }

  /// Simpan atau perbarui satu sesi chat ke Cloud Firestore.
  /// Menyertakan field `expires_at` (Timestamp +30 hari) yang siap dipakai Firestore TTL Policy.
  Future<void> saveSession({
    required String uid,
    required ChatSession session,
  }) async {
    if (uid.trim().isEmpty || session.id.isEmpty) return;

    final expiresAt = session.updatedAt.add(
      const Duration(days: AppConstants.chatRetentionDays),
    );

    await _sessionsRef(uid).doc(session.id).set({
      ...session.toMap(),
      'expires_at': Timestamp.fromDate(expiresAt.toUtc()),
    });
  }

  /// Hapus satu sesi chat dari Cloud Firestore.
  Future<void> deleteSession({
    required String uid,
    required String sessionId,
  }) async {
    if (uid.trim().isEmpty || sessionId.isEmpty) return;
    await _sessionsRef(uid).doc(sessionId).delete();
  }

  Future<void> _deleteExpiredDocs(String uid, List<String> expiredIds) async {
    try {
      final batch = _db.batch();
      final col = _sessionsRef(uid);
      for (final id in expiredIds) {
        batch.delete(col.doc(id));
      }
      await batch.commit();
    } catch (e) {
      // Jangan blokir pemuatan chat aktif jika pembersihan batch sementara gagal
      debugPrint('[FIRESTORE CHAT EXPIRED CLEANUP ERROR] $e');
    }
  }
}
