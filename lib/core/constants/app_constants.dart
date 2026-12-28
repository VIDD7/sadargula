class AppConstants {
  AppConstants._();

  // Pedoman tunggal: AHA (American Heart Association)
  static const double ahaChildLimitG = 25.0; // 2-18 tahun
  static const double ahaAdultMaleLimitG = 36.0; // 19+ tahun pria
  static const double ahaAdultFemaleLimitG = 25.0; // 19+ tahun wanita

  // Konversi satuan & aktivitas edukatif
  static const double gramsPerTeaspoon = 4.0;
  static const double sugarKcalPerGram = 4.0;
  static const double casualWalkMet = 3.5;
  static const double defaultWeightKg = 60.0;

  // Massa jenis konversi massa → volume (g/mL)
  static const double sugarBulkDensity = 0.85;
  static const double satFatDensity = 0.90;
  static const double saltBulkDensity = 1.20;
  static const double sodiumToSaltFactor = 2.542;

  // Retensi riwayat sesi chat AI
  static const int chatRetentionDays = 30;

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );
}
