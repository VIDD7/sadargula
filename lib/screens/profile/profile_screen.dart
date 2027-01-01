import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../../services/auth_service.dart';
import '../../widgets/segmented_toggle.dart';
import 'change_email_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'verify_email_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isUpdatingPhoto = false;

  bool _hasActivePhoto(String? path) {
    if (path == null || path.trim().isEmpty) return false;
    final clean = path.trim();
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return true;
    }
    return File(clean).existsSync();
  }

  ImageProvider<Object>? _resolveAvatarImage(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    final clean = path.trim();
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return NetworkImage(clean);
    }
    final file = File(clean);
    if (file.existsSync()) {
      return FileImage(file);
    }
    return null;
  }

  Future<void> _showPhotoOptions() async {
    if (_isUpdatingPhoto) return;
    final state = context.read<AppState>();
    final isId = state.lang == AppLanguage.id;
    final hasPhoto = _hasActivePhoto(state.user.photoPath);

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.ink,
                  ),
                  title: Text(
                    isId ? 'Pilih dari Galeri' : 'Choose from Gallery',
                  ),
                  onTap: () => Navigator.of(sheetContext).pop('gallery'),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.ink,
                  ),
                  title: Text(isId ? 'Ambil Foto' : 'Take Photo'),
                  onTap: () => Navigator.of(sheetContext).pop('camera'),
                ),
                if (hasPhoto)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: Color(0xFF9F1239),
                    ),
                    title: Text(
                      isId ? 'Hapus Foto Profil' : 'Remove Profile Photo',
                      style: const TextStyle(color: Color(0xFF9F1239)),
                    ),
                    onTap: () => Navigator.of(sheetContext).pop('remove'),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    if (action == 'remove') {
      await _removePhoto();
      return;
    }

    final source = action == 'camera'
        ? ImageSource.camera
        : ImageSource.gallery;
    await _pickAndSavePhoto(source);
  }

  Future<void> _pickAndSavePhoto(ImageSource source) async {
    final state = context.read<AppState>();
    final isId = state.lang == AppLanguage.id;

    setState(() => _isUpdatingPhoto = true);
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;

      final appDir = await getApplicationDocumentsDirectory();
      final sourceName = picked.name.isNotEmpty ? picked.name : picked.path;
      final dotIndex = sourceName.lastIndexOf('.');
      final ext = (dotIndex != -1 && sourceName.length - dotIndex <= 5)
          ? sourceName.substring(dotIndex)
          : '.jpg';

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final targetPath =
          '${appDir.path}/profile_photo_${state.user.uid}_$timestamp$ext';
      await File(picked.path).copy(targetPath);

      await _deleteOldLocalPhoto(state.user.photoPath, appDir.path);
      state.updateProfile(photoPath: targetPath);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId ? 'Foto profil diperbarui.' : 'Profile photo updated.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? 'Gagal memperbarui foto profil.'
                : 'Failed to update profile photo.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingPhoto = false);
      }
    }
  }

  Future<void> _removePhoto() async {
    final state = context.read<AppState>();
    final isId = state.lang == AppLanguage.id;

    setState(() => _isUpdatingPhoto = true);
    try {
      final appDir = await getApplicationDocumentsDirectory();
      await _deleteOldLocalPhoto(state.user.photoPath, appDir.path);
      state.updateProfile(photoPath: '');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId ? 'Foto profil dihapus.' : 'Profile photo removed.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? 'Gagal menghapus foto profil.'
                : 'Failed to remove profile photo.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingPhoto = false);
      }
    }
  }

  Future<void> _deleteOldLocalPhoto(String? oldPath, String appDirPath) async {
    if (oldPath == null || oldPath.trim().isEmpty) return;
    if (!oldPath.startsWith(appDirPath)) return;
    try {
      final file = File(oldPath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Abaikan jika file lama sudah terhapus oleh sistem.
    }
  }

  Future<void> _confirmLogout(BuildContext context, AppState state) async {
    final isId = state.lang == AppLanguage.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          isId ? 'Keluar dari akun?' : 'Log out now?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          isId
              ? 'Kamu dapat masuk kembali kapan saja dengan akun yang sama.'
              : 'You can sign back in anytime using the same account.',
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isId ? 'Batal' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            ),
            child: Text(state.strings.logout),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await state.logout();
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    AppState state,
  ) async {
    final isId = state.lang == AppLanguage.id;
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(
        isId: isId,
        usesPassword: state.currentUserUsesPassword,
        onConfirmDelete: (password) async {
          final photoPath = state.user.photoPath;
          final ok = await state.deleteAccount(currentPassword: password);
          if (ok && photoPath != null && photoPath.trim().isNotEmpty) {
            try {
              final appDir = await getApplicationDocumentsDirectory();
              await _deleteOldLocalPhoto(photoPath, appDir.path);
            } catch (_) {
              // Abaikan bila foto lokal sudah tidak ada.
            }
          }
          return ok;
        },
      ),
    );
    if (deleted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? 'Akun dan seluruh data berhasil dihapus.'
                : 'Account and all data have been permanently deleted.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final user = state.user;
    final usesPassword = state.currentUserUsesPassword;
    final initial = user.name.trim().isNotEmpty
        ? user.name.trim()[0].toUpperCase()
        : '?';
    final avatarImage = _resolveAvatarImage(user.photoPath);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: [
        Text(
          s.navProfile,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 16),
        Column(
          children: [
            GestureDetector(
              onTap: _showPhotoOptions,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border, width: 1.2),
                    ),
                    child: CircleAvatar(
                      radius: 44,
                      backgroundColor: AppColors.primary,
                      backgroundImage: avatarImage,
                      child: avatarImage == null
                          ? Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: AppColors.surface,
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (_isUpdatingPhoto)
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: AppColors.ink.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.surface,
                        ),
                      ),
                    ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.camera_alt_outlined,
                        size: 14,
                        color: AppColors.surface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              user.name,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              user.email,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            if (!usesPassword) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isId ? 'Masuk dengan Google' : 'Signed in with Google',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 22),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  s.sectionAccount.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ),
              _MenuRow(
                icon: Icons.person_outline_rounded,
                label: s.menuPersonalData,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  );
                },
              ),
              if (usesPassword) ...[
                const Divider(),
                _MenuRow(
                  icon: Icons.email_outlined,
                  label: isId ? 'Ubah Email' : 'Change Email',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ChangeEmailScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                _MenuRow(
                  icon: Icons.lock_outline_rounded,
                  label: s.menuChangePassword,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ChangePasswordScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                _MenuRow(
                  icon: Icons.mark_email_read_outlined,
                  label: s.menuVerifyEmail,
                  trailingText: user.emailVerified ? s.verified : s.unverified,
                  trailingHighlight: user.emailVerified,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const VerifyEmailScreen(),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  s.sectionSystem.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.language_rounded,
                        size: 17,
                        color: AppColors.surface,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.menuLanguage,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    SegmentedToggle<AppLanguage>(
                      compact: true,
                      selectedValue: state.lang,
                      onChanged: state.setLanguage,
                      items: const [
                        SegmentItem(value: AppLanguage.id, label: 'ID'),
                        SegmentItem(value: AppLanguage.en, label: 'EN'),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.straighten_rounded,
                        size: 17,
                        color: AppColors.surface,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.menuUnit,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    SegmentedToggle<SugarUnit>(
                      compact: true,
                      selectedValue: state.unit,
                      onChanged: state.setSugarUnit,
                      items: [
                        SegmentItem(value: SugarUnit.gram, label: s.unitGram),
                        SegmentItem(value: SugarUnit.sdt, label: s.unitSdt),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => _confirmLogout(context, state),
            child: Text(s.logout),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () => _confirmDeleteAccount(context, state),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB42318),
            ),
            child: Text(
              s.deleteAccount,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailingText;
  final bool trailingHighlight;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.trailingText,
    this.trailingHighlight = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 17, color: AppColors.surface),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: trailingHighlight
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: trailingHighlight
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  final bool isId;
  final bool usesPassword;
  final Future<bool> Function(String? password) onConfirmDelete;

  const _DeleteAccountDialog({
    required this.isId,
    required this.usesPassword,
    required this.onConfirmDelete,
  });

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isDeleting = false;
  String? _errorText;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isDeleting) return;
    final password = _passwordCtrl.text;

    if (widget.usesPassword && password.isEmpty) {
      setState(() {
        _errorText = widget.isId
            ? 'Masukkan kata sandi saat ini untuk konfirmasi.'
            : 'Enter your current password to confirm.';
      });
      return;
    }

    setState(() {
      _isDeleting = true;
      _errorText = null;
    });

    try {
      final deleted = await widget.onConfirmDelete(
        widget.usesPassword ? password : null,
      );
      if (!mounted) return;
      if (deleted) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _isDeleting = false);
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _errorText = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _errorText = widget.isId
            ? 'Gagal menghapus akun. Periksa koneksi internetmu lalu coba lagi.'
            : 'Failed to delete account. Check your internet connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.isId;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        isId ? 'Hapus akun secara permanen?' : 'Delete account permanently?',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isId
                ? 'Profil, riwayat pindai, dan riwayat chat Tanya AI kamu akan dihapus permanen dan tidak bisa dikembalikan.'
                : 'Your profile, scan history, and Ask AI chat history will be permanently deleted and cannot be recovered.',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (widget.usesPassword) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _passwordCtrl,
              enabled: !_isDeleting,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                hintText: isId ? 'Kata sandi saat ini' : 'Current password',
                isDense: true,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              isId
                  ? 'Kamu akan diminta konfirmasi singkat lewat Akun Google sebelum akun dihapus.'
                  : 'You will be asked to confirm via your Google Account before deletion.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
          if (_errorText != null) ...[
            const SizedBox(height: 10),
            Text(
              _errorText!,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFFB42318),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.of(context).pop(false),
          child: Text(isId ? 'Batal' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _isDeleting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFB42318),
            foregroundColor: AppColors.surface,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          ),
          child: _isDeleting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.surface,
                  ),
                )
              : Text(isId ? 'Hapus Permanen' : 'Delete Permanently'),
        ),
      ],
    );
  }
}
