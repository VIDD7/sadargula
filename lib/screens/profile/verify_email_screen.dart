import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../../services/api_service.dart';

class VerifyEmailScreen extends StatefulWidget {
  final bool isGate;

  const VerifyEmailScreen({super.key, this.isGate = false});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final TextEditingController _codeCtrl = TextEditingController();
  Timer? _cooldownTimer;

  bool _codeSent = false;
  bool _isSending = false;
  bool _isVerifying = false;
  int _cooldownSeconds = 0;

  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  String _targetEmail(AppState state) {
    final pending = state.pendingAuthEmail?.trim() ?? '';
    if (widget.isGate && pending.isNotEmpty) {
      return pending;
    }
    if (state.user.email.trim().isNotEmpty) {
      return state.user.email.trim();
    }
    return pending;
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _sendCode() async {
    final appState = context.read<AppState>();
    if (_isSending || _cooldownSeconds > 0) return;

    setState(() {
      _isSending = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final result = await appState.sendVerificationCode(
        _targetEmail(appState),
      );
      if (!mounted) return;
      setState(() {
        _codeSent = result.sent;
        _statusMessage = result.message;
        _isError = false;
      });
      if (result.sent) {
        _startCooldown(30);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.message;
        _isError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = appState.lang == AppLanguage.id
            ? 'Gagal mengirim kode verifikasi. Periksa koneksi dan coba lagi.'
            : 'Failed to send verification code. Check your connection and try again.';
        _isError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _verifyCode() async {
    final appState = context.read<AppState>();
    final isId = appState.lang == AppLanguage.id;
    final code = _codeCtrl.text.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _statusMessage = isId
            ? 'Masukkan tepat 6 digit angka.'
            : 'Enter exactly 6 digits.';
        _isError = true;
      });
      return;
    }

    setState(() {
      _isVerifying = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final result = await appState.verifyEmailCode(
        email: _targetEmail(appState),
        code: code,
      );
      if (!mounted) return;

      if (result.verified) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message)));
        // Pada mode gate awal, _AuthGate otomatis lanjut ke SetupProfile / MainShell.
        if (!widget.isGate) {
          Navigator.of(context).pop();
        }
      } else {
        setState(() {
          _statusMessage = result.message;
          _isError = true;
          if (result.remainingAttempts == 0) {
            _codeCtrl.clear();
          }
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.message;
        _isError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = isId
            ? 'Gagal memverifikasi kode. Coba beberapa saat lagi.'
            : 'Failed to verify code. Please try again shortly.';
        _isError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final email = _targetEmail(state);
    final isVerified = !widget.isGate && state.user.emailVerified;
    final canSend = !_isSending && _cooldownSeconds == 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isGate,
        leadingWidth: widget.isGate ? null : 104,
        leading: widget.isGate
            ? null
            : TextButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_ios_new, size: 15),
                label: Text(
                  s.back,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 12),
                ),
              ),
        title: Text(s.menuVerifyEmail),
        actions: [
          if (widget.isGate)
            TextButton(
              onPressed: (_isSending || _isVerifying)
                  ? null
                  : () => context.read<AppState>().logout(),
              child: Text(
                isId ? 'Keluar' : 'Sign Out',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      email,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isVerified ? s.verified : s.unverified,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (!isVerified) ...[
                      const SizedBox(height: 14),
                      Text(
                        widget.isGate
                            ? (isId
                                  ? 'Untuk memastikan email aktif, masukkan 6 digit kode verifikasi yang dikirim ke emailmu sebelum melanjutkan.'
                                  : 'To make sure your email is active, enter the 6-digit verification code sent to your email before continuing.')
                            : (isId
                                  ? 'Kami akan mengirimkan 6 digit kode verifikasi ke email di atas (cek juga folder Spam jika belum masuk).'
                                  : 'We will send a 6-digit verification code to the email above (check your Spam folder if it does not arrive).'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _isError
                                ? const Color(0xFFFFF1F2)
                                : AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _isError
                                  ? const Color(0xFFFECDD3)
                                  : AppColors.border,
                            ),
                          ),
                          child: Text(
                            _statusMessage!,
                            style: TextStyle(
                              fontSize: 12,
                              color: _isError
                                  ? const Color(0xFF9F1239)
                                  : AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: canSend ? _sendCode : null,
                          child: _isSending
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primary,
                                  ),
                                )
                              : Text(
                                  _cooldownSeconds > 0
                                      ? (isId
                                            ? 'Kirim Ulang (${_cooldownSeconds}d)'
                                            : 'Resend (${_cooldownSeconds}s)')
                                      : (_codeSent
                                            ? (isId
                                                  ? 'Kirim Ulang Kode'
                                                  : 'Resend Code')
                                            : (isId
                                                  ? 'Kirim Kode'
                                                  : 'Send Code')),
                                ),
                        ),
                      ),
                      if (_codeSent) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _codeCtrl,
                          enabled: !_isVerifying,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            hintText: isId
                                ? 'Masukkan 6 digit kode'
                                : 'Enter 6-digit code',
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isVerifying ? null : _verifyCode,
                            style: ElevatedButton.styleFrom(
                              disabledBackgroundColor: AppColors.primary
                                  .withValues(alpha: 0.55),
                              disabledForegroundColor: AppColors.surface,
                            ),
                            child: _isVerifying
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.surface,
                                    ),
                                  )
                                : Text(isId ? 'Konfirmasi' : 'Confirm'),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            if (widget.isGate) ...[
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: (_isSending || _isVerifying)
                      ? null
                      : () => context.read<AppState>().logout(),
                  child: Text(
                    isId
                        ? 'Salah alamat email? Keluar & daftar ulang'
                        : 'Wrong email address? Sign out & register again',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
