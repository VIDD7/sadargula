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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leadingWidth: 62,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: Material(
              color: AppColors.surface,
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.border),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).pop(),
                child: const SizedBox(
                  width: 40,
                  height: 40,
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
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                children: [
                  if (hasPreviewPhoto) ...[
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Image.file(
                            File(photoPath),
                            height: 164,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                          if (widget.parseWarnings.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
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

                  // Kartu Ringkasan Angka Label dengan Grid 2x2 Bersih
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _draft.name,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isId
                                ? 'Per sajian ${_fmtNum(_draft.servingSizeMl, state.lang, decimals: 0)} ml · ketuk Edit bila perlu disesuaikan'
                                : 'Per serving ${_fmtNum(_draft.servingSizeMl, state.lang, decimals: 0)} ml · tap Edit to adjust',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Divider(),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _MetricBox(
                                  label: s.sugarLabel,
                                  value: AhaCalculator.formatSugar(
                                    _draft.sugarG,
                                    state.unit,
                                    lang: state.lang,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MetricBox(
                                  label: s.energyLabel,
                                  value:
                                      '${_fmtNum(_draft.energyKcal, state.lang, decimals: 0)} kkal',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _MetricBox(
                                  label: s.sodiumLabel,
                                  value:
                                      '${_fmtNum(_draft.sodiumMg, state.lang, decimals: 0)} mg',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MetricBox(
                                  label: s.satFatLabel,
                                  value:
                                      '${_fmtNum(_draft.satFatG, state.lang)} g',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Kartu Komposisi dengan Chip Pil Bersih
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.ingredientsLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (_draft.ingredients.isEmpty)
                            Text(
                              isId ? 'Belum terisi.' : 'Not listed.',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            )
                          else
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final item in _draft.ingredients)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      item,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Sticky Bottom Bar: Edit & Simulasikan
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              color: AppColors.background,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _openEdit,
                      child: Text(s.edit),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _simulate(state),
                      child: Text(s.btnSimulate),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  final String label;
  final String value;

  const _MetricBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
