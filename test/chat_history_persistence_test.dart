import 'dart:io';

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
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('sadargula_chat_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('Riwayat chat AI tetap tersimpan setelah aplikasi ditutup dan dibuka kembali', () async {
    final user = _makeUser('uid-chat-1');
    final authRepo = _FakeAuthRepository()
      ..session = AuthSessionResult(
        uid: user.uid,
        email: user.email,
        emailVerified: true,
        profile: user,
      );

    final chatRepo1 = ChatRepository(
      localDirectoryProvider: () async => tempDir,
      enableCloudSync: false,
    );

    final state1 = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: chatRepo1,
    );

    await state1.initializeAuth();
    await state1.sendChatMessage('Berapa batas gula harian saya?');

    expect(state1.validChatSessions.length, 1);
    expect(state1.validChatSessions.first.messages.length, 2);

    // Simulasikan keluar aplikasi & buka ulang dengan AppState baru
    final chatRepo2 = ChatRepository(
      localDirectoryProvider: () async => tempDir,
      enableCloudSync: false,
    );
    final state2 = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: chatRepo2,
    );

    await state2.initializeAuth();
    expect(state2.validChatSessions.length, 1);
    expect(
      state2.validChatSessions.first.title,
      'Berapa batas gula harian saya?',
    );
    expect(state2.validChatSessions.first.messages.length, 2);
    expect(
      state2.validChatSessions.first.messages.last.text,
      'Balasan AI untuk: Berapa batas gula harian saya?',
    );

    // Hapus sesi chat harus ikut menghapus dari penyimpanan
    final sessionId = state2.validChatSessions.first.id;
    state2.deleteChatSession(sessionId);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state3 = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: ChatRepository(
        localDirectoryProvider: () async => tempDir,
        enableCloudSync: false,
      ),
    );
    await state3.initializeAuth();
    expect(state3.validChatSessions, isEmpty);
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

    final state = AppState(
      apiService: _FakeApiService(),
      authRepository: authRepo,
      simulationRepository: _FakeSimulationRepository(),
      chatRepository: ChatRepository(
        localDirectoryProvider: () async => tempDir,
        enableCloudSync: false,
      ),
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

    // Login kembali sebagai akun A -> riwayat chat akun A muncul kembali!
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
}
