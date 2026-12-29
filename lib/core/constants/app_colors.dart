import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Warna utama solid Sadar Gula (Solid Emerald Teal) agar hidup, tegas, & konsisten
  static const Color primary = Color(0xFF0F5247);
  static const Color primarySoft = Color(0xFFE6F0EE);

  // Token netral bersih untuk kanvas, kartu, dan tipografi
  static const Color background = Color(0xFFF4F6F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color soft = Color(0xFFF8FAFC);
  static const Color ink = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
  static const Color segmentTrack = Color(0xFFEBF0F4);

  // Alias aksen diselaraskan ke satu warna solid/lembut yang konsisten
  static const Color accentSoft = primarySoft;
  static const Color periwinkle = primarySoft;
  static const Color blush = soft;
  static const Color mint = primarySoft;
  static const Color butter = primarySoft;

  // Warna lapisan simulasi botol (Material Registry)
  static const Color sodiumFill = Color(0xFFB1C7DF);
  static const Color sugarFill = Color(0xFFE3D9C5);
  static const Color waterFill = Color(0xFFAEDBFA);
  static const Color satFatFill = Color(0xFFEFC558);
}
