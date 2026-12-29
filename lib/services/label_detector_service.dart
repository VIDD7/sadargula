import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// Kelas objek sesuai urutan persis `data.yaml` hasil training YOLO11n SadarGula.
enum DetectedLabelType {
  ingredients, // class 0
  nutritionTable, // class 1
}

class LabelDetection {
  final DetectedLabelType type;
  final double confidence;

  /// Koordinat bounding box ternormalisasi (0.0 .. 1.0) terhadap gambar asli.
  final double left;
  final double top;
  final double right;
  final double bottom;

  const LabelDetection({
    required this.type,
    required this.confidence,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  double get area => math.max(0.0, right - left) * math.max(0.0, bottom - top);
}

class LabelCropResult {
  final String? nutritionCropPath;
  final String? ingredientsCropPath;
  final List<LabelDetection> detections;
  final int inferenceMs;

  const LabelCropResult({
    this.nutritionCropPath,
    this.ingredientsCropPath,
    this.detections = const [],
    this.inferenceMs = 0,
  });

  /// Hapus file potongan sementara segera setelah OCR selesai (menjaga privasi).
  Future<void> cleanupTempFiles() async {
    for (final path in [nutritionCropPath, ingredientsCropPath]) {
      if (path == null || path.isEmpty) continue;
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {
        // Abaikan jika file sudah dibersihkan sistem.
      }
    }
  }
}

class _LetterboxInfo {
  final img.Image canvas;
  final double scale;
  final int padX;
  final int padY;
  final int origW;
  final int origH;

  const _LetterboxInfo({
    required this.canvas,
    required this.scale,
    required this.padX,
    required this.padY,
    required this.origW,
    required this.origH,
  });
}

/// Menjalankan model YOLO11n (.tflite) on-device untuk mendeteksi dan memotong
/// area Tabel Informasi Nilai Gizi (`nutrition_table`) dan Komposisi (`ingredients`).
class LabelDetectorService {
  static const String modelAssetPath = 'assets/models/yolo11n_label.tflite';
  static const int inputSize = 640;

  Interpreter? _interpreter;
  bool _loadAttempted = false;

  Future<bool> _ensureLoaded() async {
    if (_interpreter != null) return true;
    if (_loadAttempted) return false;
    _loadAttempted = true;

    try {
      final options = InterpreterOptions()..threads = 4;
      _interpreter = await Interpreter.fromAsset(
        modelAssetPath,
        options: options,
      );
      return true;
    } catch (e) {
      debugPrint('[YOLO TFLITE LOAD ERROR] $e');
      return false;
    }
  }

  /// Mendeteksi label pada [imagePath] lalu menyimpan potongan area dengan margin aman.
  Future<LabelCropResult> detectAndCrop(
    String imagePath, {
    double confidenceThreshold = 0.25,
    double iouThreshold = 0.45,
    double marginRatio = 0.10,
  }) async {
    final ready = await _ensureLoaded();
    if (!ready || _interpreter == null) {
      return const LabelCropResult();
    }

    final rawBytes = await File(imagePath).readAsBytes();
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return const LabelCropResult();
    }

    // Pastikan orientasi EXIF kamera HP sudah tegak sebelum masuk ke model YOLO
    final upright = img.bakeOrientation(decoded);
    final letterbox = _buildLetterbox(upright, inputSize);

    // Deteksi otomatis layout tensor input: NCHW [1, 3, 640, 640] (LiteRT) vs NHWC [1, 640, 640, 3]
    final inShape = _interpreter!.getInputTensor(0).shape;
    final outShape = _interpreter!.getOutputTensor(0).shape;
    if (inShape.length != 4 || outShape.length != 3) {
      debugPrint('[YOLO TFLITE] Bentuk tensor tidak dikenali: in=$inShape out=$outShape');
      return const LabelCropResult();
    }

    final isNchw = inShape[1] == 3;
    final inputBuffer = Float32List(1 * 3 * inputSize * inputSize);
    final planeSize = inputSize * inputSize;

    if (isNchw) {
      // Tata letak NCHW [1, 3, H, W] standar export Ultralytics LiteRT
      for (int y = 0; y < inputSize; y++) {
        final rowOffset = y * inputSize;
        for (int x = 0; x < inputSize; x++) {
          final pixel = letterbox.canvas.getPixel(x, y);
          final idx = rowOffset + x;
          inputBuffer[idx] = pixel.r / 255.0;
          inputBuffer[planeSize + idx] = pixel.g / 255.0;
          inputBuffer[2 * planeSize + idx] = pixel.b / 255.0;
        }
      }
    } else {
      // Tata letak NHWC [1, H, W, 3] standar TFLite klasik
      int idx = 0;
      for (int y = 0; y < inputSize; y++) {
        for (int x = 0; x < inputSize; x++) {
          final pixel = letterbox.canvas.getPixel(x, y);
          inputBuffer[idx++] = pixel.r / 255.0;
          inputBuffer[idx++] = pixel.g / 255.0;
          inputBuffer[idx++] = pixel.b / 255.0;
        }
      }
    }

    final input = inputBuffer.reshape(inShape);

    final dim1 = outShape[1];
    final dim2 = outShape[2];
    final outputBuffer = Float32List(1 * dim1 * dim2);
    final output = outputBuffer.reshape(outShape);

    final stopwatch = Stopwatch()..start();
    _interpreter!.run(input, output);
    stopwatch.stop();

    debugPrint(
      '[YOLO TFLITE] OK in=$inShape out=$outShape time=${stopwatch.elapsedMilliseconds}ms',
    );

    final detections = _decodeYoloOutput(
      matrix: output[0] as List<dynamic>,
      dim1: dim1,
      dim2: dim2,
      letterbox: letterbox,
      confidenceThreshold: confidenceThreshold,
      iouThreshold: iouThreshold,
    );

    LabelDetection? bestNutrition;
    LabelDetection? bestIngredients;
    for (final det in detections) {
      if (det.type == DetectedLabelType.nutritionTable) {
        if (bestNutrition == null || det.confidence > bestNutrition.confidence) {
          bestNutrition = det;
        }
      } else {
        if (bestIngredients == null ||
            det.confidence > bestIngredients.confidence) {
          bestIngredients = det;
        }
      }
    }

    final tempDir = await getTemporaryDirectory();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    String? nutritionCropPath;
    String? ingredientsCropPath;

    if (bestNutrition != null) {
      debugPrint(
        '[YOLO BOX] nutrition_table conf=${bestNutrition.confidence.toStringAsFixed(2)} '
        'rect=(${bestNutrition.left.toStringAsFixed(2)}, ${bestNutrition.top.toStringAsFixed(2)}, '
        '${bestNutrition.right.toStringAsFixed(2)}, ${bestNutrition.bottom.toStringAsFixed(2)})',
      );
      nutritionCropPath = await _saveCrop(
        source: upright,
        det: bestNutrition,
        marginRatio: marginRatio,
        outputPath: '${tempDir.path}/crop_nutr_$stamp.jpg',
      );
    }
    if (bestIngredients != null) {
      debugPrint(
        '[YOLO BOX] ingredients conf=${bestIngredients.confidence.toStringAsFixed(2)} '
        'rect=(${bestIngredients.left.toStringAsFixed(2)}, ${bestIngredients.top.toStringAsFixed(2)}, '
        '${bestIngredients.right.toStringAsFixed(2)}, ${bestIngredients.bottom.toStringAsFixed(2)})',
      );
      ingredientsCropPath = await _saveCrop(
        source: upright,
        det: bestIngredients,
        marginRatio: marginRatio,
        outputPath: '${tempDir.path}/crop_ing_$stamp.jpg',
      );
    }

    return LabelCropResult(
      nutritionCropPath: nutritionCropPath,
      ingredientsCropPath: ingredientsCropPath,
      detections: detections,
      inferenceMs: stopwatch.elapsedMilliseconds,
    );
  }

  /// Resize proporsional dengan padding abu-abu (114) sesuai standar Ultralytics YOLO11.
  _LetterboxInfo _buildLetterbox(img.Image src, int targetSize) {
    final scale = math.min(targetSize / src.width, targetSize / src.height);
    final newW = math.max(1, (src.width * scale).round());
    final newH = math.max(1, (src.height * scale).round());

    final resized = img.copyResize(
      src,
      width: newW,
      height: newH,
      interpolation: img.Interpolation.linear,
    );

    final canvas = img.Image(width: targetSize, height: targetSize);
    img.fill(canvas, color: img.ColorRgb8(114, 114, 114));

    final padX = ((targetSize - newW) / 2).floor();
    final padY = ((targetSize - newH) / 2).floor();
    img.compositeImage(canvas, resized, dstX: padX, dstY: padY);

    return _LetterboxInfo(
      canvas: canvas,
      scale: scale,
      padX: padX,
      padY: padY,
      origW: src.width,
      origH: src.height,
    );
  }

  /// Mendukung output YOLO bentuk [1, 6, 8400] (channels-first) maupun [1, 8400, 6].
  List<LabelDetection> _decodeYoloOutput({
    required List<dynamic> matrix,
    required int dim1,
    required int dim2,
    required _LetterboxInfo letterbox,
    required double confidenceThreshold,
    required double iouThreshold,
  }) {
    final channelsFirst = dim1 < dim2;
    final numChannels = channelsFirst ? dim1 : dim2;
    final numBoxes = channelsFirst ? dim2 : dim1;
    if (numChannels < 6) return const [];

    double readVal(int channel, int boxIdx) => channelsFirst
        ? (matrix[channel][boxIdx] as num).toDouble()
        : (matrix[boxIdx][channel] as num).toDouble();

    // Cek apakah koordinat model dalam skala 0..1 atau piksel 0..640
    double maxCoord = 0.0;
    final sampleStep = math.max(1, numBoxes ~/ 100);
    for (int i = 0; i < numBoxes; i += sampleStep) {
      maxCoord = math.max(maxCoord, readVal(0, i).abs());
      maxCoord = math.max(maxCoord, readVal(2, i).abs());
    }
    final isNormalized = maxCoord <= 2.0;

    final candidates = <LabelDetection>[];
    for (int i = 0; i < numBoxes; i++) {
      final scoreIng = readVal(4, i);
      final scoreNutr = readVal(5, i);

      final isNutrition = scoreNutr >= scoreIng;
      final bestScore = isNutrition ? scoreNutr : scoreIng;
      if (bestScore < confidenceThreshold) continue;

      final rawCx = readVal(0, i) * (isNormalized ? inputSize : 1.0);
      final rawCy = readVal(1, i) * (isNormalized ? inputSize : 1.0);
      final rawW = readVal(2, i) * (isNormalized ? inputSize : 1.0);
      final rawH = readVal(3, i) * (isNormalized ? inputSize : 1.0);

      // Kembalikan koordinat dari ruang letterbox 640x640 ke gambar asli (0..1)
      final x1 = ((rawCx - rawW / 2 - letterbox.padX) / letterbox.scale) /
          letterbox.origW;
      final y1 = ((rawCy - rawH / 2 - letterbox.padY) / letterbox.scale) /
          letterbox.origH;
      final x2 = ((rawCx + rawW / 2 - letterbox.padX) / letterbox.scale) /
          letterbox.origW;
      final y2 = ((rawCy + rawH / 2 - letterbox.padY) / letterbox.scale) /
          letterbox.origH;

      final clampedLeft = x1.clamp(0.0, 1.0);
      final clampedTop = y1.clamp(0.0, 1.0);
      final clampedRight = x2.clamp(0.0, 1.0);
      final clampedBottom = y2.clamp(0.0, 1.0);

      if (clampedRight <= clampedLeft || clampedBottom <= clampedTop) continue;

      candidates.add(
        LabelDetection(
          type: isNutrition
              ? DetectedLabelType.nutritionTable
              : DetectedLabelType.ingredients,
          confidence: bestScore,
          left: clampedLeft,
          top: clampedTop,
          right: clampedRight,
          bottom: clampedBottom,
        ),
      );
    }

    return _applyNms(candidates, iouThreshold);
  }

  /// Non-Maximum Suppression sederhana per kelas untuk menghilangkan kotak ganda.
  List<LabelDetection> _applyNms(
    List<LabelDetection> detections,
    double iouThreshold,
  ) {
    final sorted = List<LabelDetection>.from(detections)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    final kept = <LabelDetection>[];

    for (final candidate in sorted) {
      bool overlaps = false;
      for (final existing in kept) {
        if (existing.type == candidate.type &&
            _computeIoU(existing, candidate) > iouThreshold) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) {
        kept.add(candidate);
      }
    }
    return kept;
  }

  double _computeIoU(LabelDetection a, LabelDetection b) {
    final interLeft = math.max(a.left, b.left);
    final interTop = math.max(a.top, b.top);
    final interRight = math.min(a.right, b.right);
    final interBottom = math.min(a.bottom, b.bottom);

    final interW = math.max(0.0, interRight - interLeft);
    final interH = math.max(0.0, interBottom - interTop);
    final interArea = interW * interH;
    if (interArea <= 0) return 0.0;

    final unionArea = a.area + b.area - interArea;
    return unionArea > 0 ? interArea / unionArea : 0.0;
  }

  Future<String> _saveCrop({
    required img.Image source,
    required LabelDetection det,
    required double marginRatio,
    required String outputPath,
  }) async {
    final boxW = det.right - det.left;
    final boxH = det.bottom - det.top;

    // Margin tambahan ~6% agar angka di sisi tepi tabel tidak terpotong sebelum OCR
    final padW = boxW * marginRatio;
    final padH = boxH * marginRatio;

    final x = ((det.left - padW).clamp(0.0, 1.0) * source.width).floor();
    final y = ((det.top - padH).clamp(0.0, 1.0) * source.height).floor();
    final right = ((det.right + padW).clamp(0.0, 1.0) * source.width).ceil();
    final bottom = ((det.bottom + padH).clamp(0.0, 1.0) * source.height).ceil();

    final cropW = math.max(1, right - x);
    final cropH = math.max(1, bottom - y);

    final cropped = img.copyCrop(
      source,
      x: x,
      y: y,
      width: cropW,
      height: cropH,
    );
    await File(outputPath).writeAsBytes(img.encodeJpg(cropped, quality: 92));
    return outputPath;
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}
