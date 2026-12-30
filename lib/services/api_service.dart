import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants/app_constants.dart';
import '../core/utils/aha_calculator.dart';
import '../models/chat_models.dart';
import '../models/drink_simulation.dart';
import '../models/user_profile.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ParseNutritionResult {
  final DrinkSimulation simulation;
  final bool servingSizeDetected;
  final String parserMethod;
  final List<String> warnings;

  const ParseNutritionResult({
    required this.simulation,
    required this.servingSizeDetected,
    required this.parserMethod,
    required this.warnings,
  });
}

class ChatApiResult {
  final String reply;
  final String mode; // local_rule_based | medical_guardrail | llm_api
  final bool guardrailTriggered;
  final String disclaimer;

  const ChatApiResult({
    required this.reply,
    required this.mode,
    required this.guardrailTriggered,
    required this.disclaimer,
  });
}

class SendVerificationResult {
  final String email;
  final bool sent;
  final String mode; // console_mock | resend_api
  final int expiresInSeconds;
  final String message;

  const SendVerificationResult({
    required this.email,
    required this.sent,
    required this.mode,
    required this.expiresInSeconds,
    required this.message,
  });
}

class VerifyCodeResult {
  final String email;
  final bool verified;
  final String message;
  final int? remainingAttempts;

  const VerifyCodeResult({
    required this.email,
    required this.verified,
    required this.message,
    this.remainingAttempts,
  });
}

class ApiService {
  final String baseUrl;
  final http.Client _client;

  ApiService({String? baseUrl, http.Client? client})
    : baseUrl = (baseUrl ?? AppConstants.apiBaseUrl).replaceAll(
        RegExp(r'/+$'),
        '',
      ),
      _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> get _jsonHeaders => const {
    'Content-Type': 'application/json; charset=UTF-8',
    'Accept': 'application/json',
  };

  /// Cek cepat apakah server FastAPI hidup (`GET /health`).
  Future<bool> checkHealth() async {
    try {
      final response = await _client
          .get(_uri('/health'), headers: _jsonHeaders)
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Kirim teks OCR (gabungan + opsional potongan kotak YOLO) ke `POST /parse-nutrition`.
  Future<ParseNutritionResult> parseNutrition({
    required String rawText,
    String? nutritionText,
    String? ingredientsText,
    String? drinkName,
  }) async {
    final payload = <String, dynamic>{
      'raw_text': rawText,
      if (nutritionText != null && nutritionText.trim().isNotEmpty)
        'nutrition_text': nutritionText.trim(),
      if (ingredientsText != null && ingredientsText.trim().isNotEmpty)
        'ingredients_text': ingredientsText.trim(),
      if (drinkName != null && drinkName.trim().isNotEmpty)
        'drink_name': drinkName.trim(),
    };

    final data = await _postJson(
      path: '/parse-nutrition',
      body: payload,
      timeout: const Duration(seconds: 12),
    );

    final servingDetected = data['serving_size_ml'] != null;
    final rawWarnings = data['warnings'] as List<dynamic>? ?? const [];

    return ParseNutritionResult(
      simulation: DrinkSimulation.fromMap(data),
      servingSizeDetected: servingDetected,
      parserMethod: (data['parser_method'] ?? 'regex_local').toString(),
      warnings: rawWarnings.map((e) => e.toString()).toList(),
    );
  }

  /// Kirim pertanyaan + konteks profil AHA + minuman aktif ke `POST /chat`.
  Future<ChatApiResult> sendChat({
    required String message,
    required List<ChatMessage> history,
    required UserProfile user,
    required AhaLimitResult ahaLimit,
    DrinkSimulation? activeDrink,
  }) async {
    final recentHistory = history.length > 8
        ? history.sublist(history.length - 8)
        : history;

    final payload = <String, dynamic>{
      'message': message,
      'history': [
        for (final item in recentHistory)
          {'role': item.role.name, 'text': item.text},
      ],
      'user_context': {
        'name': user.name,
        'age': ahaLimit.age,
        'gender': user.gender.name,
        'aha_limit_g': ahaLimit.limitG,
        'unit_display': user.unitDisplay.name,
        'language': user.language.name,
      },
      if (activeDrink != null)
        'drink_context': {
          'name': activeDrink.name,
          'serving_size_ml': activeDrink.servingSizeMl,
          'sugar_g': activeDrink.sugarG,
          'energy_kcal': activeDrink.energyKcal,
          'sodium_mg': activeDrink.sodiumMg,
          'sat_fat_g': activeDrink.satFatG,
          'ingredients': activeDrink.ingredients,
        },
    };

    final data = await _postJson(
      path: '/chat',
      body: payload,
      timeout: const Duration(seconds: 25),
    );

    return ChatApiResult(
      reply: (data['reply'] ?? '').toString(),
      mode: (data['mode'] ?? 'local_rule_based').toString(),
      guardrailTriggered: data['guardrail_triggered'] == true,
      disclaimer: (data['disclaimer'] ?? '').toString(),
    );
  }

  /// Meminta server membuat & mengirim OTP 6 digit (`POST /auth/send-verification`).
  Future<SendVerificationResult> sendVerificationCode({
    required String email,
    required AppLanguage language,
  }) async {
    final data = await _postJson(
      path: '/auth/send-verification',
      body: <String, dynamic>{'email': email.trim(), 'language': language.name},
      timeout: const Duration(seconds: 15),
    );

    return SendVerificationResult(
      email: (data['email'] ?? email).toString(),
      sent: data['sent'] == true,
      mode: (data['mode'] ?? 'console_mock').toString(),
      expiresInSeconds: (data['expires_in_seconds'] as num?)?.toInt() ?? 300,
      message: (data['message'] ?? '').toString(),
    );
  }

  /// Meminta server mengirim email reset kata sandi bertema SadarGula (`POST /auth/send-password-reset`).
  Future<void> sendPasswordResetEmail({
    required String email,
    required AppLanguage language,
  }) async {
    await _postJson(
      path: '/auth/send-password-reset',
      body: <String, dynamic>{
        'email': email.trim(),
        'language': language.name,
      },
      timeout: const Duration(seconds: 15),
    );
  }

  /// Mencocokkan OTP 6 digit ke server (`POST /auth/verify-code`).
  Future<VerifyCodeResult> verifyEmailCode({
    required String email,
    required String code,
    required AppLanguage language,
  }) async {
    final data = await _postJson(
      path: '/auth/verify-code',
      body: <String, dynamic>{
        'email': email.trim(),
        'code': code.trim(),
        'language': language.name,
      },
      timeout: const Duration(seconds: 12),
    );

    return VerifyCodeResult(
      email: (data['email'] ?? email).toString(),
      verified: data['verified'] == true,
      message: (data['message'] ?? '').toString(),
      remainingAttempts: (data['remaining_attempts'] as num?)?.toInt(),
    );
  }

  Future<Map<String, dynamic>> _postJson({
    required String path,
    required Map<String, dynamic> body,
    required Duration timeout,
  }) async {
    try {
      final response = await _client
          .post(_uri(path), headers: _jsonHeaders, body: jsonEncode(body))
          .timeout(timeout);

      final decodedBody = utf8.decode(response.bodyBytes);
      final parsed = decodedBody.isNotEmpty
          ? jsonDecode(decodedBody)
          : <String, dynamic>{};

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (parsed is Map<String, dynamic>) {
          return parsed;
        }
        throw const ApiException(
          'Terjadi gangguan sementara. Silakan coba lagi.',
        );
      }

      String detailMessage =
          'Permintaan belum dapat diproses. Silakan coba lagi.';
      if (parsed is Map<String, dynamic> && parsed['detail'] != null) {
        final rawDetail = parsed['detail'].toString().trim();
        final lower = rawDetail.toLowerCase();
        final looksTechnical =
            rawDetail.isEmpty ||
            lower.contains('cloudflare') ||
            lower.contains('origin web server') ||
            lower.contains('bad gateway') ||
            lower.contains('gateway time') ||
            lower.contains('<!doctype') ||
            lower.contains('<html') ||
            lower.contains('misconfigured');
        if (!looksTechnical) {
          detailMessage = rawDetail;
        }
      }
      if (response.statusCode == 502 ||
          response.statusCode == 503 ||
          response.statusCode == 504) {
        detailMessage =
            'Layanan sedang sibuk atau dalam pemeliharaan. Coba beberapa saat lagi.';
      }
      throw ApiException(detailMessage, statusCode: response.statusCode);
    } on TimeoutException {
      throw const ApiException(
        'Koneksi terlalu lama. Periksa jaringan internetmu lalu coba lagi.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke layanan. Periksa koneksi internetmu lalu coba lagi.',
      );
    } on FormatException {
      throw const ApiException(
        'Terjadi gangguan sementara. Silakan coba beberapa saat lagi.',
      );
    }
  }
}
