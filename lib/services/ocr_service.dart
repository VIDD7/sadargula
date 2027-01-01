import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'label_detector_service.dart';

class LabelOcrResult {
  final String rawText;
  final String? nutritionText;
  final String? ingredientsText;
  final bool detectedNutritionBox;
  final bool detectedIngredientsBox;
  final int inferenceMs;

  const LabelOcrResult({
    required this.rawText,
    this.nutritionText,
    this.ingredientsText,
    this.detectedNutritionBox = false,
    this.detectedIngredientsBox = false,
    this.inferenceMs = 0,
  });

  bool get hasAnyText =>
      rawText.trim().isNotEmpty ||
      (nutritionText?.trim().isNotEmpty ?? false) ||
      (ingredientsText?.trim().isNotEmpty ?? false);
}

class _PositionedLine {
  final String text;
  final double left;
  final double top;
  final double bottom;

  const _PositionedLine({
    required this.text,
    required this.left,
    required this.top,
    required this.bottom,
  });

  double get centerY => (top + bottom) / 2.0;
  double get height => math.max(1.0, bottom - top);
}

/// Menggabungkan deteksi area label YOLO11n (`LabelDetectorService`) dengan
/// pengenalan teks on-device Google ML Kit OCR + rekonstruksi baris spasial.
class OcrService {
  OcrService({LabelDetectorService? detector})
    : _detector = detector ?? LabelDetectorService();

  final LabelDetectorService _detector;
  TextRecognizer? _recognizer;

  TextRecognizer get _textRecognizer =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  /// Menyusun ulang baris teks ML Kit berdasarkan koordinat Y (baris sama) lalu X (kiri -> kanan).
  /// Mengatasi perilaku ML Kit yang sering memisahkan kolom nama gizi (kiri) dan kolom angka (kanan).
  String _reconstructRows(RecognizedText recognized) {
    final lines = <_PositionedLine>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        final text = line.text.trim();
        if (text.isEmpty) continue;
        final box = line.boundingBox;
        lines.add(
          _PositionedLine(
            text: text,
            left: box.left.toDouble(),
            top: box.top.toDouble(),
            bottom: box.bottom.toDouble(),
          ),
        );
      }
    }

    if (lines.isEmpty) return recognized.text.trim();

    // Urutkan dari atas ke bawah
    lines.sort((a, b) => a.centerY.compareTo(b.centerY));

    final rows = <List<_PositionedLine>>[];
    for (final line in lines) {
      bool placed = false;
      for (final row in rows) {
        final avgCenterY =
            row.fold<double>(0.0, (sum, item) => sum + item.centerY) /
            row.length;
        final avgHeight =
            row.fold<double>(0.0, (sum, item) => sum + item.height) /
            row.length;

        // Anggap satu baris bila pusat vertikalnya berdekatan (<= 65% tinggi huruf)
        if ((line.centerY - avgCenterY).abs() <= avgHeight * 0.65) {
          row.add(line);
          placed = true;
          break;
        }
      }
      if (!placed) {
        rows.add([line]);
      }
    }

    final buffer = StringBuffer();
    for (final row in rows) {
      row.sort((a, b) => a.left.compareTo(b.left));
      buffer.writeln(row.map((e) => e.text).join(' '));
    }
    return buffer.toString().trim();
  }

  Future<String> recognizeTextFromFile(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognized = await _textRecognizer.processImage(inputImage);
    return _reconstructRows(recognized);
  }

  /// Langkah pembacaan label dari foto:
  /// 1. Deteksi & potong area tabel gizi dan komposisi memakai YOLO11n.
  /// 2. Baca teks tiap potongan dengan Google ML Kit (susun ulang baris 2 kolom).
  /// 3. Baca seluruh foto sebagai cadangan jika kotak label belum ketemu.
  /// 4. Hapus file potongan sementara segera setelah teks selesai dibaca.
  Future<LabelOcrResult> extractLabelText(String imagePath) async {
    LabelCropResult cropResult = const LabelCropResult();

    try {
      try {
        cropResult = await _detector.detectAndCrop(imagePath);
      } catch (e) {
        debugPrint('[YOLO DETECT FALLBACK] $e');
      }

      String? nutritionText;
      String? ingredientsText;

      if (cropResult.nutritionCropPath != null) {
        final text = await recognizeTextFromFile(cropResult.nutritionCropPath!);
        if (text.isNotEmpty) nutritionText = text;
      }

      if (cropResult.ingredientsCropPath != null) {
        final text = await recognizeTextFromFile(
          cropResult.ingredientsCropPath!,
        );
        if (text.isNotEmpty) ingredientsText = text;
      }

      // Jalankan OCR full-image sebagai cadangan jika salah satu bagian belum terbaca / terlalu pendek
      String rawText;
      if (nutritionText != null &&
          nutritionText.length >= 40 &&
          ingredientsText != null &&
          ingredientsText.length >= 20) {
        rawText = '$nutritionText\n\n$ingredientsText';
      } else {
        rawText = await recognizeTextFromFile(imagePath);
      }

      debugPrint(
        '[OCR PIPELINE] yolo_nutr=${nutritionText != null} '
        'yolo_ing=${ingredientsText != null} '
        'time=${cropResult.inferenceMs}ms '
        'chars=${rawText.length}',
      );
      if (nutritionText != null) {
        debugPrint(
          '[OCR NUTR PREVIEW] ${nutritionText.replaceAll('\n', ' | ').substring(0, math.min(240, nutritionText.length))}',
        );
      }

      return LabelOcrResult(
        rawText: rawText,
        nutritionText: nutritionText,
        ingredientsText: ingredientsText,
        detectedNutritionBox: cropResult.nutritionCropPath != null,
        detectedIngredientsBox: cropResult.ingredientsCropPath != null,
        inferenceMs: cropResult.inferenceMs,
      );
    } finally {
      await cropResult.cleanupTempFiles();
    }
  }

  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
    _detector.dispose();
  }
}
