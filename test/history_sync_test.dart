import 'package:flutter_test/flutter_test.dart';
import 'package:sadargula/models/drink_simulation.dart';
import 'package:sadargula/models/user_profile.dart';
import 'package:sadargula/providers/app_state.dart';
import 'package:sadargula/repositories/auth_repository.dart';
import 'package:sadargula/repositories/simulation_repository.dart';

class _FakeAuthRepository implements AuthRepository {
  AuthSessionResult? session;

  @override
  bool get hasActiveSession => session != null;

  @override
  String? get currentUid => session?.uid;

  @override
  String? get currentEmail => session?.email;

  @override
  Future<AuthSessionResult?> restoreSession() async => session;

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    AppLanguage language = AppLanguage.id,
  }) async {
    return session!;
  }

  @override
  Future<void> logout() async {
    session = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSimulationRepository extends SimulationRepository {
  final Map<String, List<DrinkSimulation>> store = {};
  bool failNextDelete = false;
  Map<String, dynamic>? lastSavedMap;

  @override
  Future<List<DrinkSimulation>> fetchHistory(
    String uid, {
    int limit = 50,
  }) async {
    final list = List<DrinkSimulation>.from(store[uid] ?? const []);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.take(limit).toList();
  }

  @override
  Future<DrinkSimulation> saveSimulation({
    required String uid,
    required DrinkSimulation drink,
  }) async {
    final list = store.putIfAbsent(uid, () => []);
    list.removeWhere((item) => item.id == drink.id);
    list.insert(0, drink);
    lastSavedMap = drink.toMap();
    return drink;
  }

  @override
  Future<void> deleteSimulation({
    required String uid,
    required String simulationId,
  }) async {
    if (failNextDelete) {
      failNextDelete = false;
      throw Exception('Simulated network error');
    }
    store[uid]?.removeWhere((item) => item.id == simulationId);
  }
}

UserProfile _makeUser(String uid) {
  return UserProfile(
    uid: uid,
    email: '$uid@example.com',
    emailVerified: true,
    name: 'Tester $uid',
    birthDate: DateTime(2002, 5, 10),
    gender: Gender.male,
    weightKg: 65,
    language: AppLanguage.id,
    unitDisplay: SugarUnit.gram,
  );
}

DrinkSimulation _makeDrink(String id, String name, double sugarG, int minutesAgo) {
  return DrinkSimulation(
    id: id,
    name: name,
    servingSizeMl: 250,
    sugarG: sugarG,
    energyKcal: sugarG * 4,
    sodiumMg: 40,
    satFatG: 0,
    ingredients: const ['Air', 'Gula'],
    createdAt: DateTime.now().subtract(Duration(minutes: minutesAgo)),
  );
}

void main() {
  test('Login memuat riwayat asli per uid dari Firestore (tanpa data dummy)', () async {
    final authRepo = _FakeAuthRepository();
    final simRepo = _FakeSimulationRepository();
    simRepo.store['uid-1'] = [
      _makeDrink('sim-1', 'Teh Melati', 18, 20),
      _makeDrink('sim-2', 'Kopi Susu', 14, 5),
    ];

    final user = _makeUser('uid-1');
    authRepo.session = AuthSessionResult(
      uid: user.uid,
      email: user.email,
      profile: user,
      emailVerified: true,
    );

    final state = AppState(
      authRepository: authRepo,
      simulationRepository: simRepo,
    );

    // Sebelum login, riwayat mulai kosong (tidak memakai MockData)
    expect(state.history, isEmpty);

    await state.initializeAuth();

    expect(state.history.length, 2);
    expect(state.history.first.id, 'sim-2'); // terbaru di urutan teratas
    expect(state.activeResult?.id, 'sim-2');
    expect(state.compareFirstId, 'sim-2');
    expect(state.compareSecondId, 'sim-1');
  });

  test('commitSimulation menyimpan snapshot teks/angka ke Firestore tanpa foto', () async {
    final authRepo = _FakeAuthRepository();
    final simRepo = _FakeSimulationRepository();
    final user = _makeUser('uid-2');
    authRepo.session = AuthSessionResult(
      uid: user.uid,
      email: user.email,
      profile: user,
      emailVerified: true,
    );

    final state = AppState(
      authRepository: authRepo,
      simulationRepository: simRepo,
    );
    await state.initializeAuth();
    expect(state.history, isEmpty);

    await state.commitSimulation(_makeDrink('', 'Minuman Isotonik', 16, 0));

    expect(state.history.length, 1);
    expect(state.history.first.name, 'Minuman Isotonik');
    expect(simRepo.store['uid-2']?.length, 1);
    expect(simRepo.lastSavedMap, isNotNull);
    // Pastikan aturan privasi: tidak ada field foto yang disimpan ke Firestore
    expect(simRepo.lastSavedMap!.containsKey('photo_path'), isFalse);
    expect(simRepo.lastSavedMap!.containsKey('image_url'), isFalse);
  });

  test('deleteSimulation menghapus di Firestore dan rollback jika gagal', () async {
    final authRepo = _FakeAuthRepository();
    final simRepo = _FakeSimulationRepository();
    simRepo.store['uid-3'] = [
      _makeDrink('sim-a', 'Produk A', 20, 10),
      _makeDrink('sim-b', 'Produk B', 10, 5),
    ];
    final user = _makeUser('uid-3');
    authRepo.session = AuthSessionResult(
      uid: user.uid,
      email: user.email,
      profile: user,
      emailVerified: true,
    );

    final state = AppState(
      authRepository: authRepo,
      simulationRepository: simRepo,
    );
    await state.initializeAuth();

    // Uji rollback saat gagal di server
    simRepo.failNextDelete = true;
    final failed = await state.deleteSimulation('sim-b');
    expect(failed, isFalse);
    expect(state.history.length, 2);
    expect(state.historyError, isNotNull);

    // Uji hapus berhasil
    final deleted = await state.deleteSimulation('sim-b');
    expect(deleted, isTrue);
    expect(state.history.length, 1);
    expect(state.history.first.id, 'sim-a');
    expect(state.activeResult?.id, 'sim-a');
    expect(state.compareSecondId, isNull);
    expect(simRepo.store['uid-3']?.length, 1);
  });

  test('logout membersihkan riwayat dan akun baru tidak melihat data akun sebelumnya', () async {
    final authRepo = _FakeAuthRepository();
    final simRepo = _FakeSimulationRepository();
    simRepo.store['uid-4'] = [_makeDrink('sim-x', 'Soda Lemon', 27, 2)];
    simRepo.store['uid-5'] = [];

    final user4 = _makeUser('uid-4');
    authRepo.session = AuthSessionResult(
      uid: user4.uid,
      email: user4.email,
      profile: user4,
      emailVerified: true,
    );

    final state = AppState(
      authRepository: authRepo,
      simulationRepository: simRepo,
    );
    await state.initializeAuth();
    expect(state.history.length, 1);

    await state.logout();
    expect(state.history, isEmpty);
    expect(state.activeResult, isNull);
    expect(state.compareFirstId, isNull);
    expect(state.validChatSessions, isEmpty);
    expect(state.activeChat, isNull);

    // Login dengan akun lain yang belum punya riwayat -> harus tetap kosong
    final user5 = _makeUser('uid-5');
    authRepo.session = AuthSessionResult(
      uid: user5.uid,
      email: user5.email,
      profile: user5,
      emailVerified: true,
    );
    await state.login(email: user5.email, password: 'secret');
    expect(state.history, isEmpty);
    expect(simRepo.store['uid-4']?.length, 1);
  });
}
