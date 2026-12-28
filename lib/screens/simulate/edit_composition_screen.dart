import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/bottle_layer.dart';
import '../../models/drink_simulation.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';

class EditCompositionScreen extends StatefulWidget {
  final DrinkSimulation? initialDrink;
  final String? initialName;

  const EditCompositionScreen({super.key, this.initialDrink, this.initialName});

  @override
  State<EditCompositionScreen> createState() => _EditCompositionScreenState();
}

class _EditCompositionScreenState extends State<EditCompositionScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _servingCtrl;
  late final TextEditingController _sugarCtrl;
  late final TextEditingController _energyCtrl;
  late final TextEditingController _sodiumCtrl;
  late final TextEditingController _satFatCtrl;
  final TextEditingController _newIngredientCtrl = TextEditingController();

  late List<String> _ingredients;

  static final RegExp _explicitPctPattern = RegExp(
    r'^(.+?)\s*\(?\s*(\d+(?:[.,]\d+)?)\s*%\s*\)?\s*$',
  );

  @override
  void initState() {
    super.initState();
    final d = widget.initialDrink;
    _nameCtrl = TextEditingController(
      text: d?.name ?? widget.initialName ?? '',
    );
    _servingCtrl = TextEditingController(
      text: d != null ? _cleanNum(d.servingSizeMl) : '250',
    );
    _sugarCtrl = TextEditingController(
      text: d != null ? _cleanNum(d.sugarG) : '0',
    );
    _energyCtrl = TextEditingController(
      text: d != null ? _cleanNum(d.energyKcal) : '0',
    );
    _sodiumCtrl = TextEditingController(
      text: d != null ? _cleanNum(d.sodiumMg) : '0',
    );
    _satFatCtrl = TextEditingController(
      text: d != null ? _cleanNum(d.satFatG) : '0',
    );
    _ingredients = List<String>.from(d?.ingredients ?? const []);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _servingCtrl.dispose();
    _sugarCtrl.dispose();
    _energyCtrl.dispose();
    _sodiumCtrl.dispose();
    _satFatCtrl.dispose();
    _newIngredientCtrl.dispose();
    super.dispose();
  }

  String _cleanNum(double value) {
    if (value % 1 == 0) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1).replaceAll(RegExp(r'\.?0+$'), '');
  }

  double? _parseDouble(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return 0.0;
    return double.tryParse(cleaned);
  }

  void _addIngredient() {
    final item = _newIngredientCtrl.text.trim();
    if (item.isEmpty) return;
    setState(() {
      _ingredients.add(item);
      _newIngredientCtrl.clear();
    });
  }

  /// Otomatis mengekstrak persen eksplisit bila tertulis di daftar komposisi,
  /// misal "Bubuk Kakao (2%)" atau "Ekstrak Teh 0,5%".
  List<ExplicitIngredient> _extractExplicitIngredients(List<String> items) {
    final result = <ExplicitIngredient>[];
    for (final raw in items) {
      final match = _explicitPctPattern.firstMatch(raw.trim());
      if (match == null) continue;
      final name = (match.group(1) ?? '').replaceAll('(', '').trim();
      final pctRaw = (match.group(2) ?? '').replaceAll(',', '.');
      final pct = double.tryParse(pctRaw) ?? 0.0;
      if (name.isNotEmpty && pct > 0 && pct <= 100) {
        result.add(ExplicitIngredient(name: name, pct: pct));
      }
    }
    return result;
  }

  void _save(AppLanguage lang) {
    final isId = lang == AppLanguage.id;
    final name = _nameCtrl.text.trim();
    final serving = _parseDouble(_servingCtrl.text);
    final sugar = _parseDouble(_sugarCtrl.text);
    final energy = _parseDouble(_energyCtrl.text);
    final sodium = _parseDouble(_sodiumCtrl.text);
    final satFat = _parseDouble(_satFatCtrl.text);

    if (name.isEmpty) {
      _showError(
        isId ? 'Nama minuman wajib diisi.' : 'Drink name is required.',
      );
      return;
    }
    if (serving == null || serving <= 0) {
      _showError(
        isId
            ? 'Takaran saji harus lebih besar dari 0 mL.'
            : 'Serving size must be greater than 0 mL.',
      );
      return;
    }
    if (sugar == null ||
        sugar < 0 ||
        energy == null ||
        energy < 0 ||
        sodium == null ||
        sodium < 0 ||
        satFat == null ||
        satFat < 0) {
      _showError(
        isId
            ? 'Nilai gizi harus berupa angka valid (0 atau lebih).'
            : 'Nutrition values must be valid numbers (0 or higher).',
      );
      return;
    }

    // Ikut tambahkan bahan bila masih tersisa di kotak input
    final pendingIng = _newIngredientCtrl.text.trim();
    final finalIngredients = List<String>.from(_ingredients);
    if (pendingIng.isNotEmpty) {
      finalIngredients.add(pendingIng);
    }

    final updated = DrinkSimulation(
      id: widget.initialDrink?.id ?? '',
      name: name,
      servingSizeMl: serving,
      sugarG: sugar,
      energyKcal: energy,
      sodiumMg: sodium,
      satFatG: satFat,
      ingredients: finalIngredients,
      explicitIngredients: _extractExplicitIngredients(finalIngredients),
      createdAt: widget.initialDrink?.createdAt ?? DateTime.now(),
    );

    Navigator.of(context).pop(updated);
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _numField(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 104,
        leading: TextButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new, size: 15),
          label: Text(
            s.back,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.ink,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 12),
          ),
        ),
        title: Text(s.editCompositionTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.drinkNameLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(hintText: s.drinkNameHint),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _numField(
                            '${s.servingLabel} (mL)',
                            _servingCtrl,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _numField('${s.sugarLabel} (g)', _sugarCtrl),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _numField(
                            '${s.energyLabel} (kkal)',
                            _energyCtrl,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _numField(
                            '${s.sodiumLabel} (mg)',
                            _sodiumCtrl,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _numField('${s.satFatLabel} (g)', _satFatCtrl),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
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
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isId
                          ? 'Urutkan dari bahan paling dominan. Cantumkan "Air" agar lapisan air tampil.'
                          : 'Order from largest to smallest. Include "Water" to show the water layer.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _newIngredientCtrl,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _addIngredient(),
                            decoration: InputDecoration(
                              hintText: s.addIngredientHint,
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _addIngredient,
                          icon: const Icon(Icons.add, size: 20),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.ink,
                            foregroundColor: AppColors.surface,
                            minimumSize: const Size(44, 44),
                          ),
                        ),
                      ],
                    ),
                    if (_ingredients.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (int i = 0; i < _ingredients.length; i++)
                            InputChip(
                              label: Text(
                                '${i + 1}. ${_ingredients[i]}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.ink,
                                ),
                              ),
                              backgroundColor: AppColors.background,
                              side: const BorderSide(color: AppColors.border),
                              deleteIconColor: AppColors.textSecondary,
                              onDeleted: () {
                                setState(() => _ingredients.removeAt(i));
                              },
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(s.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _save(state.lang),
                    child: Text(s.save),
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
