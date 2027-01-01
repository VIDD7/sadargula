import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/drink_simulation.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../../services/api_service.dart';
import '../../services/ocr_service.dart';
import 'edit_composition_screen.dart';
import 'scan_preview_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final TextEditingController _nameCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final OcrService _ocrService = OcrService();
  late final AnimationController _scanLineCtrl;

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _selectedCameraIndex = 0;

  bool _isTabActive = false;
  bool _isAppResumed = true;
  bool _isRouteCovered = false;
  bool _isInitializing = false;
  bool _isCapturing = false;
  bool _isPickingImage = false;
  bool _isProcessingScan = false;
  bool _isFlashOn = false;
  bool _permissionDenied = false;

  int _cameraToken = 0;
  String? _cameraError;
  String? _processingImagePath;
  String _processingStatusText = '';

  bool get _shouldCameraRun =>
      _isTabActive &&
      _isAppResumed &&
      !_isRouteCovered &&
      !_isPickingImage &&
      !_isProcessingScan;

  bool get _isBackCamera {
    if (_cameras.isEmpty || _selectedCameraIndex >= _cameras.length) {
      return false;
    }
    return _cameras[_selectedCameraIndex].lensDirection ==
        CameraLensDirection.back;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanLineCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scanLineCtrl.dispose();
    _cameraToken++;
    final old = _controller;
    _controller = null;
    old?.dispose();
    _ocrService.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppResumed = true;
      if (_shouldCameraRun &&
          _controller == null &&
          !_isInitializing &&
          !_permissionDenied) {
        _startCamera();
      }
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Jangan dispose saat dialog izin kamera atau galeri sedang terbuka.
      if (_isInitializing || _isPickingImage) return;
      _isAppResumed = false;
      _stopCamera();
    }
  }

  Future<void> _startCamera() async {
    final token = ++_cameraToken;
    final previous = _controller;
    _controller = null;

    if (mounted) {
      setState(() {
        _isInitializing = true;
        _isFlashOn = false;
        _cameraError = null;
      });
    } else {
      _isInitializing = true;
      _isFlashOn = false;
    }

    if (previous != null) {
      try {
        await previous.dispose();
      } catch (_) {
        // Abaikan bila controller sebelumnya sudah dilepas sistem.
      }
    }

    if (!mounted || token != _cameraToken || !_shouldCameraRun) {
      _isInitializing = false;
      return;
    }

    final isId = context.read<AppState>().lang == AppLanguage.id;

    try {
      if (_cameras.isEmpty) {
        final available = await availableCameras();
        if (!mounted || token != _cameraToken || !_shouldCameraRun) {
          _isInitializing = false;
          return;
        }
        _cameras = available;

        final backIdx = _cameras.indexWhere(
          (cam) => cam.lensDirection == CameraLensDirection.back,
        );
        _selectedCameraIndex = backIdx != -1 ? backIdx : 0;
      }

      if (_cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _cameraError = isId
              ? 'Kamera tidak tersedia di perangkat ini.'
              : 'No camera available on this device.';
        });
        return;
      }

      final description = _cameras[_selectedCameraIndex];
      final nextController = CameraController(
        description,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await nextController.initialize();

      if (!mounted || token != _cameraToken || !_shouldCameraRun) {
        await nextController.dispose();
        _isInitializing = false;
        return;
      }

      setState(() {
        _controller = nextController;
        _isInitializing = false;
        _permissionDenied = false;
        _cameraError = null;
      });
    } on CameraException catch (e) {
      if (!mounted || token != _cameraToken) {
        _isInitializing = false;
        return;
      }

      final isDenied =
          e.code == 'CameraAccessDenied' ||
          e.code == 'CameraAccessDeniedWithoutPrompt' ||
          e.code == 'CameraAccessRestricted';

      setState(() {
        _isInitializing = false;
        _permissionDenied = isDenied;
        _cameraError = isDenied
            ? (isId
                  ? 'Izin kamera ditolak. Aktifkan izin kamera di Pengaturan HP atau gunakan Galeri / Input Manual.'
                  : 'Camera permission denied. Enable it in device Settings or use Gallery / Manual Input.')
            : (isId
                  ? 'Kamera gagal dibuka. Coba lagi atau gunakan Galeri.'
                  : 'Failed to open camera. Try again or use Gallery.');
      });
    } catch (_) {
      if (!mounted || token != _cameraToken) {
        _isInitializing = false;
        return;
      }
      setState(() {
        _isInitializing = false;
        _cameraError = isId
            ? 'Terjadi kendala saat menyiapkan kamera.'
            : 'Unable to initialize camera.';
      });
    }
  }

  Future<void> _stopCamera() async {
    _cameraToken++;
    final previous = _controller;
    _controller = null;
    _isInitializing = false;
    _isFlashOn = false;

    if (mounted) {
      setState(() {});
    }

    if (previous != null) {
      try {
        await previous.dispose();
      } catch (_) {
        // Abaikan bila controller sudah dilepas sistem.
      }
    }
  }

  void _retryCamera() {
    _permissionDenied = false;
    _startCamera();
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!_isBackCamera) return;

    final nextFlash = !_isFlashOn;
    try {
      await controller.setFlashMode(
        nextFlash ? FlashMode.torch : FlashMode.off,
      );
      if (!mounted) return;
      setState(() => _isFlashOn = nextFlash);
    } on CameraException catch (_) {
      // Beberapa perangkat tidak mendukung mode torch.
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializing || _isCapturing) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _startCamera();
  }

  /// Membaca foto label: deteksi area label -> baca teks -> ubah jadi angka gizi.
  Future<_ScanAnalysisResult> _analyzePhoto(
    AppState state,
    String imagePath,
  ) async {
    final isId = state.lang == AppLanguage.id;
    final customName = _nameCtrl.text.trim();
    final fallbackName = customName.isNotEmpty
        ? customName
        : (isId ? 'Minuman Hasil Scan' : 'Scanned Drink');

    final emptyFallback = DrinkSimulation(
      id: '',
      name: fallbackName,
      servingSizeMl: 250,
      sugarG: 0,
      energyKcal: 0,
      sodiumMg: 0,
      satFatG: 0,
      ingredients: const [],
      createdAt: DateTime.now(),
    );

    LabelOcrResult ocr;
    try {
      ocr = await _ocrService.extractLabelText(imagePath);
    } catch (e) {
      debugPrint('[OCR PIPELINE ERROR] $e');
      return _ScanAnalysisResult(
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Gagal membaca teks dari gambar. Silakan koreksi melalui tombol Edit.'
              : 'Failed to read text from image. Please adjust via Edit.',
        ],
      );
    }

    if (!ocr.hasAnyText) {
      return _ScanAnalysisResult(
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Teks label tidak terbaca pada foto. Pastikan foto tajam atau gunakan tombol Edit.'
              : 'No label text detected. Ensure the photo is clear or tap Edit.',
        ],
      );
    }

    if (mounted) {
      setState(() {
        _processingStatusText = isId
            ? 'Menghitung takaran gula...'
            : 'Calculating sugar values...';
      });
    }

    try {
      final parsed = await state.parseNutritionText(
        rawText: ocr.rawText,
        nutritionText: ocr.nutritionText,
        ingredientsText: ocr.ingredientsText,
        drinkName: customName.isNotEmpty ? customName : null,
      );

      final resolvedName = customName.isNotEmpty
          ? customName
          : (parsed.simulation.name.isNotEmpty
                ? parsed.simulation.name
                : fallbackName);

      return _ScanAnalysisResult(
        draft: parsed.simulation.copyWith(
          id: '',
          name: resolvedName,
          createdAt: DateTime.now(),
        ),
        warnings: parsed.warnings,
      );
    } on ApiException catch (_) {
      return _ScanAnalysisResult(
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Label belum dapat diproses otomatis. Isi angka label lewat tombol Edit.'
              : 'Could not process the label automatically. Enter values via Edit.',
        ],
      );
    } catch (e) {
      debugPrint('[PARSE NUTRITION ERROR] $e');
      return _ScanAnalysisResult(
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Label belum terbaca sempurna. Lengkapi angka lewat tombol Edit.'
              : 'Could not read all values. Complete them via Edit.',
        ],
      );
    }
  }

  Future<void> _capturePhoto(AppState state) async {
    if (_isCapturing || _isPickingImage || _isProcessingScan) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      _retryCamera();
      return;
    }

    setState(() => _isCapturing = true);
    String? capturedPath;

    try {
      final photo = await controller.takePicture();
      capturedPath = photo.path;
    } on CameraException catch (_) {
      if (!mounted) return;
      final isId = state.lang == AppLanguage.id;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? 'Gagal mengambil foto. Silakan coba lagi.'
                : 'Failed to capture photo. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }

    if (capturedPath == null || !mounted) return;
    await _openPreviewWithPhoto(
      state: state,
      imagePath: capturedPath,
      deleteOnReturn: true,
    );
  }

  Future<void> _pickFromGallery(AppState state) async {
    if (_isPickingImage || _isCapturing || _isProcessingScan) return;

    _isPickingImage = true;
    await _stopCamera();

    String? pickedPath;
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 88,
      );
      pickedPath = picked?.path;
    } catch (_) {
      if (mounted) {
        final isId = state.lang == AppLanguage.id;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isId ? 'Gagal membuka galeri.' : 'Failed to open gallery.',
            ),
          ),
        );
      }
    } finally {
      _isPickingImage = false;
    }

    if (!mounted) return;
    if (pickedPath == null) {
      if (_shouldCameraRun) {
        _startCamera();
      }
      return;
    }

    await _openPreviewWithPhoto(
      state: state,
      imagePath: pickedPath,
      deleteOnReturn: false,
    );
  }

  Future<void> _openPreviewWithPhoto({
    required AppState state,
    required String imagePath,
    required bool deleteOnReturn,
  }) async {
    final isId = state.lang == AppLanguage.id;
    _isRouteCovered = true;
    if (mounted) {
      setState(() {
        _isProcessingScan = true;
        _processingImagePath = imagePath;
        _processingStatusText = isId
            ? 'Mengenali angka pada foto...'
            : 'Recognizing numbers on photo...';
      });
      _scanLineCtrl.repeat(reverse: true);
    } else {
      _isProcessingScan = true;
      _processingImagePath = imagePath;
    }
    await _stopCamera();

    final analysis = await _analyzePhoto(state, imagePath);
    if (!mounted) {
      _isProcessingScan = false;
      _processingImagePath = null;
      _isRouteCovered = false;
      return;
    }

    _scanLineCtrl.stop();
    setState(() {
      _isProcessingScan = false;
      _processingImagePath = null;
      _processingStatusText = '';
    });
    state.setPendingScan(analysis.draft);

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScanPreviewScreen(
          initialDrink: analysis.draft,
          previewImagePath: imagePath,
          parseWarnings: analysis.warnings,
        ),
      ),
    );

    // Hapus file foto sementara dari kamera agar tidak menumpuk di cache.
    if (deleteOnReturn) {
      try {
        final file = File(imagePath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {
        // Abaikan bila file sudah dibersihkan sistem.
      }
    }

    _isRouteCovered = false;
    if (mounted && _shouldCameraRun) {
      _startCamera();
    }
  }

  Future<void> _openManualInput(AppState state) async {
    _isRouteCovered = true;
    await _stopCamera();
    if (!mounted) return;

    final manual = await Navigator.of(context).push<DrinkSimulation>(
      MaterialPageRoute<DrinkSimulation>(
        builder: (_) =>
            EditCompositionScreen(initialName: _nameCtrl.text.trim()),
      ),
    );

    if (manual != null && mounted) {
      state.setPendingScan(manual);
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ScanPreviewScreen(initialDrink: manual),
        ),
      );
    }

    _isRouteCovered = false;
    if (mounted && _shouldCameraRun) {
      _startCamera();
    }
  }

  Widget _buildCameraPreview(CameraController controller) {
    final previewSize = controller.value.previewSize;
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;

    if (previewSize == null) {
      final ratio = controller.value.aspectRatio;
      return Center(
        child: AspectRatio(
          aspectRatio: isPortrait && ratio > 1 ? 1 / ratio : ratio,
          child: CameraPreview(controller),
        ),
      );
    }

    // Orientasi sensor Android umumnya landscape; tukar dimensi saat layar portrait.
    final shorter = previewSize.width < previewSize.height
        ? previewSize.width
        : previewSize.height;
    final longer = previewSize.width > previewSize.height
        ? previewSize.width
        : previewSize.height;
    final childWidth = isPortrait ? shorter : longer;
    final childHeight = isPortrait ? longer : shorter;

    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: childWidth,
          height: childHeight,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  Widget _buildProcessingOverlay(bool isId) {
    final photoPath = _processingImagePath;
    final hasPhoto =
        photoPath != null &&
        photoPath.isNotEmpty &&
        File(photoPath).existsSync();
    final statusSubtitle = _processingStatusText.isNotEmpty
        ? _processingStatusText
        : (isId
              ? 'Mengenali angka pada foto...'
              : 'Recognizing numbers on photo...');

    return Stack(
      fit: StackFit.expand,
      children: [
        // Tampilkan foto yang baru diambil agar pengguna melihat labelnya sedang dipindai
        if (hasPhoto)
          Image.file(
            File(photoPath),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(color: AppColors.primary),
          )
        else
          Container(color: AppColors.primary),

        // Lapisan gelap merata agar bingkai dan garis pindai terlihat tegas
        Container(color: const Color(0xFF0A241F).withValues(alpha: 0.58)),

        // Kotak fokus + garis pindai bergerak halus naik-turun
        Center(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 72),
            child: SizedBox(
              width: 248,
              height: 196,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedBuilder(
                      animation: _scanLineCtrl,
                      builder: (context, _) {
                        final topPos = 10 + (_scanLineCtrl.value * 168);
                        return Stack(
                          children: [
                            Positioned(
                              top: topPos,
                              left: 8,
                              right: 8,
                              child: Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.9,
                                      ),
                                      blurRadius: 10,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(painter: _CornerBracketsPainter()),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Kartu status solid di bagian bawah bingkai
        Positioned(
          left: 14,
          right: 14,
          bottom: 14,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isId
                                    ? 'Membaca Tabel Gizi'
                                    : 'Reading Nutrition Label',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                statusSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    minHeight: 3,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildViewfinder(BuildContext context, AppState state) {
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final controller = _controller;
    final isLive = controller != null && controller.value.isInitialized;
    final isBusy = _isCapturing || _isPickingImage || _isProcessingScan;

    return Container(
      height: 430,
      decoration: BoxDecoration(
        color: const Color(0xFF151B23),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_isProcessingScan)
              _buildProcessingOverlay(isId)
            else if (isLive)
              _buildCameraPreview(controller)
            else if (_isInitializing)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isId ? 'Menyiapkan kamera...' : 'Starting camera...',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                ],
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 72),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      size: 38,
                      color: Colors.white60,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _cameraError ??
                          (isId
                              ? 'Kamera belum aktif.'
                              : 'Camera is not active.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.white70,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _retryCamera,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      icon: const Icon(Icons.refresh, size: 17),
                      label: Text(isId ? 'Coba Lagi' : 'Retry'),
                    ),
                  ],
                ),
              ),

            if (isLive) ...[
              // Petunjuk singkat di bagian atas bingkai kamera
              Positioned(
                top: 12,
                left: 14,
                right: _cameras.length > 1 ? 58 : 14,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.52),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      s.scanFrameHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),

              if (_cameras.length > 1)
                Positioned(
                  top: 10,
                  right: 10,
                  child: _OverlayIconButton(
                    icon: Icons.cameraswitch_outlined,
                    tooltip: isId ? 'Ganti kamera' : 'Switch camera',
                    onPressed: _switchCamera,
                  ),
                ),

              // Bingkai siku fokus di 4 sudut kamera
              IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 54),
                  child: SizedBox(
                    width: 248,
                    height: 196,
                    child: CustomPaint(painter: _CornerBracketsPainter()),
                  ),
                ),
              ),
            ],

            // Kontrol bawah di dalam bingkai kamera: Galeri | Ambil Foto | Kilat
            if (!_isProcessingScan)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.68),
                      ],
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _CameraDockButton(
                        icon: Icons.photo_library_outlined,
                        label: s.btnGallery,
                        onTap: isBusy ? null : () => _pickFromGallery(state),
                      ),
                      _ShutterButton(
                        isCapturing: _isCapturing,
                        isEnabled: !isBusy && isLive,
                        tooltip: isId ? 'Ambil Foto' : 'Capture',
                        onTap: () => _capturePhoto(state),
                      ),
                      if (isLive && _isBackCamera)
                        _CameraDockButton(
                          icon: _isFlashOn
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                          label: isId ? 'Kilat' : 'Flash',
                          isActive: _isFlashOn,
                          onTap: isBusy ? null : _toggleFlash,
                        )
                      else
                        const SizedBox(width: 60),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isTabActive = state.currentTabIndex == 2;

    if (isTabActive != _isTabActive) {
      _isTabActive = isTabActive;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_isTabActive && _shouldCameraRun) {
          _startCamera();
        } else {
          _stopCamera();
        }
      });
    }

    final isBusy = _isCapturing || _isPickingImage || _isProcessingScan;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Text(
          s.scanTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                  decoration: InputDecoration(
                    hintText: s.drinkNameHint,
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildViewfinder(context, state),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: isBusy ? null : () => _openManualInput(state),
            icon: const Icon(Icons.edit_note_outlined, size: 20),
            label: Text(s.btnManualInput),
          ),
        ),
      ],
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.5),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 19, color: Colors.white),
        constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
        padding: EdgeInsets.zero,
      ),
    );
  }
}

class _CameraDockButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback? onTap;

  const _CameraDockButton({
    required this.icon,
    required this.label,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.primary
                        : Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(
                        alpha: isActive ? 0.9 : 0.35,
                      ),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(icon, size: 21, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  final bool isCapturing;
  final bool isEnabled;
  final String tooltip;
  final VoidCallback onTap;

  const _ShutterButton({
    required this.isCapturing,
    required this.isEnabled,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: isEnabled ? onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: isEnabled ? 1.0 : 0.45,
          child: Container(
            width: 68,
            height: 68,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              color: Colors.black.withValues(alpha: 0.2),
            ),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              alignment: Alignment.center,
              child: isCapturing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.primary,
                      ),
                    )
                  : const Icon(
                      Icons.camera_alt_rounded,
                      size: 26,
                      color: AppColors.primary,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double len = 26;
    const double r = 10;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Kiri atas
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Kanan atas
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, 0)
        ..lineTo(size.width - r, 0)
        ..quadraticBezierTo(size.width, 0, size.width, r)
        ..lineTo(size.width, len),
      paint,
    );
    // Kiri bawah
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - len)
        ..lineTo(0, size.height - r)
        ..quadraticBezierTo(0, size.height, r, size.height)
        ..lineTo(len, size.height),
      paint,
    );
    // Kanan bawah
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, size.height)
        ..lineTo(size.width - r, size.height)
        ..quadraticBezierTo(size.width, size.height, size.width, size.height - r)
        ..lineTo(size.width, size.height - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Menampung hasil sementara pembacaan foto label sebelum masuk halaman pratinjau.
class _ScanAnalysisResult {
  final DrinkSimulation draft;
  final List<String> warnings;

  const _ScanAnalysisResult({
    required this.draft,
    this.warnings = const [],
  });
}
