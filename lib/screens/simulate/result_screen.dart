import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/aha_calculator.dart';
import '../../core/utils/bottle_layer_calculator.dart';
import '../../models/bottle_layer.dart';
import '../../models/drink_simulation.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../../widgets/bottle_visualizer.dart';
import '../../widgets/segmented_toggle.dart';

class ResultScreen extends StatelessWidget {
  final DrinkSimulation drink;

  const ResultScreen({super.key, required this.drink});

  String _fmtNum(double value, AppLanguage lang, {int decimals = 1}) {
    final raw = value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(decimals).replaceAll(RegExp(r'\.?0+$'), '');
    return lang == AppLanguage.id ? raw.replaceAll('.', ',') : raw;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;

    final layers = BottleLayerCalculator.computeLayers(drink);
    final aha = state.ahaLimit;
    final pctLimit = AhaCalculator.percentOfLimit(
      sugarG: drink.sugarG,
      limitG: aha.limitG,
    );
    final walk = AhaCalculator.estimateWalkingMinutes(
      sugarG: drink.sugarG,
      weightKg: state.user.weightKg,
    );
    final notes = AhaCalculator.buildNeutralIngredientNotes(
      drink.ingredients,
      state.lang,
    );

    final sugarFormatted = AhaCalculator.formatSugar(
      drink.sugarG,
      state.unit,
      lang: state.lang,
    );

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
        title: Text(s.resultTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // 1. Visualisasi botol transparan + metrik gizi per sajian
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                drink.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${s.servingLabel}: ${_fmtNum(drink.servingSizeMl, state.lang, decimals: 0)} mL',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SegmentedToggle<SugarUnit>(
                          compact: true,
                          selectedValue: state.unit,
                          onChanged: state.setSugarUnit,
                          items: [
                            SegmentItem(
                              value: SugarUnit.gram,
                              label: s.unitGram,
                            ),
                            SegmentItem(value: SugarUnit.sdt, label: s.unitSdt),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth.clamp(230.0, 312.0);
                        return BottleVisualizer(
                          drink: drink,
                          lang: state.lang,
                          width: w,
                          height: 212,
                          showCallouts: true,
                          showScaleLabel: true,
                          showLegend: true,
                        );
                      },
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    Row(
                      children: [
                        _MetricCell(label: s.sugarLabel, value: sugarFormatted),
                        _MetricCell(
                          label: s.energyLabel,
                          value:
                              '${_fmtNum(drink.energyKcal, state.lang, decimals: 0)} kkal',
                        ),
                        _MetricCell(
                          label: s.sodiumLabel,
                          value:
                              '${_fmtNum(drink.sodiumMg, state.lang, decimals: 0)} mg',
                        ),
                        _MetricCell(
                          label: s.satFatLabel,
                          value: '${_fmtNum(drink.satFatG, state.lang)} g',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 2. Estimasi Jalan Santai
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        Icons.directions_walk,
                        color: AppColors.ink,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.walkSectionTitle,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isId
                                ? '~${walk.minutes} menit jalan santai'
                                : '~${walk.minutes} min casual walk',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isId
                                ? 'Setara energi gula (~${_fmtNum(drink.sugarG * 4, state.lang, decimals: 0)} kkal) untuk berat ${_fmtNum(walk.usedWeightKg, state.lang)} kg.'
                                : 'Based on sugar energy (~${_fmtNum(drink.sugarG * 4, state.lang, decimals: 0)} kcal) at ${_fmtNum(walk.usedWeightKg, state.lang)} kg.',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 3. Deskripsi (rincian tiap lapisan + daftar komposisi)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.descriptionSectionTitle,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (int i = 0; i < layers.length; i++) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isId ? layers[i].labelId : layers[i].labelEn,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                                Text(
                                  layers[i].rawValueText,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${_fmtNum(layers[i].volumeMl, state.lang, decimals: 2)} mL (${_fmtNum(layers[i].pctOfServing, state.lang)}%)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                layers[i].source == LayerSource.measured
                                    ? s.measuredTag
                                    : s.estimatedTag,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (i < layers.length - 1)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(),
                        ),
                    ],
                    if (drink.ingredients.isNotEmpty) ...[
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
                        [
                          for (int i = 0; i < drink.ingredients.length; i++)
                            '${i + 1}. ${drink.ingredients[i]}',
                        ].join('  ·  '),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.ink,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 4. Saran (dampak AHA + penanda edukatif netral)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.adviceSectionTitle,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      pctLimit == null
                          ? s.avoidAddedSugar
                          : isId
                          ? 'Gula pada 1 sajian ($sugarFormatted) menyumbang sekitar ${_fmtNum(pctLimit, state.lang, decimals: 0)}% dari batas harianmu (${aha.label(state.lang)}).'
                          : 'Sugar in 1 serving ($sugarFormatted) accounts for about ${_fmtNum(pctLimit, state.lang, decimals: 0)}% of your daily limit (${aha.label(state.lang)}).',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.ink,
                        height: 1.5,
                      ),
                    ),
                    for (final note in notes) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '• ',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              note,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Pintasan ke tab Bandingkan dengan produk ini terpilih
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  state.setCompareSelection(firstId: drink.id);
                  state.setHistorySubTab(1);
                  state.setTab(1);
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                icon: const Icon(Icons.compare_arrows, size: 18),
                label: Text(s.tabCompare),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String label;
  final String value;

  const _MetricCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
