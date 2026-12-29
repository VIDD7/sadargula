import 'dart:math' as math;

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

class CompareTab extends StatelessWidget {
  const CompareTab({super.key});

  String _fmtNum(double value, AppLanguage lang, {int decimals = 1}) {
    final raw = value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(decimals).replaceAll(RegExp(r'\.?0+$'), '');
    return lang == AppLanguage.id ? raw.replaceAll('.', ',') : raw;
  }

  Color _swatchColor(BottleLayerKey key) {
    switch (key) {
      case BottleLayerKey.sodiumNacl:
        return AppColors.sodiumFill;
      case BottleLayerKey.sugar:
        return AppColors.sugarFill;
      case BottleLayerKey.explicitSolid:
        return const Color(0xFF7A5A48);
      case BottleLayerKey.waterEst:
        return AppColors.waterFill;
      case BottleLayerKey.satFat:
        return AppColors.satFatFill;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final history = state.history;

    if (history.length < 2) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isId
                ? 'Minimal perlu 2 riwayat simulasi untuk dibandingkan.'
                : 'Need at least 2 saved simulations to compare.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    final first = state.findHistoryById(state.compareFirstId) ?? history[0];
    final second =
        state.findHistoryById(state.compareSecondId) ??
        history.firstWhere(
          (item) => item.id != first.id,
          orElse: () => history[1],
        );
    final sharedScaleMl = math.max(first.servingSizeMl, second.servingSizeMl);

    // Kumpulkan legenda gabungan dari kedua botol
    final layersA = BottleLayerCalculator.computeLayers(
      first,
      scaleMaxMl: sharedScaleMl,
    );
    final layersB = BottleLayerCalculator.computeLayers(
      second,
      scaleMaxMl: sharedScaleMl,
    );
    final legendKeys = <BottleLayerKey, String>{};
    for (final l in [...layersA, ...layersB]) {
      legendKeys.putIfAbsent(l.key, () => isId ? l.labelId : l.labelEn);
    }

    final limitG = state.ahaLimit.limitG;
    final pctA = AhaCalculator.percentOfLimit(
      sugarG: first.sugarG,
      limitG: limitG,
    );
    final pctB = AhaCalculator.percentOfLimit(
      sugarG: second.sugarG,
      limitG: limitG,
    );

    final sugarDiff = (first.sugarG - second.sugarG).abs();
    final diffText = AhaCalculator.formatSugar(
      sugarDiff,
      state.unit,
      lang: state.lang,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
      children: [
        // Pemilih 2 produk berdampingan sesuai referensi desain
        Row(
          children: [
            Expanded(
              child: _DrinkPicker(
                label: s.selectDrinkA,
                value: first.id,
                items: history,
                onChanged: (id) {
                  if (id != null) state.setCompareSelection(firstId: id);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DrinkPicker(
                label: s.selectDrinkB,
                value: second.id,
                items: history,
                onChanged: (id) {
                  if (id != null) state.setCompareSelection(secondId: id);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 2 Botol berdampingan dengan skala bersama max(servingA, servingB)
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final colW = ((constraints.maxWidth - 12) / 2).clamp(
                      112.0,
                      180.0,
                    );
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                first.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              BottleVisualizer(
                                drink: first,
                                lang: state.lang,
                                scaleMaxMl: sharedScaleMl,
                                width: colW,
                                height: 196,
                                showCallouts: false,
                                showScaleLabel: true,
                                showLegend: false,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                second.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              BottleVisualizer(
                                drink: second,
                                lang: state.lang,
                                scaleMaxMl: sharedScaleMl,
                                width: colW,
                                height: 196,
                                showCallouts: false,
                                showScaleLabel: true,
                                showLegend: false,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final entry in legendKeys.entries)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: _swatchColor(entry.key),
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: AppColors.ink,
                                width: 0.7,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            entry.value,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  s.sharedScaleNote,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Tabel perbandingan komposisi saja (tanpa jalan santai & tanpa saran)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.compareCompositionTitle,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                _CompareRow(
                  metric: s.servingLabel,
                  left:
                      '${_fmtNum(first.servingSizeMl, state.lang, decimals: 0)} mL',
                  right:
                      '${_fmtNum(second.servingSizeMl, state.lang, decimals: 0)} mL',
                ),
                const Divider(),
                _CompareRow(
                  metric: s.sugarLabel,
                  left: AhaCalculator.formatSugar(
                    first.sugarG,
                    state.unit,
                    lang: state.lang,
                  ),
                  right: AhaCalculator.formatSugar(
                    second.sugarG,
                    state.unit,
                    lang: state.lang,
                  ),
                  boldValues: true,
                ),
                const Divider(),
                _CompareRow(
                  metric: s.energyLabel,
                  left:
                      '${_fmtNum(first.energyKcal, state.lang, decimals: 0)} kkal',
                  right:
                      '${_fmtNum(second.energyKcal, state.lang, decimals: 0)} kkal',
                ),
                const Divider(),
                _CompareRow(
                  metric: s.sodiumLabel,
                  left:
                      '${_fmtNum(first.sodiumMg, state.lang, decimals: 0)} mg',
                  right:
                      '${_fmtNum(second.sodiumMg, state.lang, decimals: 0)} mg',
                ),
                const Divider(),
                _CompareRow(
                  metric: s.satFatLabel,
                  left: '${_fmtNum(first.satFatG, state.lang)} g',
                  right: '${_fmtNum(second.satFatG, state.lang)} g',
                ),
                const Divider(),
                _CompareRow(
                  metric: s.ahaImpactLabel,
                  left: pctA == null
                      ? '-'
                      : '${_fmtNum(pctA, state.lang, decimals: 0)}%',
                  right: pctB == null
                      ? '-'
                      : '${_fmtNum(pctB, state.lang, decimals: 0)}%',
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.butter.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${s.compareDiffLabel} ${s.sugarLabel.toLowerCase()}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        diffText,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DrinkPicker extends StatelessWidget {
  final String label;
  final String value;
  final List<DrinkSimulation> items;
  final ValueChanged<String?> onChanged;

  const _DrinkPicker({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          // Key memastikan pilihan dropdown ikut sinkron saat data Firestore berubah
          key: ValueKey('$label-$value-${items.length}'),
          initialValue: value,
          isExpanded: true,
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: [
            for (final item in items)
              DropdownMenuItem<String>(
                value: item.id,
                child: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _CompareRow extends StatelessWidget {
  final String metric;
  final String left;
  final String right;
  final bool boldValues;

  const _CompareRow({
    required this.metric,
    required this.left,
    required this.right,
    this.boldValues = false,
  });

  @override
  Widget build(BuildContext context) {
    final valStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: boldValues ? FontWeight.w700 : FontWeight.w500,
      color: AppColors.ink,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              metric,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(left, textAlign: TextAlign.right, style: valStyle),
          ),
          Expanded(
            flex: 3,
            child: Text(right, textAlign: TextAlign.right, style: valStyle),
          ),
        ],
      ),
    );
  }
}
