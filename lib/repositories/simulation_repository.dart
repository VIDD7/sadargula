import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/drink_simulation.dart';

class SimulationRepository {
  SimulationRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  // Akses instance Firestore secara lazy agar aman saat dipakai di unit test
  FirebaseFirestore get _db =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  /// Ambil riwayat simulasi milik user dari `users/{uid}/scan_history` (terbaru di atas).
  Future<List<DrinkSimulation>> fetchHistory(
    String uid, {
    int limit = 50,
  }) async {
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .collection('scan_history')
        .orderBy('created_at', descending: true)
        .limit(limit)
        .get();

    final results = <DrinkSimulation>[];
    for (final doc in snapshot.docs) {
      final item = DrinkSimulation.fromMap(doc.data());
      results.add(item.id.isEmpty ? item.copyWith(id: doc.id) : item);
    }
    return results;
  }

  /// Simpan satu hasil simulasi (snapshot teks/angka tanpa foto).
  Future<DrinkSimulation> saveSimulation({
    required String uid,
    required DrinkSimulation drink,
  }) async {
    final id = drink.id.isNotEmpty
        ? drink.id
        : 'sim-${DateTime.now().millisecondsSinceEpoch}';
    final saved = drink.id == id ? drink : drink.copyWith(id: id);

    await _db
        .collection('users')
        .doc(uid)
        .collection('scan_history')
        .doc(id)
        .set(saved.toMap());

    return saved;
  }

  /// Hapus satu riwayat simulasi dari Firestore.
  Future<void> deleteSimulation({
    required String uid,
    required String simulationId,
  }) async {
    await _db
        .collection('users')
        .doc(uid)
        .collection('scan_history')
        .doc(simulationId)
        .delete();
  }
}
