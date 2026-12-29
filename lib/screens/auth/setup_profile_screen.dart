import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/aha_calculator.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';

class SetupProfileScreen extends StatefulWidget {
  const SetupProfileScreen({super.key});

  @override
  State<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends State<SetupProfileScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController(text: '60');

  DateTime _birthDate = DateTime(2005, 1, 1);
  Gender _gender = Gender.male;
  late AppLanguage _language;
  SugarUnit _unitDisplay = SugarUnit.gram;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _language = state.lang;
    final suggested = state.pendingDisplayName;
    if (suggested != null && suggested.isNotEmpty) {
      _nameCtrl.text = suggested;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date, bool isId) {
    const monthsId = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    const monthsEn = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = (isId ? monthsId : monthsEn)[date.month - 1];
    return '${date.day} $month ${date.year}';
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year - 2, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() => _birthDate = picked);
    }
  }

  Future<void> _saveProfile() async {
    final isId = _language == AppLanguage.id;
    final name = _nameCtrl.text.trim();
    final weightRaw = _weightCtrl.text.trim().replaceAll(',', '.');
    final weight = double.tryParse(weightRaw);

    if (name.length < 2) {
      setState(() {
        _errorMessage = isId
            ? 'Masukkan nama lengkap (minimal 2 karakter).'
            : 'Enter your name (at least 2 characters).';
      });
      return;
    }
    if (weight == null || weight < 15 || weight > 300) {
      setState(() {
        _errorMessage = isId
            ? 'Berat badan harus antara 15–300 kg.'
            : 'Weight must be between 15–300 kg.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await context.read<AppState>().completeProfileSetup(
        name: name,
        birthDate: _birthDate,
        gender: _gender,
        weightKg: weight,
        language: _language,
        unitDisplay: _unitDisplay,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = isId
            ? 'Gagal menyimpan profil. Periksa koneksi internetmu lalu coba lagi.'
            : 'Could not save profile. Check your internet connection and try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildOptionButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: _isSaving ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.surface : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isId = _language == AppLanguage.id;
    final email = state.pendingAuthEmail ?? state.user.email;
    final preview = AhaCalculator.calculateLimit(
      birthDate: _birthDate,
      gender: _gender,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isId ? 'Lengkapi Profil' : 'Complete Profile'),
        actions: [
          TextButton(
            onPressed: _isSaving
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      email,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Nama Lengkap' : 'Full Name',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameCtrl,
                      enabled: !_isSaving,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        hintText: isId
                            ? 'Masukan nama lengkap'
                            : 'Enter full name',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Tanggal Lahir' : 'Birth Date',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: _isSaving ? null : _pickBirthDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(_formatDate(_birthDate, isId)),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Jenis Kelamin' : 'Gender',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildOptionButton(
                          label: isId ? 'Laki-laki' : 'Male',
                          selected: _gender == Gender.male,
                          onTap: () => setState(() => _gender = Gender.male),
                        ),
                        const SizedBox(width: 10),
                        _buildOptionButton(
                          label: isId ? 'Perempuan' : 'Female',
                          selected: _gender == Gender.female,
                          onTap: () => setState(() => _gender = Gender.female),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Berat Badan (kg)' : 'Weight (kg)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _weightCtrl,
                      enabled: !_isSaving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(hintText: '60'),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Bahasa Aplikasi' : 'App Language',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildOptionButton(
                          label: 'Indonesia',
                          selected: _language == AppLanguage.id,
                          onTap: () =>
                              setState(() => _language = AppLanguage.id),
                        ),
                        const SizedBox(width: 10),
                        _buildOptionButton(
                          label: 'English',
                          selected: _language == AppLanguage.en,
                          onTap: () =>
                              setState(() => _language = AppLanguage.en),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Satuan Tampilan Gula' : 'Sugar Display Unit',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildOptionButton(
                          label: isId ? 'Gram (g)' : 'Grams (g)',
                          selected: _unitDisplay == SugarUnit.gram,
                          onTap: () =>
                              setState(() => _unitDisplay = SugarUnit.gram),
                        ),
                        const SizedBox(width: 10),
                        _buildOptionButton(
                          label: isId ? 'Sendok Teh (sdt)' : 'Teaspoons (tsp)',
                          selected: _unitDisplay == SugarUnit.sdt,
                          onTap: () =>
                              setState(() => _unitDisplay = SugarUnit.sdt),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              isId
                                  ? 'Estimasi batas gula harian AHA (usia ${preview.age} th):'
                                  : 'Estimated daily AHA sugar limit (age ${preview.age}):',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${preview.limitG} g',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECDD3)),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF9F1239),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _isSaving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        disabledBackgroundColor: AppColors.ink.withValues(
                          alpha: 0.75,
                        ),
                        disabledForegroundColor: AppColors.surface,
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.surface,
                              ),
                            )
                          : Text(isId ? 'Simpan & Mulai' : 'Save & Continue'),
                    ),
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
