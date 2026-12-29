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

  List<String> _buildAdvice(
    DrinkSimulation drink,
    AhaLimitResult aha,
    AppLanguage lang,
  ) {
    final isId = lang == AppLanguage.id;
    final tips = <String>[];

    if (aha.limitG == null) {
      tips.add(
        isId
            ? 'Untuk usia di bawah 2 tahun, pedoman AHA menyarankan menghindari gula tambahan.'
            : 'For children under 2, AHA recommends avoiding added sugars.',
      );
    } else {
      final pct = (drink.sugarG / aha.limitG!) * 100;
      if (pct >= 50) {
        tips.add(
          isId
              ? 'Satu sajian ini menyumbang setengah atau lebih dari batas harian gula AHA kamu.'
              : 'This serving covers half or more of your daily AHA sugar limit.',
        );
      } else if (pct >= 25) {
        tips.add(
          isId
              ? 'Perhatikan porsi minuman manis lainnya hari ini karena sajian ini sudah mengisi sebagian cukup besar batas AHA.'
              : 'Mind other sweet drinks today since this serving already takes a notable share of your AHA limit.',
        );
      } else {
        tips.add(
          isId
              ? 'Porsi gula per sajian ini tergolong ringan dibanding batas harian AHA; tetap perhatikan total konsumsi seharian.'
              : 'Sugar per serving is light relative to your AHA limit; keep an eye on your daily total.',
        );
      }
    }

    tips.addAll(AhaCalculator.buildNeutralIngredientNotes(drink.ingredients, lang));
    return tips;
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
    final advice = _buildAdvice(drink, aha, state.lang);
    final sugarFormatted = AhaCalculator.formatSugar(
      drink.sugarG,
      state.unit,
      lang: state.lang,
    );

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
        title: Text(s.resultTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: SegmentedToggle<SugarUnit>(
                compact: true,
                selectedValue: state.unit,
                onChanged: state.setSugarUnit,
                items: [
                  SegmentItem(value: SugarUnit.gram, label: s.unitGram),
                  SegmentItem(value: SugarUnit.sdt, label: s.unitSdt),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                children: [
                  // 1. Kartu Nama Minuman + Persentase Batas AHA
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  drink.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isId
                                      ? 'Per sajian ${_fmtNum(drink.servingSizeMl, state.lang, decimals: 0)} ml'
                                      : 'Per serving ${_fmtNum(drink.servingSizeMl, state.lang, decimals: 0)} ml',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (pctLimit == null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.butter,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                s.avoidAddedSugar,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${pctLimit.round()}%',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isId ? 'batas AHA' : 'AHA limit',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Hero Simulasi Botol Transparan + 4 Metrik
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                      child: Column(
                        children: [
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final w = constraints.maxWidth.clamp(220.0, 310.0);
                              return BottleVisualizer(
                                drink: drink,
                                lang: state.lang,
                                width: w,
                                height: 222,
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
                              _MetricCell(
                                label: s.sugarLabel,
                                value: sugarFormatted,
                              ),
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

                  // 3. Urutan 1: Aktivitas Jalan Santai (Pastel Periwinkle)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.periwinkle.withValues(alpha: 0.52),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isId
                              ? '~${walk.minutes} menit jalan santai'
                              : '~${walk.minutes} min casual walk',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isId
                              ? 'Perkiraan dengan berat ${_fmtNum(walk.usedWeightKg, state.lang)} kg untuk energi gula ${_fmtNum(drink.sugarG * 4, state.lang, decimals: 0)} kkal.'
                              : 'Estimate at ${_fmtNum(walk.usedWeightKg, state.lang)} kg for ${_fmtNum(drink.sugarG * 4, state.lang, decimals: 0)} kcal of sugar energy.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 4. Urutan 2: Keterangan Data & Rincian Lapisan
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.descriptionSectionTitle,
                            style: const TextStyle(
                              fontSize: 13.5,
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isId
                                            ? layers[i].labelId
                                            : layers[i].labelEn,
                                        style: const TextStyle(
                                          fontSize: 13,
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
                                      '${_fmtNum(layers[i].volumeMl, state.lang, decimals: 1)} ml (${_fmtNum(layers[i].pctOfServing, state.lang)}%)',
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
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final ing in drink.ingredients)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      ing,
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
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 5. Urutan 3: Saran (Pastel Mint di Paling Bawah)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.mint.withValues(alpha: 0.48),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.adviceSectionTitle,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final tip in advice)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '•  ',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    tip,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.ink,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Sticky Bottom Actions: Bandingkan & Tanya AI
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              color: AppColors.background,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        state.setCompareSelection(firstId: drink.id);
                        state.setHistorySubTab(1);
                        state.setTab(1);
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      },
                      child: Text(s.tabCompare),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        state.openSimulation(drink);
                        state.setInsightSubTab(1);
                        state.setTab(3);
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      },
                      child: Text(s.tabAskAi),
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
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
