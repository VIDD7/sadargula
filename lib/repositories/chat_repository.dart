import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/chat_models.dart';

typedef LocalDirectoryProvider = Future<Directory> Function();

/// Menyimpan dan memuat riwayat sesi chat AI per akun (`uid`).
///
/// Menggunakan penyimpanan lokal JSON (instan & bekerja offline/saat keluar app)
/// sekaligus sinkronisasi Cloud Firestore (`users/{uid}/chat_sessions`) secara aman.
class ChatRepository {
  ChatRepository({
    FirebaseFirestore? firestore,
    LocalDirectoryProvider? localDirectoryProvider,
    this.enableCloudSync = true,
  }) : _firestoreOverride = firestore,
       _localDirectoryProvider =
           localDirectoryProvider ?? getApplicationDocumentsDirectory;

  final FirebaseFirestore? _firestoreOverride;
  final LocalDirectoryProvider _localDirectoryProvider;
  final bool enableCloudSync;

  FirebaseFirestore get _db =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  String _safeUid(String uid) =>
      uid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  Future<File> _localFile(String uid) async {
    final dir = await _localDirectoryProvider();
    return File('${dir.path}/chat_sessions_${_safeUid(uid)}.json');
  }

  /// Muat seluruh sesi chat aktif (<= 30 hari) milik akun `uid`, terbaru di atas.
  Future<List<ChatSession>> fetchSessions(String uid, {int limit = 30}) async {
    if (uid.trim().isEmpty) return const [];

    final mergedById = <String, ChatSession>{};

    // 1. Baca riwayat lokal terlebih dahulu agar cepat & tetap jalan walau offline
    final localSessions = await _readLocalSessions(uid);
    for (final session in localSessions) {
      if (!session.isExpired && session.id.isNotEmpty) {
        mergedById[session.id] = session;
      }
    }

    // 2. Gabungkan dengan Cloud Firestore bila sinkronisasi aktif
    if (enableCloudSync) {
      try {
        final snapshot = await _db
            .collection('users')
            .doc(uid)
            .collection('chat_sessions')
            .orderBy('updated_at', descending: true)
            .limit(limit)
            .get();

        for (final doc in snapshot.docs) {
          final parsed = ChatSession.fromMap(doc.data());
          final session = parsed.id.isEmpty
              ? parsed.copyWith(id: doc.id)
              : parsed;
          if (session.isExpired) continue;

          final existing = mergedById[session.id];
          if (existing == null ||
              session.updatedAt.isAfter(existing.updatedAt) ||
              session.messages.length > existing.messages.length) {
            mergedById[session.id] = session;
          }
        }
      } catch (e) {
        // Tetap gunakan riwayat lokal jika aturan cloud/jaringan belum tersedia
        debugPrint('[CHAT CLOUD LOAD SKIP] $e');
      }
    }

    final sorted = mergedById.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final trimmed = sorted.take(limit).toList();

    // Rapikan cache lokal agar sesi kedaluwarsa terhapus otomatis
    await _writeLocalSessions(uid, trimmed);
    return trimmed;
  }

  /// Simpan atau perbarui satu sesi chat (lokal + Cloud Firestore).
  Future<void> saveSession({
    required String uid,
    required ChatSession session,
  }) async {
    if (uid.trim().isEmpty || session.id.isEmpty) return;

    final existing = await _readLocalSessions(uid);
    final updated = <ChatSession>[
      session,
      for (final item in existing)
        if (item.id != session.id && !item.isExpired) item,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    await _writeLocalSessions(uid, updated);

    if (enableCloudSync) {
      try {
        await _db
            .collection('users')
            .doc(uid)
            .collection('chat_sessions')
            .doc(session.id)
            .set(session.toMap());
      } catch (e) {
        debugPrint('[CHAT CLOUD SAVE SKIP] $e');
      }
    }
  }

  /// Hapus satu sesi chat dari penyimpanan lokal & Cloud Firestore.
  Future<void> deleteSession({
    required String uid,
    required String sessionId,
  }) async {
    if (uid.trim().isEmpty || sessionId.isEmpty) return;

    final existing = await _readLocalSessions(uid);
    final remaining = existing.where((item) => item.id != sessionId).toList();
    await _writeLocalSessions(uid, remaining);

    if (enableCloudSync) {
      try {
        await _db
            .collection('users')
            .doc(uid)
            .collection('chat_sessions')
            .doc(sessionId)
            .delete();
      } catch (e) {
        debugPrint('[CHAT CLOUD DELETE SKIP] $e');
      }
    }
  }

  Future<List<ChatSession>> _readLocalSessions(String uid) async {
    try {
      final file = await _localFile(uid);
      if (!await file.exists()) return const [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final sessions = <ChatSession>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          sessions.add(ChatSession.fromMap(item));
        }
      }
      return sessions;
    } catch (e) {
      debugPrint('[CHAT LOCAL READ ERROR] $e');
      return const [];
    }
  }

  Future<void> _writeLocalSessions(
    String uid,
    List<ChatSession> sessions,
  ) async {
    try {
      final file = await _localFile(uid);
      final encoded = jsonEncode(sessions.map((s) => s.toMap()).toList());
      await file.writeAsString(encoded, flush: true);
    } catch (e) {
      debugPrint('[CHAT LOCAL WRITE ERROR] $e');
    }
  }
}
