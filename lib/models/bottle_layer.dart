enum BottleLayerKey { sodiumNacl, sugar, explicitSolid, waterEst, satFat }

enum LayerSource { measured, estimated }

class ExplicitIngredient {
  final String name;
  final double pct; // contoh: 2.0 untuk 2%

  const ExplicitIngredient({required this.name, required this.pct});

  Map<String, dynamic> toMap() => {'name': name, 'pct': pct};

  factory ExplicitIngredient.fromMap(Map<String, dynamic> map) {
    return ExplicitIngredient(
      name: (map['name'] ?? '') as String,
      pct: (map['pct'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class BottleLayer {
  final BottleLayerKey key;
  final String labelId;
  final String labelEn;
  final LayerSource source;
  final String rawValueText;
  final double volumeMl;
  final double pctOfServing;
  final bool isMicro; // true bila < 1,5% skala botol (tampil callout)

  const BottleLayer({
    required this.key,
    required this.labelId,
    required this.labelEn,
    required this.source,
    required this.rawValueText,
    required this.volumeMl,
    required this.pctOfServing,
    required this.isMicro,
  });
}
