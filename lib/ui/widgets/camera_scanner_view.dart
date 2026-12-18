// lib/ui/widgets/camera_scanner_view.dart
// Camera preview with responsive guide box, capture button, torch toggle, and OCR integration

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:camera/camera.dart';
import 'package:flutter_litert/flutter_litert.dart';
import '../../utils/app_theme.dart';
import '../../vision/seven_segment_scanner.dart';

class CameraScannerView extends StatefulWidget {
  final List<CameraDescription> cameras;
  final CameraController? controller;
  final VoidCallback? onTorchToggle;
  final bool isTorchOn;
  final VoidCallback? onControllerReady;
  final String? overlayText;
  final ValueChanged<double>? onWeightDetected;
  final VoidCallback? onCaptureTap;

  const CameraScannerView({
    super.key,
    required this.cameras,
    this.controller,
    this.onTorchToggle,
    this.isTorchOn = false,
    this.onControllerReady,
    this.overlayText,
    this.onWeightDetected,
    this.onCaptureTap,
  });

  @override
  State<CameraScannerView> createState() => _CameraScannerViewState();
}

class _CameraScannerViewState extends State<CameraScannerView> {
  CameraController? _controller;
  List<CameraDescription> _availableCameras = [];
  int _selectedCameraIndex = 0;
  bool _isInitialized = false;
  bool _isInitializing = false;
  bool _isTorchOn = false;
  bool _isCapturing = false;
  String? _errorMessage;
  String? _captureHint;

  FrameThrottle? _frameThrottle;
  SevenSegmentScanner? _scanner;
  StreamSubscription<double?>? _weightSub;
  StreamSubscription<double?>? _liveSub;
  double? _liveCandidate;
  int _sensorOrientation = 0;

  @override
  void initState() {
    super.initState();
    _isTorchOn = widget.isTorchOn;
    _availableCameras = widget.cameras;
    if (widget.controller != null) {
      _controller = widget.controller;
      _isInitialized = _controller!.value.isInitialized;
    } else {
      _initializeCamera();
    }
  }

  @override
  void didUpdateWidget(CameraScannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller && widget.controller != null) {
      _controller = widget.controller;
      _isInitialized = _controller!.value.isInitialized;
      if (_isInitialized && widget.onControllerReady != null) {
        widget.onControllerReady!();
      }
    } else if (widget.cameras.isNotEmpty && _availableCameras.isEmpty) {
      _availableCameras = widget.cameras;
      if (!_isInitialized && !_isInitializing) {
        _initializeCamera();
      }
    }
  }

  Future<void> _initializeCamera() async {
    if (_isInitializing) return;
    _isInitializing = true;
    if (mounted) {
      setState(() => _errorMessage = null);
    }

    try {
      if (_availableCameras.isEmpty) {
        _availableCameras = await availableCameras();
      }
      if (_availableCameras.isEmpty) {
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _errorMessage = 'No camera found. Use manual keypad below.';
          });
        }
        return;
      }

      for (int i = 0; i < _availableCameras.length; i++) {
        if (_availableCameras[i].lensDirection == CameraLensDirection.back) {
          _selectedCameraIndex = i;
          break;
        }
      }

      final camera = _availableCameras[_selectedCameraIndex];
      _sensorOrientation = camera.sensorOrientation;

      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        imageFormatGroup: ImageFormatGroup.yuv420,
        enableAudio: false,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      _controller = controller;
      _frameThrottle = FrameThrottle();

      // Initialize on-device 7-segment scanner in background if weight callback is wired
      if (widget.onWeightDetected != null) {
        _initScanner(controller);
      }

      setState(() {
        _isInitialized = true;
        _isInitializing = false;
      });
      widget.onControllerReady?.call();
    } catch (e) {
      debugPrint('Camera initialization error: $e');
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorMessage = 'Camera permission needed or busy. Enter weight below.';
        });
      }
    }
  }

  Future<void> _initScanner(CameraController controller) async {
    try {
      final scanner = SevenSegmentScanner();
      await scanner.initialize();
      if (!mounted) {
        scanner.dispose();
        return;
      }
      _scanner = scanner;
      scanner.setCameraController(controller);
      scanner.start();

      _liveSub = scanner.liveCandidate.listen((val) {
        if (mounted && val != null && val > 0) {
          setState(() => _liveCandidate = val);
        }
      });

      _weightSub = scanner.stabilizedWeight.listen((val) {
        if (mounted && val != null && val > 0) {
          widget.onWeightDetected?.call(val);
        }
      });

      await controller.startImageStream(_onCameraFrame);
    } catch (e) {
      debugPrint('Scanner init error (camera preview still active): $e');
    }
  }

  void _onCameraFrame(CameraImage image) {
    if (_frameThrottle == null || _scanner == null) return;
    _frameThrottle!.run(() async {
      final rotation = rotationForFrame(
        width: image.width,
        height: image.height,
        sensorOrientation: _sensorOrientation,
        isFrontCamera: false,
        deviceOrientation: DeviceOrientation.portraitUp,
      );
      final guideRect = const Rect.fromLTWH(0.16, 0.27, 0.68, 0.46);
      await _scanner!.processFrame(image, guideRect, rotation?.index ?? 0);
    });
  }

  Future<void> _toggleTorch() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      final next = !_isTorchOn;
      await _controller!.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) {
        setState(() => _isTorchOn = next);
      }
      widget.onTorchToggle?.call();
    } catch (e) {
      debugPrint('Torch toggle error: $e');
    }
  }

  Future<void> _handleCapture() async {
    if (_isCapturing) return;
    setState(() {
      _isCapturing = true;
      _captureHint = null;
    });
    try {
      if (_liveCandidate != null && _liveCandidate! > 0) {
        widget.onWeightDetected?.call(_liveCandidate!);
        if (mounted) {
          setState(() => _captureHint = 'Captured ${_liveCandidate!.toStringAsFixed(0)} g');
        }
      } else {
        if (mounted) {
          setState(() => _captureHint = 'No scale digits found — align LED display');
        }
      }
    } finally {
      if (mounted) {
        await Future.delayed(const Duration(milliseconds: 1600));
        if (mounted) {
          setState(() {
            _isCapturing = false;
            _captureHint = null;
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _weightSub?.cancel();
    _liveSub?.cancel();
    _scanner?.dispose();
    if (widget.controller == null) {
      if (_controller?.value.isStreamingImages ?? false) {
        _controller?.stopImageStream().catchError((_) {});
      }
      _controller?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return _buildErrorFallback();
    }

    if (!_isInitialized || _controller == null || !_controller!.value.isInitialized) {
      return _buildPlaceholder();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // Camera preview
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _controller!.value.previewSize?.height ?? 720,
              height: _controller!.value.previewSize?.width ?? 1280,
              child: CameraPreview(_controller!),
            ),
          ),
        ),

        // Responsive rectangular guide box overlay
        Positioned.fill(
          child: CustomPaint(
            painter: _ScannerOverlayPainter(),
          ),
        ),

        // Top overlay label + live candidate badge
        Positioned(
          top: 10,
          left: 12,
          right: 12,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _captureHint ??
                        (_liveCandidate != null
                            ? 'Detected: ${_liveCandidate!.toStringAsFixed(0)} g'
                            : (widget.overlayText ?? 'Align scale digits inside box')),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Torch toggle
              _OverlayIconButton(
                icon: _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                active: _isTorchOn,
                onTap: _toggleTorch,
                tooltip: 'Toggle flash',
              ),
            ],
          ),
        ),

        // Bottom Capture / Enter button
        Positioned(
          bottom: 10,
          right: 12,
          child: Material(
            color: AppTheme.primaryGreen,
            borderRadius: BorderRadius.circular(999),
            elevation: 3,
            child: InkWell(
              onTap: _handleCapture,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isCapturing ? Icons.check_rounded : Icons.camera_alt_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _liveCandidate != null ? 'Use Reading' : 'Capture',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFF0F172A),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppTheme.primaryGreen,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Starting camera...',
              style: AppTheme.bodyMedium.copyWith(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorFallback() {
    return Container(
      color: const Color(0xFF0F172A),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.no_photography_rounded, color: Colors.white54, size: 32),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _initializeCamera,
              icon: const Icon(Icons.refresh_rounded, size: 16, color: Colors.white),
              label: const Text('Retry Camera', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final String tooltip;

  const _OverlayIconButton({
    required this.icon,
    required this.active,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? AppTheme.warningAmber : Colors.black.withValues(alpha: 0.6),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final boxWidth = size.width * 0.68;
    final boxHeight = size.height * 0.46;
    final left = (size.width - boxWidth) / 2;
    final top = (size.height - boxHeight) / 2;
    final right = left + boxWidth;
    final bottom = top + boxHeight;

    final overlayPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..style = PaintingStyle.fill;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, top), overlayPaint);
    canvas.drawRect(Rect.fromLTWH(0, bottom, size.width, size.height - bottom), overlayPaint);
    canvas.drawRect(Rect.fromLTWH(0, top, left, boxHeight), overlayPaint);
    canvas.drawRect(Rect.fromLTWH(right, top, size.width - right, boxHeight), overlayPaint);

    final cornerPaint = Paint()
      ..color = const Color(0xFF22C55E)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const c = 20.0;
    // Top-left
    canvas.drawLine(Offset(left, top + c), Offset(left, top), cornerPaint);
    canvas.drawLine(Offset(left, top), Offset(left + c, top), cornerPaint);
    // Top-right
    canvas.drawLine(Offset(right - c, top), Offset(right, top), cornerPaint);
    canvas.drawLine(Offset(right, top), Offset(right, top + c), cornerPaint);
    // Bottom-left
    canvas.drawLine(Offset(left, bottom - c), Offset(left, bottom), cornerPaint);
    canvas.drawLine(Offset(left, bottom), Offset(left + c, bottom), cornerPaint);
    // Bottom-right
    canvas.drawLine(Offset(right - c, bottom), Offset(right, bottom), cornerPaint);
    canvas.drawLine(Offset(right, bottom), Offset(right, bottom - c), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) => false;
}
