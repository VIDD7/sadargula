import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/l10n/app_strings.dart';
import '../core/utils/bottle_layer_calculator.dart';
import '../models/bottle_layer.dart';
import '../models/drink_simulation.dart';
import '../models/user_profile.dart';
import 'bottle_painter.dart';

class BottleVisualizer extends StatelessWidget {
  final DrinkSimulation drink;
  final AppLanguage lang;
  final double? scaleMaxMl; // Di Bandingkan, isi max(servingA, servingB)
  final double width;
  final double height;
  final bool showCallouts;
  final bool showScaleLabel;
  final bool showLegend;

  const BottleVisualizer({
    super.key,
    required this.drink,
    required this.lang,
    this.scaleMaxMl,
    this.width = 290,
    this.height = 240,
    this.showCallouts = true,
    this.showScaleLabel = true,
    this.showLegend = true,
  });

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
    final s = AppStrings(lang);
    final effectiveScale = scaleMaxMl ?? drink.servingSizeMl;
    final layers = BottleLayerCalculator.computeLayers(
      drink,
      scaleMaxMl: effectiveScale,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: width,
          height: height,
          child: CustomPaint(
            painter: BottlePainter(
              layers: layers,
              servingSizeMl: drink.servingSizeMl,
              scaleMaxMl: effectiveScale,
              drinkSeed: drink.id.hashCode.abs() + 7,
              showCallouts: showCallouts,
              showScaleLabel: showScaleLabel,
            ),
          ),
        ),
        if (showLegend) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final layer in layers)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _swatchColor(layer.key),
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(color: AppColors.ink, width: 0.8),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      lang == AppLanguage.id ? layer.labelId : layer.labelEn,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (!drink.hasWaterInIngredients) ...[
            const SizedBox(height: 6),
            Text(
              s.noWaterNote,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            s.energyFootnote,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
