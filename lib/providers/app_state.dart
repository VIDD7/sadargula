import 'package:flutter/foundation.dart';

import '../core/l10n/app_strings.dart';
import '../core/utils/aha_calculator.dart';
import '../mock/mock_data.dart';
import '../models/chat_models.dart';
import '../models/drink_simulation.dart';
import '../models/insight_article.dart';
import '../models/user_profile.dart';
import '../repositories/auth_repository.dart';
import '../repositories/chat_repository.dart';
import '../repositories/simulation_repository.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  AppState({
    ApiService? apiService,
    AuthRepository? authRepository,
    SimulationRepository? simulationRepository,
    ChatRepository? chatRepository,
  }) : _apiService = apiService ?? ApiService(),
       _authRepository = authRepository ?? AuthRepository(),
       _simulationRepository = simulationRepository ?? SimulationRepository(),
       _chatRepository = chatRepository ?? ChatRepository() {
    _user = MockData.initialUser();
    // Mulai kosong agar akun nyata tidak menampilkan data contoh
    _history = [];
    _articles = MockData.sampleArticles();
    _chatSessions = [];
  }

  final ApiService _apiService;
  final AuthRepository _authRepository;
  final SimulationRepository _simulationRepository;
  final ChatRepository _chatRepository;

  late UserProfile _user;
  late List<DrinkSimulation> _history;
  late List<InsightArticle> _articles;
  late List<ChatSession> _chatSessions;

  bool _isAuthInitialized = false;
  bool _isLoggedIn = false;
  bool _needsEmailVerification = false;
  bool _needsProfileSetup = false;
  String? _pendingAuthUid;
  String? _pendingAuthEmail;
  String? _pendingDisplayName;
  String? _authInitError;

  int _currentTabIndex = 0;
  int _historySubTab = 0; // 0: Riwayat Simulasi, 1: Bandingkan
  int _insightSubTab = 0; // 0: Materi, 1: Tanya AI

  DrinkSimulation? _pendingScan;
  DrinkSimulation? _activeResult;
  String? _compareFirstId;
  String? _compareSecondId;
  String? _activeChatId;

  bool _isLoadingHistory = false;
  String? _historyError;

  bool _isSendingChat = false;
  String? _lastChatMode;
  String? _lastChatError;

  // Getters
  UserProfile get user => _user;
  AppLanguage get lang => _user.language;
  SugarUnit get unit => _user.unitDisplay;
  AppStrings get strings => AppStrings(_user.language);

  AhaLimitResult get ahaLimit => AhaCalculator.calculateLimit(
    birthDate: _user.birthDate,
    gender: _user.gender,
  );

  List<DrinkSimulation> get history => List.unmodifiable(_history);
  List<InsightArticle> get articles => List.unmodifiable(_articles);
  List<ChatSession> get validChatSessions {
    final active = _chatSessions.where((s) => !s.isExpired).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return active;
  }

  bool get isAuthInitialized => _isAuthInitialized;
  bool get isLoggedIn => _isLoggedIn;
  bool get needsEmailVerification => _needsEmailVerification;
  bool get needsProfileSetup => _needsProfileSetup;
  bool get currentUserUsesPassword => _authRepository.currentUserUsesPassword;
  String? get pendingAuthEmail => _pendingAuthEmail;
  String? get pendingDisplayName => _pendingDisplayName;
  String? get authInitError => _authInitError;

  bool get _isSyncedWithFirebase =>
      _isLoggedIn &&
      !_needsEmailVerification &&
      !_needsProfileSetup &&
      _authRepository.hasActiveSession &&
      _authRepository.currentUid == _user.uid;

  int get currentTabIndex => _currentTabIndex;
  int get historySubTab => _historySubTab;
  int get insightSubTab => _insightSubTab;

  DrinkSimulation? get pendingScan => _pendingScan;
  DrinkSimulation? get activeResult => _activeResult;
  String? get compareFirstId => _compareFirstId;
  String? get compareSecondId => _compareSecondId;

  bool get isLoadingHistory => _isLoadingHistory;
  String? get historyError => _historyError;

  bool get isSendingChat => _isSendingChat;
  String? get lastChatMode => _lastChatMode;
  String? get lastChatError => _lastChatError;

  /// Menjaga activeResult dan pilihan Bandingkan tetap valid setelah riwayat berubah.
  void _syncHistorySelections() {
    if (_history.isEmpty) {
      _activeResult = null;
      _compareFirstId = null;
      _compareSecondId = null;
      return;
    }

    if (_activeResult == null || findHistoryById(_activeResult!.id) == null) {
      _activeResult = _history.first;
    }
    if (_compareFirstId == null || findHistoryById(_compareFirstId) == null) {
      _compareFirstId = _history.first.id;
    }

    if (_history.length < 2) {
      _compareSecondId = null;
      return;
    }

    final validSecond =
        _compareSecondId != null &&
        _compareSecondId != _compareFirstId &&
        findHistoryById(_compareSecondId) != null;
    if (!validSecond) {
      final other = _history.firstWhere(
        (item) => item.id != _compareFirstId,
        orElse: () => _history[1],
      );
      _compareSecondId = other.id;
    }
  }

  /// Muat ulang riwayat scan dari Cloud Firestore (`users/{uid}/scan_history`).
  Future<void> loadHistory({bool force = false}) async {
    if (!_isSyncedWithFirebase) return;
    if (_isLoadingHistory && !force) return;

    final targetUid = _user.uid;
    _isLoadingHistory = true;
    _historyError = null;
    notifyListeners();

    try {
      final items = await _simulationRepository.fetchHistory(targetUid);
      // Abaikan hasil jika user sudah logout/ganti akun saat request berjalan
      if (!_isSyncedWithFirebase || _user.uid != targetUid) return;
      _history = List<DrinkSimulation>.from(items);
      _syncHistorySelections();
    } catch (e) {
      if (!_isSyncedWithFirebase || _user.uid != targetUid) return;
      _historyError = lang == AppLanguage.id
          ? 'Riwayat gagal dimuat. Tarik ke bawah untuk coba lagi.'
          : 'Could not load scan history. Pull down to try again.';
      debugPrint('[FIRESTORE HISTORY LOAD ERROR] $e');
    } finally {
      _isLoadingHistory = false;
      notifyListeners();
    }
  }

  void clearHistoryError() {
    if (_historyError == null) return;
    _historyError = null;
    notifyListeners();
  }

  DrinkSimulation? findHistoryById(String? id) {
    if (id == null) return null;
    for (final item in _history) {
      if (item.id == id) return item;
    }
    return null;
  }

  ChatSession? get activeChat {
    if (_activeChatId == null) return null;
    for (final session in validChatSessions) {
      if (session.id == _activeChatId) return session;
    }
    return null;
  }

  /// Muat ulang riwayat sesi chat AI per akun (`uid`) dari Cloud Firestore.
  Future<void> loadChatHistory() async {
    final targetUid = _user.uid.trim();
    if (!_isSyncedWithFirebase || targetUid.isEmpty) return;

    try {
      final loaded = await _chatRepository.fetchSessions(targetUid);
      if (!_isSyncedWithFirebase || _user.uid.trim() != targetUid) return;
      _chatSessions = List<ChatSession>.from(loaded);
      if (_activeChatId != null &&
          !_chatSessions.any((s) => s.id == _activeChatId)) {
        _activeChatId = null;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[FIRESTORE CHAT LOAD ERROR] $e');
    }
  }

  Future<void> initializeAuth() async {
    _authInitError = null;
    try {
      final session = await _authRepository.restoreSession();
      _applyAuthSession(session);
      if (_isSyncedWithFirebase) {
        await Future.wait([loadHistory(), loadChatHistory()]);
      }
    } catch (e) {
      _authInitError = e.toString();
      _isLoggedIn = false;
      _needsEmailVerification = false;
      _needsProfileSetup = false;
      debugPrint('[AUTH INIT ERROR] $e');
    } finally {
      _isAuthInitialized = true;
      notifyListeners();
    }
  }

  void _applyAuthSession(AuthSessionResult? session) {
    if (session == null) {
      _isLoggedIn = false;
      _needsEmailVerification = false;
      _needsProfileSetup = false;
      _pendingAuthUid = null;
      _pendingAuthEmail = null;
      _pendingDisplayName = null;
      return;
    }

    _pendingAuthUid = session.uid;
    _pendingAuthEmail = session.email;
    _pendingDisplayName = session.suggestedName?.trim();

    if (session.profile != null) {
      _user = session.profile!;
      _needsProfileSetup = false;
      if (session.emailVerified) {
        _needsEmailVerification = false;
        _isLoggedIn = true;
        _pendingAuthUid = null;
        _pendingAuthEmail = null;
        _pendingDisplayName = null;
        _currentTabIndex = 0;
      } else {
        // Akun lama yang belum verifikasi email wajib verifikasi OTP dulu.
        _needsEmailVerification = true;
        _isLoggedIn = false;
      }
    } else {
      // Pastikan email & uid user langsung mencerminkan akun yang baru daftar (bukan data default)
      _user = _user.copyWith(
        uid: session.uid,
        email: session.email,
        emailVerified: session.emailVerified,
        name: (session.suggestedName ?? '').trim().isNotEmpty
            ? session.suggestedName!.trim()
            : '',
      );
      _needsProfileSetup = true;
      _needsEmailVerification = !session.emailVerified;
      _isLoggedIn = false;
    }
  }

  Future<void> login({required String email, required String password}) async {
    final session = await _authRepository.login(
      email: email,
      password: password,
      language: lang,
    );
    _applyAuthSession(session);
    notifyListeners();
    if (_isSyncedWithFirebase) {
      await Future.wait([loadHistory(force: true), loadChatHistory()]);
    }
  }

  /// Masuk dengan akun Google. Mengembalikan `false` jika pengguna membatalkan dialog.
  Future<bool> loginWithGoogle() async {
    final session = await _authRepository.loginWithGoogle(language: lang);
    if (session == null) return false;
    _applyAuthSession(session);
    notifyListeners();
    if (_isSyncedWithFirebase) {
      await Future.wait([loadHistory(force: true), loadChatHistory()]);
    }
    return true;
  }

  Future<void> register({
    required String email,
    required String password,
  }) async {
    final session = await _authRepository.register(
      email: email,
      password: password,
      language: lang,
    );
    _applyAuthSession(session);
    notifyListeners();
  }

  Future<void> completeProfileSetup({
    required String name,
    required DateTime birthDate,
    required Gender gender,
    required double weightKg,
    required AppLanguage language,
    required SugarUnit unitDisplay,
  }) async {
    final uid = _pendingAuthUid ?? _authRepository.currentUid;
    final email = _pendingAuthEmail ?? _authRepository.currentEmail;
    if (uid == null || email == null) {
      throw StateError(
        language == AppLanguage.id
            ? 'Sesi akun tidak ditemukan. Silakan masuk kembali.'
            : 'Account session not found. Please sign in again.',
      );
    }

    final saved = await _authRepository.completeProfileSetup(
      uid: uid,
      email: email,
      emailVerified: !_needsEmailVerification,
      name: name,
      birthDate: birthDate,
      gender: gender,
      weightKg: weightKg,
      language: language,
      unitDisplay: unitDisplay,
    );

    _user = saved;
    _pendingAuthUid = null;
    _pendingAuthEmail = null;
    _needsProfileSetup = false;
    _isLoggedIn = true;
    _currentTabIndex = 0;
    notifyListeners();
    if (_isSyncedWithFirebase) {
      await Future.wait([loadHistory(force: true), loadChatHistory()]);
    }
  }

  Future<void> requestEmailChange({
    required String currentPassword,
    required String newEmail,
  }) {
    return _authRepository.requestEmailChange(
      currentPassword: currentPassword,
      newEmail: newEmail,
      language: lang,
    );
  }

  Future<bool> checkEmailChangeVerified() async {
    final uid = _authRepository.currentUid ?? _user.uid;
    final updatedEmail = await _authRepository.refreshVerifiedEmailChange(
      uid: uid,
      previousEmail: _user.email,
      language: lang,
    );
    if (updatedEmail != null) {
      _user = _user.copyWith(email: updatedEmail, emailVerified: true);
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> sendPasswordReset(String email) {
    return _authRepository.sendPasswordReset(email: email, language: lang);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _authRepository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      language: lang,
    );
  }

  Future<void> logout() async {
    await _authRepository.logout();
    _clearSessionState();
  }

  /// Menghapus akun pengguna dan seluruh riwayatnya secara permanen.
  /// Mengembalikan `false` jika pengguna membatalkan konfirmasi Google.
  Future<bool> deleteAccount({String? currentPassword}) async {
    final deleted = await _authRepository.deleteAccount(
      currentPassword: currentPassword,
      language: lang,
    );
    if (!deleted) return false;
    _clearSessionState();
    return true;
  }

  void _clearSessionState() {
    _user = MockData.initialUser();
    _isLoggedIn = false;
    _needsEmailVerification = false;
    _needsProfileSetup = false;
    _pendingAuthUid = null;
    _pendingAuthEmail = null;
    _pendingDisplayName = null;
    _currentTabIndex = 0;
    _historySubTab = 0;
    _insightSubTab = 0;
    // Bersihkan riwayat sesi & chat agar data akun sebelumnya tidak terbaca akun berikutnya
    _history = [];
    _activeResult = null;
    _pendingScan = null;
    _compareFirstId = null;
    _compareSecondId = null;
    _isLoadingHistory = false;
    _historyError = null;
    _chatSessions = [];
    _activeChatId = null;
    _lastChatMode = null;
    _lastChatError = null;
    notifyListeners();
  }

  // Navigasi
  void setTab(int index) {
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    notifyListeners();
  }

  void setHistorySubTab(int index) {
    if (_historySubTab == index) return;
    _historySubTab = index;
    notifyListeners();
  }

  void setInsightSubTab(int index) {
    if (_insightSubTab == index) return;
    _insightSubTab = index;
    notifyListeners();
  }

  // Pengaturan Bahasa, Satuan, & Profil
  void setLanguage(AppLanguage language) {
    if (_user.language == language) return;
    _user = _user.copyWith(language: language);
    notifyListeners();
    if (_isSyncedWithFirebase) {
      _authRepository
          .updatePreferences(uid: _user.uid, language: language)
          .catchError((Object e) => debugPrint('[FIRESTORE LANG ERROR] $e'));
    }
  }

  void setSugarUnit(SugarUnit sugarUnit) {
    if (_user.unitDisplay == sugarUnit) return;
    _user = _user.copyWith(unitDisplay: sugarUnit);
    notifyListeners();
    if (_isSyncedWithFirebase) {
      _authRepository
          .updatePreferences(uid: _user.uid, unitDisplay: sugarUnit)
          .catchError((Object e) => debugPrint('[FIRESTORE UNIT ERROR] $e'));
    }
  }

  void updateProfile({
    String? name,
    String? email,
    bool? emailVerified,
    DateTime? birthDate,
    Gender? gender,
    double? weightKg,
    String? photoPath,
  }) {
    _user = _user.copyWith(
      name: name,
      email: email,
      emailVerified: emailVerified,
      birthDate: birthDate,
      gender: gender,
      weightKg: weightKg,
      photoPath: photoPath,
    );
    notifyListeners();
    if (_isSyncedWithFirebase) {
      _authRepository
          .saveProfile(_user)
          .catchError((Object e) => debugPrint('[FIRESTORE PROFILE ERROR] $e'));
    }
  }

  // Simulasi & Riwayat
  void setPendingScan(DrinkSimulation? drink) {
    _pendingScan = drink;
    notifyListeners();
  }

  Future<void> commitSimulation(DrinkSimulation drink) async {
    final saved = drink.copyWith(
      id: drink.id.isEmpty
          ? 'sim-${DateTime.now().millisecondsSinceEpoch}'
          : drink.id,
      createdAt: DateTime.now(),
    );

    // Perbarui daftar lokal terlebih dahulu agar transisi ke ResultScreen instan
    _history.removeWhere((item) => item.id == saved.id);
    _history.insert(0, saved);
    _activeResult = saved;
    _pendingScan = null;
    _historyError = null;
    _syncHistorySelections();
    notifyListeners();

    if (_isSyncedWithFirebase) {
      try {
        await _simulationRepository.saveSimulation(
          uid: _user.uid,
          drink: saved,
        );
      } catch (e) {
        _historyError = lang == AppLanguage.id
            ? 'Hasil tampil di layar, tetapi riwayat belum tersimpan. Periksa koneksi internetmu.'
            : 'Result is shown, but history could not be saved. Check your internet connection.';
        debugPrint('[FIRESTORE HISTORY SAVE ERROR] $e');
        notifyListeners();
      }
    }
  }

  Future<bool> deleteSimulation(String simulationId) async {
    final removedIndex = _history.indexWhere((item) => item.id == simulationId);
    if (removedIndex == -1) return false;

    final removedItem = _history.removeAt(removedIndex);
    _historyError = null;
    _syncHistorySelections();
    notifyListeners();

    if (_isSyncedWithFirebase) {
      try {
        await _simulationRepository.deleteSimulation(
          uid: _user.uid,
          simulationId: simulationId,
        );
      } catch (e) {
        // Kembalikan item ke posisi semula bila penghapusan di cloud gagal
        final safeIndex = removedIndex.clamp(0, _history.length);
        _history.insert(safeIndex, removedItem);
        _historyError = lang == AppLanguage.id
            ? 'Riwayat gagal dihapus. Periksa koneksi internetmu lalu coba lagi.'
            : 'Could not delete history. Check your internet connection and try again.';
        _syncHistorySelections();
        debugPrint('[FIRESTORE HISTORY DELETE ERROR] $e');
        notifyListeners();
        return false;
      }
    }

    return true;
  }

  void openSimulation(DrinkSimulation drink) {
    _activeResult = drink;
    notifyListeners();
  }

  void setCompareSelection({String? firstId, String? secondId}) {
    if (firstId != null) _compareFirstId = firstId;
    if (secondId != null) _compareSecondId = secondId;
    notifyListeners();
  }

  // Helper backend CV/OCR (`ScanScreen` -> `POST /parse-nutrition`)
  Future<ParseNutritionResult> parseNutritionText({
    required String rawText,
    String? nutritionText,
    String? ingredientsText,
    String? drinkName,
  }) {
    return _apiService.parseNutrition(
      rawText: rawText,
      nutritionText: nutritionText,
      ingredientsText: ingredientsText,
      drinkName: drinkName,
    );
  }

  // Verifikasi email terhubung ke FastAPI `/auth/*` + persistensi Firestore
  Future<SendVerificationResult> sendVerificationCode(String email) {
    return _apiService.sendVerificationCode(email: email, language: lang);
  }

  Future<VerifyCodeResult> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    final result = await _apiService.verifyEmailCode(
      email: email,
      code: code,
      language: lang,
    );
    if (result.verified) {
      final activeUid = _pendingAuthUid ?? _authRepository.currentUid;
      if (_authRepository.hasActiveSession && activeUid != null) {
        await _authRepository.markEmailVerified(
          uid: activeUid,
          email: email,
          profileCompleted: !_needsProfileSetup,
        );
      }

      _user = _user.copyWith(emailVerified: true);
      _needsEmailVerification = false;
      if (!_needsProfileSetup && _authRepository.hasActiveSession) {
        _pendingAuthUid = null;
        _pendingAuthEmail = null;
        _isLoggedIn = true;
      }
      notifyListeners();
      if (_isSyncedWithFirebase) {
        await Future.wait([loadHistory(force: true), loadChatHistory()]);
      }
    }
    return result;
  }

  // Chat AI terhubung ke FastAPI `POST /chat`
  void startNewChat() {
    _activeChatId = null;
    _lastChatMode = null;
    _lastChatError = null;
    notifyListeners();
  }

  void selectChat(String sessionId) {
    _activeChatId = sessionId;
    _lastChatMode = null;
    _lastChatError = null;
    notifyListeners();
  }

  void clearChatError() {
    if (_lastChatError == null) return;
    _lastChatError = null;
    notifyListeners();
  }

  void deleteChatSession(String sessionId) {
    _chatSessions.removeWhere((s) => s.id == sessionId);
    if (_activeChatId == sessionId) {
      _activeChatId = null;
      _lastChatMode = null;
      _lastChatError = null;
    }
    notifyListeners();
    final targetUid = _user.uid.trim();
    if (_isSyncedWithFirebase && targetUid.isNotEmpty) {
      _chatRepository
          .deleteSession(uid: targetUid, sessionId: sessionId)
          .catchError((Object e) => debugPrint('[FIRESTORE CHAT DELETE ERROR] $e'));
    }
  }

  Future<void> sendChatMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSendingChat) return;

    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: 'msg-u-${now.microsecondsSinceEpoch}',
      role: ChatRole.user,
      text: text,
      createdAt: now,
    );

    _chatSessions.removeWhere((s) => s.isExpired);

    final current = activeChat;
    final priorHistory = current != null
        ? List<ChatMessage>.from(current.messages)
        : <ChatMessage>[];

    final activeUid = _user.uid.trim();
    late final String targetSessionId;
    ChatSession? sessionAfterUserMsg;
    if (current == null) {
      final shortTitle = text.length > 36
          ? '${text.substring(0, 36)}...'
          : text;
      targetSessionId = 'chat-${now.millisecondsSinceEpoch}';
      final newSession = ChatSession(
        id: targetSessionId,
        title: shortTitle,
        createdAt: now,
        updatedAt: now,
        drinkContextName: _activeResult?.name,
        messages: [userMsg],
      );
      _chatSessions.insert(0, newSession);
      _activeChatId = targetSessionId;
      sessionAfterUserMsg = newSession;
    } else {
      targetSessionId = current.id;
      final idx = _chatSessions.indexWhere((s) => s.id == targetSessionId);
      if (idx != -1) {
        final updated = current.copyWith(
          updatedAt: now,
          messages: [...current.messages, userMsg],
        );
        _chatSessions[idx] = updated;
        sessionAfterUserMsg = updated;
      }
    }

    _isSendingChat = true;
    _lastChatError = null;
    notifyListeners();

    if (_isSyncedWithFirebase &&
        activeUid.isNotEmpty &&
        sessionAfterUserMsg != null) {
      try {
        await _chatRepository.saveSession(
          uid: activeUid,
          session: sessionAfterUserMsg,
        );
      } catch (e) {
        debugPrint('[FIRESTORE CHAT SAVE ERROR] $e');
      }
    }

    try {
      final result = await _apiService.sendChat(
        message: text,
        history: priorHistory,
        user: _user,
        ahaLimit: ahaLimit,
        activeDrink: _activeResult,
      );

      final replyTime = DateTime.now();
      final assistantMsg = ChatMessage(
        id: 'msg-a-${replyTime.microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        text: result.reply,
        createdAt: replyTime,
      );

      ChatSession? sessionAfterReply;
      final idx = _chatSessions.indexWhere((s) => s.id == targetSessionId);
      if (idx != -1) {
        final session = _chatSessions[idx];
        final updated = session.copyWith(
          updatedAt: replyTime,
          messages: [...session.messages, assistantMsg],
        );
        _chatSessions[idx] = updated;
        sessionAfterReply = updated;
      }
      _lastChatMode = result.mode;

      if (_isSyncedWithFirebase &&
          activeUid.isNotEmpty &&
          sessionAfterReply != null) {
        try {
          await _chatRepository.saveSession(
            uid: activeUid,
            session: sessionAfterReply,
          );
        } catch (e) {
          debugPrint('[FIRESTORE CHAT SAVE ERROR] $e');
        }
      }
    } on ApiException catch (e) {
      _lastChatError = e.message;
    } catch (_) {
      _lastChatError = lang == AppLanguage.id
          ? 'Tidak dapat terhubung saat ini. Periksa koneksi internetmu lalu coba lagi.'
          : 'Unable to connect right now. Check your internet connection and try again.';
    } finally {
      _isSendingChat = false;
      notifyListeners();
    }
  }
}
