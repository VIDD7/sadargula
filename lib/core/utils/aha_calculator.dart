import '../constants/app_constants.dart';
import '../../models/user_profile.dart';

class AhaLimitResult {
  final int age;
  final double? limitG; // null untuk usia < 2 tahun (hindari gula tambahan)
  final String ruleKey;
  final String labelId;
  final String labelEn;

  const AhaLimitResult({
    required this.age,
    required this.limitG,
    required this.ruleKey,
    required this.labelId,
    required this.labelEn,
  });

  String label(AppLanguage lang) => lang == AppLanguage.id ? labelId : labelEn;
}

class WalkingEstimate {
  final int minutes;
  final double usedWeightKg;
  final bool isDefaultWeight;

  const WalkingEstimate({
    required this.minutes,
    required this.usedWeightKg,
    required this.isDefaultWeight,
  });
}

class AhaCalculator {
  AhaCalculator._();

  static int calculateAge(DateTime birthDate, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    int age = ref.year - birthDate.year;
    if (ref.month < birthDate.month ||
        (ref.month == birthDate.month && ref.day < birthDate.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  /// Satu-satunya pedoman batas atas harian gula tambahan: AHA.
  static AhaLimitResult calculateLimit({
    required DateTime birthDate,
    required Gender gender,
  }) {
    final age = calculateAge(birthDate);

    if (age < 2) {
      return AhaLimitResult(
        age: age,
        limitG: null,
        ruleKey: 'aha_under_2',
        labelId: 'AHA (< 2 tahun): hindari gula tambahan',
        labelEn: 'AHA (< 2 years): avoid added sugars',
      );
    }

    if (age <= 18) {
      return AhaLimitResult(
        age: age,
        limitG: AppConstants.ahaChildLimitG,
        ruleKey: 'aha_child_2_18',
        labelId: 'AHA (2–18 tahun): maks. ~25 g/hari',
        labelEn: 'AHA (2–18 years): max ~25 g/day',
      );
    }

    if (gender == Gender.male) {
      return AhaLimitResult(
        age: age,
        limitG: AppConstants.ahaAdultMaleLimitG,
        ruleKey: 'aha_adult_male',
        labelId: 'AHA (pria 19+): maks. ~36 g/hari',
        labelEn: 'AHA (adult male 19+): max ~36 g/day',
      );
    }

    return AhaLimitResult(
      age: age,
      limitG: AppConstants.ahaAdultFemaleLimitG,
      ruleKey: 'aha_adult_female',
      labelId: 'AHA (wanita 19+): maks. ~25 g/hari',
      labelEn: 'AHA (adult female 19+): max ~25 g/day',
    );
  }

  /// Persentase gula minuman terhadap batas AHA (null untuk < 2 tahun).
  static double? percentOfLimit({
    required double sugarG,
    required double? limitG,
  }) {
    if (limitG == null || limitG <= 0) return null;
    return (sugarG / limitG) * 100.0;
  }

  static double toTeaspoons(double sugarG) =>
      sugarG / AppConstants.gramsPerTeaspoon;

  /// Format angka bersih sesuai satuan pilihan (GRAM | SDT).
  static String formatSugar(
    double sugarG,
    SugarUnit unit, {
    AppLanguage lang = AppLanguage.id,
  }) {
    final value = unit == SugarUnit.gram ? sugarG : toTeaspoons(sugarG);
    final raw = value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    final localized = lang == AppLanguage.id ? raw.replaceAll('.', ',') : raw;

    if (unit == SugarUnit.gram) {
      return '$localized g';
    }
    return lang == AppLanguage.id ? '$localized sdt' : '$localized tsp';
  }

  /// Estimasi menit jalan santai (~3,5 MET) dari energi gula (4 kkal/g).
  static WalkingEstimate estimateWalkingMinutes({
    required double sugarG,
    double? weightKg,
  }) {
    final hasCustomWeight = weightKg != null && weightKg > 0;
    final effectiveWeight = hasCustomWeight
        ? weightKg
        : AppConstants.defaultWeightKg;

    final energyKcal = sugarG * AppConstants.sugarKcalPerGram;
    final kcalPerMinute =
        (AppConstants.casualWalkMet * 3.5 * effectiveWeight) / 200.0;
    final minutes = kcalPerMinute > 0
        ? (energyKcal / kcalPerMinute).round()
        : 0;

    return WalkingEstimate(
      minutes: minutes,
      usedWeightKg: effectiveWeight,
      isDefaultWeight: !hasCustomWeight,
    );
  }

  /// Penanda edukatif netral di bagian saran bawah simulasi.
  static List<String> buildNeutralIngredientNotes(
    List<String> ingredients,
    AppLanguage lang,
  ) {
    final joined = ingredients.join(' ').toLowerCase();
    final notes = <String>[];

    final hasAltSugar = RegExp(
      r'sirup glukosa|glucose syrup|fruktosa|fructose|maltodekstrin|maltodextrin|dekstrosa|dextrose|madu|honey',
    ).hasMatch(joined);
    if (hasAltSugar) {
      notes.add(
        lang == AppLanguage.id
            ? 'Memuat gula alternatif/sirup yang tetap dihitung sebagai sumber gula.'
            : 'Contains alternative sugars/syrups that still count toward total sugar.',
      );
    }

    final hasSweetener = RegExp(
      r'sukralosa|sucralose|aspartam|aspartame|asesulfam|acesulfame|sakarin|saccharin|stevia',
    ).hasMatch(joined);
    if (hasSweetener) {
      notes.add(
        lang == AppLanguage.id
            ? 'Memuat pemanis tambahan untuk memberi rasa manis tanpa atau rendah kalori.'
            : 'Contains added sweeteners for sweetness with low or zero calories.',
      );
    }

    final hasCaffeine = RegExp(
      r'kafein|caffeine|ekstrak kopi|coffee extract|ekstrak teh|tea extract',
    ).hasMatch(joined);
    if (hasCaffeine) {
      notes.add(
        lang == AppLanguage.id
            ? 'Berpotensi mengandung kafein alami dari bahan teh/kopi.'
            : 'May contain naturally occurring caffeine from tea or coffee ingredients.',
      );
    }

    final hasMilk = RegExp(r'susu|milk|laktosa|lactose').hasMatch(joined);
    if (hasMilk) {
      notes.add(
        lang == AppLanguage.id
            ? 'Pada produk susu, angka "Gula" di label umumnya mencakup laktosa alami sekaligus gula tambahan.'
            : 'In dairy drinks, the label "Sugar" value generally combines natural lactose and added sugar.',
      );
    }

    return notes;
  }
}
