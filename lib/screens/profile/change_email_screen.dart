import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../../services/auth_service.dart';

class ChangeEmailScreen extends StatefulWidget {
  const ChangeEmailScreen({super.key});

  @override
  State<ChangeEmailScreen> createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends State<ChangeEmailScreen> {
  final TextEditingController _newEmailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isChecking = false;
  String? _pendingNewEmail;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _newEmailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitChange() async {
    final appState = context.read<AppState>();
    final isId = appState.lang == AppLanguage.id;
    final newEmail = _newEmailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(newEmail)) {
      setState(() {
        _statusMessage = isId
            ? 'Masukkan format email baru yang valid.'
            : 'Enter a valid new email address.';
        _isError = true;
      });
      return;
    }
    if (newEmail.toLowerCase() == appState.user.email.trim().toLowerCase()) {
      setState(() {
        _statusMessage = isId
            ? 'Email baru harus berbeda dari email saat ini.'
            : 'The new email must be different from your current email.';
        _isError = true;
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _statusMessage = isId
            ? 'Masukkan kata sandi saat ini untuk keamanan.'
            : 'Enter your current password for verification.';
        _isError = true;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      await appState.requestEmailChange(
        currentPassword: password,
        newEmail: newEmail,
      );
      if (!mounted) return;
      setState(() {
        _pendingNewEmail = newEmail;
        _statusMessage = isId
            ? 'Tautan verifikasi dikirim ke $newEmail. Email lama tetap aktif sampai tautan di inbox tersebut diklik.'
            : 'A verification link has been sent to $newEmail. Your current email stays active until you click the link.';
        _isError = false;
        _passwordCtrl.clear();
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.message;
        _isError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = isId
            ? 'Gagal mengirim tautan verifikasi email baru.'
            : 'Failed to send verification link for the new email.';
        _isError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _checkStatus() async {
    final appState = context.read<AppState>();
    final isId = appState.lang == AppLanguage.id;

    setState(() {
      _isChecking = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final changed = await appState.checkEmailChangeVerified();
      if (!mounted) return;

      if (changed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isId
                  ? 'Email berhasil diperbarui dan terverifikasi.'
                  : 'Email updated and verified.',
            ),
          ),
        );
        Navigator.of(context).pop();
      } else {
        setState(() {
          _statusMessage = isId
              ? 'Email baru belum terverifikasi. Buka inbox (termasuk Spam) dan klik tautan verifikasi terlebih dahulu.'
              : 'The new email is not verified yet. Open your inbox (and Spam) and click the verification link first.';
          _isError = false;
        });
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'user-token-expired' || e.code == 'requires-recent-login') {
        await appState.logout();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isId
                  ? 'Email telah berubah atau sesi diperbarui. Silakan masuk kembali dengan email baru.'
                  : 'Email updated or session expired. Please sign in again with your new email.',
            ),
          ),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        setState(() {
          _statusMessage = e.message;
          _isError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final usesPassword = state.currentUserUsesPassword;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leadingWidth: 104,
        leading: TextButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new, size: 15),
          label: Text(
            s.back,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.ink,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 12),
          ),
        ),
        title: Text(isId ? 'Ubah Email' : 'Change Email'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: !usesPassword
                    ? Text(
                        isId
                            ? 'Akun ini masuk menggunakan Google, sehingga alamat email mengikuti Akun Google kamu dan tidak perlu diubah dari sini.'
                            : 'This account signs in with Google, so your email follows your Google Account and cannot be changed here.',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      )
                    : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isId ? 'Email saat ini' : 'Current email',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.user.email,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isId
                          ? 'Setiap pergantian email wajib diverifikasi lewat tautan ke inbox email baru. Email tidak akan berubah sebelum tautan diklik.'
                          : 'Every email change must be verified through a link sent to the new inbox. Your email stays unchanged until the link is clicked.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Email Baru' : 'New Email',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _newEmailCtrl,
                      enabled: !_isSubmitting && !_isChecking,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        hintText: 'nama@email.com',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Kata Sandi Saat Ini' : 'Current Password',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passwordCtrl,
                      enabled: !_isSubmitting && !_isChecking,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        hintText: isId
                            ? 'Konfirmasi kata sandi'
                            : 'Confirm password',
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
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
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: (_isSubmitting || _isChecking)
                          ? null
                          : _submitChange,
                      style: ElevatedButton.styleFrom(
                        disabledBackgroundColor: AppColors.primary.withValues(
                          alpha: 0.55,
                        ),
                        disabledForegroundColor: AppColors.surface,
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.surface,
                              ),
                            )
                          : Text(
                              isId
                                  ? 'Kirim Link Verifikasi'
                                  : 'Send Verification Link',
                            ),
                    ),
                    if (_pendingNewEmail != null) ...[
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: (_isSubmitting || _isChecking)
                            ? null
                            : _checkStatus,
                        child: _isChecking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.ink,
                                ),
                              )
                            : Text(
                                isId
                                    ? 'Cek Status Verifikasi'
                                    : 'Check Verification Status',
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
