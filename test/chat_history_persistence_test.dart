import 'package:flutter_test/flutter_test.dart';
import 'package:sadargula/core/utils/aha_calculator.dart';
import 'package:sadargula/models/chat_models.dart';
import 'package:sadargula/models/drink_simulation.dart';
import 'package:sadargula/models/user_profile.dart';
import 'package:sadargula/providers/app_state.dart';
import 'package:sadargula/repositories/auth_repository.dart';
import 'package:sadargula/repositories/chat_repository.dart';
import 'package:sadargula/repositories/simulation_repository.dart';
import 'package:sadargula/services/api_service.dart';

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
  }) async => session!;

  @override
  Future<void> logout() async {
    session = null;
  }

  bool deleteCalled = false;

  @override
  bool get currentUserUsesPassword => true;

  @override
  Future<bool> deleteAccount({
    String? currentPassword,
    AppLanguage language = AppLanguage.id,
  }) async {
    deleteCalled = true;
    session = null;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSimulationRepository extends SimulationRepository {
  @override
  Future<List<DrinkSimulation>> fetchHistory(
    String uid, {
    int limit = 50,
  }) async => const [];
}

class _FakeChatRepository extends ChatRepository {
  final Map<String, List<ChatSession>> store = {};
  final List<String> autoDeletedExpiredIds = [];

  @override
  Future<List<ChatSession>> fetchSessions(
    String uid, {
    int limit = 30,
  }) async {
    final all = List<ChatSession>.from(store[uid] ?? const []);
    final active = <ChatSession>[];
    for (final s in all) {
      if (s.isExpired) {
        autoDeletedExpiredIds.add(s.id);
      } else {
        active.add(s);
      }
    }
    store[uid] = active;
    active.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return active.take(limit).toList();
  }

  @override
  Future<void> saveSession({
    required String uid,
    required ChatSession session,
  }) async {
    final list = store.putIfAbsent(uid, () => []);
    list.removeWhere((item) => item.id == session.id);
    list.insert(0, session);
  }

  @override
  Future<void> deleteSession({
    required String uid,
    required String sessionId,
  }) async {
    store[uid]?.removeWhere((item) => item.id == sessionId);
  }
}

class _FakeApiService extends ApiService {
  @override
  Future<ChatApiResult> sendChat({
    required String message,
    required List<ChatMessage> history,
    required UserProfile user,
    required AhaLimitResult ahaLimit,
    DrinkSimulation? activeDrink,
  }) async {
    return ChatApiResult(
      reply: 'Balasan AI untuk: $message',
      mode: 'llm_api',
      guardrailTriggered: false,
      disclaimer: '',
    );
  }
}

UserProfile _makeUser(String uid) => UserProfile(
  uid: uid,
  email: '$uid@example.com',
  emailVerified: true,
  name: 'User $uid',
  birthDate: DateTime(2002, 5, 10),
  gender: Gender.male,
  weightKg: 65,
  language: AppLanguage.id,
  unitDisplay: SugarUnit.gram,
);

void main() {
  test('Riwayat chat AI tersimpan ke Firestore, dimuat ulang saat buka app, dan sesi >30 hari terhapus otomatis', () async {
    final user = _makeUser('uid-chat-1');
    final authRepo = _FakeAuthRepository()
      ..session = AuthSessionResult(
        uid: user.uid,
        email: user.email,
        emailVerified: true,
        profile: user,
      );
    final chatRepo = _FakeChatRepository();

    // Sisipkan 1 sesi lama (> 30 hari) untuk memastikan auto-delete berjalan
    final oldTime = DateTime.now().subtract(const Duration(days: 35));
    chatRepo.store[user.uid] = [
      ChatSession(
        id: 'chat-expired-1',
        title: 'Chat lama 35 hari lalu',
        createdAt: oldTime,
        updatedAt: oldTime,
        messages: [
          ChatMessage(
            id: 'm1',
            role: ChatRole.user,
            text: 'Lama',
            createdAt: oldTime,
          ),
        ],
      ),
    ];

    final state1 = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: chatRepo,
    );

    await state1.initializeAuth();
    // Sesi > 30 hari harus langsung terhapus otomatis dari Firestore
    expect(chatRepo.autoDeletedExpiredIds, contains('chat-expired-1'));
    expect(state1.validChatSessions, isEmpty);

    await state1.sendChatMessage('Berapa batas gula harian saya?');
    expect(state1.validChatSessions.length, 1);
    expect(state1.validChatSessions.first.messages.length, 2);

    // Simulasikan keluar aplikasi & buka ulang dengan AppState baru
    final state2 = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: chatRepo,
    );

    await state2.initializeAuth();
    expect(state2.validChatSessions.length, 1);
    expect(
      state2.validChatSessions.first.title,
      'Berapa batas gula harian saya?',
    );
    expect(state2.validChatSessions.first.messages.length, 2);

    // Hapus sesi manual harus ikut menghapus dari Firestore
    final sessionId = state2.validChatSessions.first.id;
    state2.deleteChatSession(sessionId);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(chatRepo.store[user.uid], isEmpty);
  });

  test('Logout membersihkan riwayat chat di layar dan mengisolasi antar akun', () async {
    final userA = _makeUser('uid-a');
    final userB = _makeUser('uid-b');
    final authRepo = _FakeAuthRepository()
      ..session = AuthSessionResult(
        uid: userA.uid,
        email: userA.email,
        emailVerified: true,
        profile: userA,
      );
    final chatRepo = _FakeChatRepository();

    final state = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: chatRepo,
    );

    await state.initializeAuth();
    await state.sendChatMessage('Pertanyaan akun A');
    expect(state.validChatSessions.length, 1);

    await state.logout();
    expect(state.validChatSessions, isEmpty);

    // Login sebagai akun B tidak boleh melihat chat akun A
    authRepo.session = AuthSessionResult(
      uid: userB.uid,
      email: userB.email,
      emailVerified: true,
      profile: userB,
    );
    await state.login(email: userB.email, password: 'secret');
    expect(state.validChatSessions, isEmpty);

    // Login kembali sebagai akun A -> riwayat chat akun A muncul kembali dari Firestore
    await state.logout();
    authRepo.session = AuthSessionResult(
      uid: userA.uid,
      email: userA.email,
      emailVerified: true,
      profile: userA,
    );
    await state.login(email: userA.email, password: 'secret');
    expect(state.validChatSessions.length, 1);
    expect(state.validChatSessions.first.title, 'Pertanyaan akun A');
  });

  test('deleteAccount menghapus sesi aktif dan membersihkan seluruh state lokal', () async {
    final user = _makeUser('uid-del');
    final authRepo = _FakeAuthRepository()
      ..session = AuthSessionResult(
        uid: user.uid,
        email: user.email,
        emailVerified: true,
        profile: user,
      );
    final chatRepo = _FakeChatRepository();

    final state = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: chatRepo,
    );

    await state.initializeAuth();
    await state.sendChatMessage('Tes sebelum hapus akun');
    expect(state.isLoggedIn, isTrue);
    expect(state.validChatSessions.length, 1);

    final deleted = await state.deleteAccount(currentPassword: 'secret123');
    expect(deleted, isTrue);
    expect(authRepo.deleteCalled, isTrue);
    expect(state.isLoggedIn, isFalse);
    expect(state.validChatSessions, isEmpty);
    expect(state.history, isEmpty);
  });
}
