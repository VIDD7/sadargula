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

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  final TextEditingController _nameCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final OcrService _ocrService = OcrService();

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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
                  ? 'Kamera gagal dibuka (${e.code}).'
                  : 'Failed to start camera (${e.code}).');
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

  /// Menjalankan pipeline nyata: YOLO11n deteksi & crop -> ML Kit OCR -> FastAPI /parse-nutrition.
  Future<({DrinkSimulation draft, List<String> warnings, String? statusNote})>
  _analyzePhoto(AppState state, String imagePath) async {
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
      return (
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Gagal membaca teks dari gambar. Silakan koreksi melalui tombol Edit.'
              : 'Failed to read text from image. Please adjust via Edit.',
        ],
        statusNote: null,
      );
    }

    if (!ocr.hasAnyText) {
      return (
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Teks label tidak terbaca pada foto. Pastikan foto tajam atau gunakan tombol Edit.'
              : 'No label text detected. Ensure the photo is clear or tap Edit.',
        ],
        statusNote: null,
      );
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

      return (
        draft: parsed.simulation.copyWith(
          id: '',
          name: resolvedName,
          createdAt: DateTime.now(),
        ),
        warnings: parsed.warnings,
        statusNote: null,
      );
    } on ApiException catch (_) {
      return (
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Koneksi ke server terputus. Isi angka label lewat tombol Edit.'
              : 'Unable to reach server. Enter label values via Edit.',
        ],
        statusNote: null,
      );
    } catch (e) {
      debugPrint('[PARSE NUTRITION ERROR] $e');
      return (
        draft: emptyFallback,
        warnings: [
          isId
              ? 'Label belum terbaca sempurna. Lengkapi angka lewat tombol Edit.'
              : 'Could not read all values. Complete them via Edit.',
        ],
        statusNote: null,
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
    } on CameraException catch (e) {
      if (!mounted) return;
      final isId = state.lang == AppLanguage.id;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? 'Gagal mengambil foto: ${e.description ?? e.code}'
                : 'Failed to capture photo: ${e.description ?? e.code}',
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
    _isRouteCovered = true;
    if (mounted) {
      setState(() => _isProcessingScan = true);
    } else {
      _isProcessingScan = true;
    }
    await _stopCamera();

    final analysis = await _analyzePhoto(state, imagePath);
    if (!mounted) {
      _isProcessingScan = false;
      _isRouteCovered = false;
      return;
    }

    setState(() => _isProcessingScan = false);
    state.setPendingScan(analysis.draft);

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScanPreviewScreen(
          initialDrink: analysis.draft,
          previewImagePath: imagePath,
          scanStatusNote: analysis.statusNote,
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

  Widget _buildViewfinder(BuildContext context, AppState state) {
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final controller = _controller;
    final isLive = controller != null && controller.value.isInitialized;

    return Container(
      height: 340,
      decoration: BoxDecoration(
        color: const Color(0xFF1E2430),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_isProcessingScan)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isId ? 'Membaca label...' : 'Reading label...',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              )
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
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isId ? 'Menyiapkan kamera...' : 'Starting camera...',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      size: 38,
                      color: AppColors.textSecondary,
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
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _retryCamera,
                      icon: const Icon(Icons.refresh, size: 17),
                      label: Text(isId ? 'Coba Lagi' : 'Retry'),
                    ),
                  ],
                ),
              ),

            if (isLive) ...[
              // Siku fokus 4 sudut (autofocus corner brackets) sesuai referensi desain
              IgnorePointer(
                child: SizedBox(
                  width: 244,
                  height: 184,
                  child: CustomPaint(painter: _CornerBracketsPainter()),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isBackCamera)
                      _OverlayIconButton(
                        icon: _isFlashOn ? Icons.flash_on : Icons.flash_off,
                        tooltip: isId ? 'Lampu kilat' : 'Flash',
                        onPressed: _toggleFlash,
                      ),
                    if (_cameras.length > 1) ...[
                      const SizedBox(width: 8),
                      _OverlayIconButton(
                        icon: Icons.cameraswitch_outlined,
                        tooltip: isId ? 'Ganti kamera' : 'Switch camera',
                        onPressed: _switchCamera,
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                bottom: 12,
                left: 16,
                right: 16,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      s.scanFrameHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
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

    final isLive = _controller != null && _controller!.value.isInitialized;
    final isBusy = _isCapturing || _isPickingImage || _isProcessingScan;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text(
          s.scanTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 16),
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
        const SizedBox(height: 14),
        _buildViewfinder(context, state),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: isBusy ? null : () => _capturePhoto(state),
                style: ElevatedButton.styleFrom(
                  disabledBackgroundColor: AppColors.ink.withValues(
                    alpha: 0.75,
                  ),
                  disabledForegroundColor: AppColors.surface,
                ),
                icon: _isCapturing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.surface,
                        ),
                      )
                    : Icon(
                        isLive
                            ? Icons.camera_alt_outlined
                            : Icons.photo_camera_outlined,
                        size: 18,
                      ),
                label: Text(
                  isLive
                      ? (state.lang == AppLanguage.id
                            ? 'Ambil Foto'
                            : 'Capture')
                      : s.btnCamera,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isBusy ? null : () => _pickFromGallery(state),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: Text(s.btnGallery),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: isBusy ? null : () => _openManualInput(state),
            icon: const Icon(Icons.edit_note_outlined, size: 20),
            label: Text(s.btnManualInput),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          s.noPhotoStoredNote,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
            height: 1.4,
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
