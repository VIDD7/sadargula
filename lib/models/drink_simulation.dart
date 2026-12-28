import 'bottle_layer.dart';

class DrinkSimulation {
  final String id;
  final String name;
  final double servingSizeMl;
  final double sugarG;
  final double energyKcal;
  final double sodiumMg;
  final double satFatG;
  final List<String> ingredients;
  final List<ExplicitIngredient> explicitIngredients;
  final DateTime createdAt;

  const DrinkSimulation({
    required this.id,
    required this.name,
    required this.servingSizeMl,
    required this.sugarG,
    required this.energyKcal,
    required this.sodiumMg,
    required this.satFatG,
    required this.ingredients,
    this.explicitIngredients = const [],
    required this.createdAt,
  });

  static final RegExp _waterPattern = RegExp(
    r'\b(air|water)\b',
    caseSensitive: false,
  );

  /// Urutan 1-based kata "Air"/"Water" di daftar komposisi, atau null jika tidak ada.
  int? get waterRank {
    for (int i = 0; i < ingredients.length; i++) {
      if (_waterPattern.hasMatch(ingredients[i])) {
        return i + 1;
      }
    }
    return null;
  }

  bool get hasWaterInIngredients => waterRank != null;

  DrinkSimulation copyWith({
    String? id,
    String? name,
    double? servingSizeMl,
    double? sugarG,
    double? energyKcal,
    double? sodiumMg,
    double? satFatG,
    List<String>? ingredients,
    List<ExplicitIngredient>? explicitIngredients,
    DateTime? createdAt,
  }) {
    return DrinkSimulation(
      id: id ?? this.id,
      name: name ?? this.name,
      servingSizeMl: servingSizeMl ?? this.servingSizeMl,
      sugarG: sugarG ?? this.sugarG,
      energyKcal: energyKcal ?? this.energyKcal,
      sodiumMg: sodiumMg ?? this.sodiumMg,
      satFatG: satFatG ?? this.satFatG,
      ingredients: ingredients ?? this.ingredients,
      explicitIngredients: explicitIngredients ?? this.explicitIngredients,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Snapshot teks/angka saja (tanpa foto) untuk disimpan ke Firestore scan_history.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'serving_size_ml': servingSizeMl,
      'sugar_g': sugarG,
      'energy_kcal': energyKcal,
      'sodium_mg': sodiumMg,
      'sat_fat_g': satFatG,
      'ingredients': ingredients,
      'explicit_ingredients': explicitIngredients
          .map((e) => e.toMap())
          .toList(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory DrinkSimulation.fromMap(Map<String, dynamic> map) {
    final rawIngredients = map['ingredients'] as List<dynamic>? ?? [];
    final rawExplicit = map['explicit_ingredients'] as List<dynamic>? ?? [];
    final parsedExplicit = <ExplicitIngredient>[
      for (final item in rawExplicit)
        if (item is Map<String, dynamic>) ExplicitIngredient.fromMap(item),
    ];

    return DrinkSimulation(
      id: (map['id'] ?? '') as String,
      name: (map['name'] ?? '') as String,
      servingSizeMl: (map['serving_size_ml'] as num?)?.toDouble() ?? 250.0,
      sugarG: (map['sugar_g'] as num?)?.toDouble() ?? 0.0,
      energyKcal: (map['energy_kcal'] as num?)?.toDouble() ?? 0.0,
      sodiumMg: (map['sodium_mg'] as num?)?.toDouble() ?? 0.0,
      satFatG: (map['sat_fat_g'] as num?)?.toDouble() ?? 0.0,
      ingredients: rawIngredients.map((e) => e.toString()).toList(),
      explicitIngredients: parsedExplicit,
      createdAt: DateTime.tryParse('${map['created_at']}') ?? DateTime.now(),
    );
  }
}
