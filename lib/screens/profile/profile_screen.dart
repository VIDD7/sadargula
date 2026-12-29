import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final user = state.user;
    final initial = user.name.trim().isNotEmpty
        ? user.name.trim()[0].toUpperCase()
        : '?';
    final avatarImage = _resolveAvatarImage(user.photoPath);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF6F5F0), Color(0xFFFAFAFC)],
          stops: [0.0, 0.36],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.navProfile,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
                child: Text(
                  s.edit,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        Column(
          children: [
            GestureDetector(
              onTap: _showPhotoOptions,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: AppColors.ink,
                    backgroundImage: avatarImage,
                    child: avatarImage == null
                        ? Text(
                            initial,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: AppColors.surface,
                            ),
                          )
                        : null,
                  ),
                  if (_isUpdatingPhoto)
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: AppColors.ink.withValues(alpha: 0.55),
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
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 2),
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
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            s.sectionAccount,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              _MenuRow(
                icon: Icons.person_outline,
                label: s.menuPersonalData,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  );
                },
              ),
              const Divider(indent: 52),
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
              const Divider(indent: 52),
              _MenuRow(
                icon: Icons.lock_outline,
                label: s.menuChangePassword,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ChangePasswordScreen(),
                    ),
                  );
                },
              ),
              const Divider(indent: 52),
              _MenuRow(
                icon: Icons.mark_email_read_outlined,
                label: s.menuVerifyEmail,
                trailingText: user.emailVerified ? s.verified : s.unverified,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const VerifyEmailScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            s.sectionSystem,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.language, size: 20, color: AppColors.ink),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        s.menuLanguage,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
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
              const Divider(indent: 52),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.straighten,
                      size: 20,
                      color: AppColors.ink,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        s.menuUnit,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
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
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(onPressed: state.logout, child: Text(s.logout)),
        ),
      ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailingText;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.ink),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
            ],
            const Icon(
              Icons.chevron_right,
              size: 19,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
