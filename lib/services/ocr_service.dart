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

/// Menggabungkan deteksi area label YOLO11n (`LabelDetectorService`) dengan
/// pengenalan teks on-device Google ML Kit OCR (script Latin).
class OcrService {
  OcrService({LabelDetectorService? detector})
    : _detector = detector ?? LabelDetectorService();

  final LabelDetectorService _detector;
  TextRecognizer? _recognizer;

  TextRecognizer get _textRecognizer =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> recognizeTextFromFile(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognized = await _textRecognizer.processImage(inputImage);
    return recognized.text.trim();
  }

  /// Pipeline CV + OCR:
  /// 1. Deteksi & potong area `nutrition_table` dan `ingredients` via YOLO11n.
  /// 2. Baca teks tiap potongan via ML Kit OCR.
  /// 3. Fallback ke gambar penuh bila salah satu kotak tidak terdeteksi (tetap akurat).
  /// 4. Hapus file potongan sementara segera setelah OCR selesai.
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

      // Jalankan OCR full-image sebagai cadangan jika salah satu bagian belum terbaca
      String rawText;
      if (nutritionText != null && ingredientsText != null) {
        rawText = '$nutritionText\n\n$ingredientsText';
      } else {
        rawText = await recognizeTextFromFile(imagePath);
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
