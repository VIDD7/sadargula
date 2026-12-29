import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/aha_calculator.dart';
import '../../models/drink_simulation.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import 'edit_composition_screen.dart';
import 'result_screen.dart';

class ScanPreviewScreen extends StatefulWidget {
  final DrinkSimulation initialDrink;
  final String? previewImagePath;
  final String? scanStatusNote;
  final List<String> parseWarnings;

  const ScanPreviewScreen({
    super.key,
    required this.initialDrink,
    this.previewImagePath,
    this.scanStatusNote,
    this.parseWarnings = const [],
  });

  @override
  State<ScanPreviewScreen> createState() => _ScanPreviewScreenState();
}

class _ScanPreviewScreenState extends State<ScanPreviewScreen> {
  late DrinkSimulation _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDrink;
  }

  String _fmtNum(double value, AppLanguage lang, {int decimals = 1}) {
    final raw = value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(decimals).replaceAll(RegExp(r'\.?0+$'), '');
    return lang == AppLanguage.id ? raw.replaceAll('.', ',') : raw;
  }

  Future<void> _openEdit() async {
    final edited = await Navigator.of(context).push<DrinkSimulation>(
      MaterialPageRoute<DrinkSimulation>(
        builder: (_) => EditCompositionScreen(initialDrink: _draft),
      ),
    );
    if (edited != null && mounted) {
      setState(() => _draft = edited);
    }
  }

  void _simulate(AppState state) {
    state.commitSimulation(_draft);
    final saved = state.activeResult ?? _draft;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ResultScreen(drink: saved)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final photoPath = widget.previewImagePath;
    final hasPreviewPhoto =
        photoPath != null &&
        photoPath.isNotEmpty &&
        File(photoPath).existsSync();

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Material(
              color: AppColors.surface,
              shape: const CircleBorder(
                side: BorderSide(color: Color(0xFFE3E7EE)),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).pop(),
                child: const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 16,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(s.previewTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (hasPreviewPhoto) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.file(
                      File(photoPath),
                      height: 190,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                    if (widget.parseWarnings.isNotEmpty ||
                        widget.scanStatusNote != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.scanStatusNote != null)
                              Text(
                                widget.scanStatusNote!,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            for (final warn in widget.parseWarnings)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  '• $warn',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF9A3412),
                                    height: 1.35,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _draft.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isId
                          ? 'Ketuk Edit bila ada angka yang perlu disesuaikan.'
                          : 'Tap Edit if any number needs adjustment.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    _InfoRow(
                      label: s.servingLabel,
                      value:
                          '${_fmtNum(_draft.servingSizeMl, state.lang, decimals: 0)} mL',
                    ),
                    _InfoRow(
                      label: s.sugarLabel,
                      value: AhaCalculator.formatSugar(
                        _draft.sugarG,
                        state.unit,
                        lang: state.lang,
                      ),
                    ),
                    _InfoRow(
                      label: s.energyLabel,
                      value:
                          '${_fmtNum(_draft.energyKcal, state.lang, decimals: 0)} kkal',
                    ),
                    _InfoRow(
                      label: s.sodiumLabel,
                      value:
                          '${_fmtNum(_draft.sodiumMg, state.lang, decimals: 0)} mg',
                    ),
                    _InfoRow(
                      label: s.satFatLabel,
                      value: '${_fmtNum(_draft.satFatG, state.lang)} g',
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(),
                    ),
                    Text(
                      s.ingredientsLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _draft.ingredients.isEmpty
                          ? (isId ? 'Belum diisi.' : 'Not provided.')
                          : [
                              for (
                                int i = 0;
                                i < _draft.ingredients.length;
                                i++
                              )
                                '${i + 1}. ${_draft.ingredients[i]}',
                            ].join('\n'),
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.ink,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _draft.hasWaterInIngredients
                          ? (isId
                                ? 'Air terdeteksi pada urutan #${_draft.waterRank} (akan digambar sebagai estimasi).'
                                : 'Water detected at #${_draft.waterRank} (will render as estimated layer).')
                          : s.noWaterNote,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openEdit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: Text(s.edit),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _simulate(state),
                    child: Text(s.btnSimulate),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
