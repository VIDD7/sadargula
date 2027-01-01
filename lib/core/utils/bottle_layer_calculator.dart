import 'dart:math' as math;

import '../constants/app_constants.dart';
import '../../models/bottle_layer.dart';
import '../../models/drink_simulation.dart';

class BottleLayerCalculator {
  BottleLayerCalculator._();

  /// Ambang lapisan mikro: < 1,5% dari skala penuh botol.
  static const double microThresholdRatio = 0.015;

  /// Estimasi proporsi air bila "Air"/"Water" tercantum di urutan ke-2+.
  static const double secondaryWaterFraction = 0.42;

  static final RegExp _skipExplicitPattern = RegExp(
    r'\b(air|water|gula|sugar)\b',
    caseSensitive: false,
  );

  /// Menghitung urutan lapisan bahan dari bawah ke atas sesuai angka pada label.
  /// Untuk layar Bandingkan, isi [scaleMaxMl] dengan max(servingA, servingB).
  static List<BottleLayer> computeLayers(
    DrinkSimulation drink, {
    double? scaleMaxMl,
  }) {
    final servingMl = drink.servingSizeMl > 0 ? drink.servingSizeMl : 250.0;
    final effectiveScale = (scaleMaxMl != null && scaleMaxMl > 0)
        ? scaleMaxMl
        : servingMl;

    final layers = <BottleLayer>[];
    double usedVolumeMl = 0.0;

    // 1. Natrium (dikonversi ke padanan garam dapur NaCl)
    if (drink.sodiumMg > 0) {
      final saltG = (drink.sodiumMg / 1000.0) * AppConstants.sodiumToSaltFactor;
      final volMl = saltG / AppConstants.saltBulkDensity;
      usedVolumeMl += volMl;

      final naTxt = drink.sodiumMg.toStringAsFixed(0);
      final saltTxt = _fmt(saltG, decimals: 2);
      layers.add(
        BottleLayer(
          key: BottleLayerKey.sodiumNacl,
          labelId: 'Natrium (~NaCl)',
          labelEn: 'Sodium (~NaCl)',
          source: LayerSource.measured,
          rawValueText: '$naTxt mg Na (~$saltTxt g NaCl)',
          volumeMl: volMl,
          pctOfServing: (volMl / servingMl) * 100.0,
          isMicro: (volMl / effectiveScale) < microThresholdRatio,
        ),
      );
    }

    // 2. Gula (massa jenis curah pasir kering ~0,85 g/mL)
    if (drink.sugarG > 0) {
      final volMl = drink.sugarG / AppConstants.sugarBulkDensity;
      usedVolumeMl += volMl;

      layers.add(
        BottleLayer(
          key: BottleLayerKey.sugar,
          labelId: 'Gula',
          labelEn: 'Sugar',
          source: LayerSource.measured,
          rawValueText: '${_fmt(drink.sugarG, decimals: 1)} g',
          volumeMl: volMl,
          pctOfServing: (volMl / servingMl) * 100.0,
          isMicro: (volMl / effectiveScale) < microThresholdRatio,
        ),
      );
    }

    // 3. Bahan padat eksplisit (hanya jika % tercetak di label, hindari double-count)
    for (final item in drink.explicitIngredients) {
      if (item.pct <= 0 || _skipExplicitPattern.hasMatch(item.name)) {
        continue;
      }
      final rawVol = (item.pct / 100.0) * servingMl;
      final maxAvailable = math.max(0.0, servingMl - usedVolumeMl);
      final volMl = math.min(rawVol, maxAvailable);
      if (volMl <= 0) continue;

      usedVolumeMl += volMl;
      final pctText = _fmt(item.pct, decimals: 1);
      layers.add(
        BottleLayer(
          key: BottleLayerKey.explicitSolid,
          labelId: '${item.name} ($pctText%)',
          labelEn: '${item.name} ($pctText%)',
          source: LayerSource.measured,
          rawValueText: '${item.name} $pctText%',
          volumeMl: volMl,
          pctOfServing: (volMl / servingMl) * 100.0,
          isMicro: (volMl / effectiveScale) < microThresholdRatio,
        ),
      );
    }

    // Hitung lemak jenuh lebih dulu agar sisa ruang air tidak melebihi sajian
    final satFatVolMl = drink.satFatG > 0
        ? drink.satFatG / AppConstants.satFatDensity
        : 0.0;
    final remainingForWater = math.max(
      0.0,
      servingMl - (usedVolumeMl + satFatVolMl),
    );

    // 4. Air (estimasi) — hanya muncul bila kata "Air"/"Water" ada di komposisi
    final rank = drink.waterRank;
    if (rank != null && remainingForWater > 0) {
      final waterVol = rank == 1
          ? remainingForWater
          : remainingForWater * secondaryWaterFraction;

      layers.add(
        BottleLayer(
          key: BottleLayerKey.waterEst,
          labelId: rank == 1 ? 'Air (est.)' : 'Air (est., urutan #$rank)',
          labelEn: rank == 1 ? 'Water (est.)' : 'Water (est., #$rank)',
          source: LayerSource.estimated,
          rawValueText: rank == 1
              ? 'Urutan #1 (~${_fmt(waterVol, decimals: 0)} mL)'
              : 'Urutan #$rank (~${_fmt(waterVol, decimals: 0)} mL)',
          volumeMl: waterVol,
          pctOfServing: (waterVol / servingMl) * 100.0,
          isMicro: (waterVol / effectiveScale) < microThresholdRatio,
        ),
      );
    }

    // 5. Lemak jenuh (paling atas karena massa jenis ~0,90 g/mL < air)
    if (satFatVolMl > 0) {
      layers.add(
        BottleLayer(
          key: BottleLayerKey.satFat,
          labelId: 'Lemak jenuh',
          labelEn: 'Saturated fat',
          source: LayerSource.measured,
          rawValueText: '${_fmt(drink.satFatG, decimals: 1)} g',
          volumeMl: satFatVolMl,
          pctOfServing: (satFatVolMl / servingMl) * 100.0,
          isMicro: (satFatVolMl / effectiveScale) < microThresholdRatio,
        ),
      );
    }

    return layers;
  }

  static String _fmt(double value, {required int decimals}) {
    if (value % 1 == 0) return value.toStringAsFixed(0);
    return value.toStringAsFixed(decimals).replaceAll(RegExp(r'\.?0+$'), '');
  }
}
