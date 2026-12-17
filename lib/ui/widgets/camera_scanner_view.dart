// lib/ui/widgets/camera_scanner_view.dart
// Camera preview with guide box for 7-segment OCR scanning

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../../utils/app_theme.dart';

class CameraScannerView extends StatefulWidget {
  final List<CameraDescription> cameras;
  final CameraController? controller;
  final VoidCallback? onTorchToggle;
  final bool isTorchOn;
  final VoidCallback? onControllerReady;
  final String? overlayText;

  const CameraScannerView({
    super.key,
    required this.cameras,
    this.controller,
    this.onTorchToggle,
    this.isTorchOn = false,
    this.onControllerReady,
    this.overlayText,
  });

  @override
  State<CameraScannerView> createState() => _CameraScannerViewState();
}

class _CameraScannerViewState extends State<CameraScannerView> {
  CameraController? _controller;
  int _selectedCameraIndex = 0;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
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
    }
  }

  Future<void> _initializeCamera() async {
    if (widget.cameras.isEmpty) return;

    // Prefer back camera
    for (int i = 0; i < widget.cameras.length; i++) {
      if (widget.cameras[i].lensDirection == CameraLensDirection.back) {
        _selectedCameraIndex = i;
        break;
      }
    }

    _controller = CameraController(
      widget.cameras[_selectedCameraIndex],
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _controller!.initialize();
      if (mounted) {
        setState(() => _isInitialized = true);
        if (widget.onControllerReady != null) {
          widget.onControllerReady!();
        }
      }
    } catch (e) {
      debugPrint('Camera initialization error: $e');
    }
  }

  Future<void> _toggleTorch() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      await _controller!.setFlashMode(
        _controller!.value.flashMode == FlashMode.torch
            ? FlashMode.off
            : FlashMode.torch,
      );
      if (widget.onTorchToggle != null) {
        widget.onTorchToggle!();
      }
    } catch (e) {
      debugPrint('Torch toggle error: $e');
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized || _controller == null) {
      return _buildPlaceholder();
    }

    return Stack(
      children: [
        // Camera preview
        Positioned.fill(
          child: CameraPreview(_controller!),
        ),
        // Dark overlay with cutout
        Positioned.fill(
          child: CustomPaint(
            painter: _ScannerOverlayPainter(
              guideBoxSize: 280,
              cornerLength: 30,
              cornerThickness: 4,
            ),
          ),
        ),
        // Guide box label
        Positioned(
          top: 20,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacingL,
                vertical: AppTheme.spacingS,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
              ),
              child: Text(
                widget.overlayText ?? 'Align 7-segment display in frame',
                style: AppTheme.labelLarge.copyWith(color: Colors.white),
              ),
            ),
          ),
        ),
        // Torch button
        Positioned(
          bottom: 30,
          right: 20,
          child: FloatingActionButton.small(
            onPressed: _toggleTorch,
            backgroundColor: widget.isTorchOn ? AppTheme.warningAmber : Colors.black.withValues(alpha: 0.6),
            foregroundColor: Colors.white,
            heroTag: 'torch_button',
            child: Icon(widget.isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded),
          ),
        ),
        // Switch camera button
        Positioned(
          bottom: 30,
          left: 20,
          child: FloatingActionButton.small(
            onPressed: _switchCamera,
            backgroundColor: Colors.black.withValues(alpha: 0.6),
            foregroundColor: Colors.white,
            heroTag: 'switch_camera_button',
            child: const Icon(Icons.flip_camera_android_rounded),
          ),
        ),
      ],
    );
  }

  void _switchCamera() async {
    if (widget.cameras.length < 2) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % widget.cameras.length;
    await _controller?.dispose();
    _controller = CameraController(
      widget.cameras[_selectedCameraIndex],
      ResolutionPreset.high,
      enableAudio: false,
    );
    try {
      await _controller!.initialize();
      if (mounted) {
        setState(() => _isInitialized = true);
      }
    } catch (e) {
      debugPrint('Camera switch error: $e');
    }
  }

  Widget _buildPlaceholder() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppTheme.primaryGreen),
            const SizedBox(height: AppTheme.spacingL),
            Text(
              'Initializing camera...',
              style: AppTheme.bodyMedium.copyWith(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  final double guideBoxSize;
  final double cornerLength;
  final double cornerThickness;

  _ScannerOverlayPainter({
    required this.guideBoxSize,
    required this.cornerLength,
    required this.cornerThickness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    final halfBox = guideBoxSize / 2;

    // Dark overlay
    final overlayPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;

    // Draw 4 rectangles around the guide box
    // Top
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, centerY - halfBox),
      overlayPaint,
    );
    // Bottom
    canvas.drawRect(
      Rect.fromLTWH(0, centerY + halfBox, size.width, size.height - (centerY + halfBox)),
      overlayPaint,
    );
    // Left
    canvas.drawRect(
      Rect.fromLTWH(0, centerY - halfBox, centerX - halfBox, guideBoxSize),
      overlayPaint,
    );
    // Right
    canvas.drawRect(
      Rect.fromLTWH(centerX + halfBox, centerY - halfBox, size.width - (centerX + halfBox), guideBoxSize),
      overlayPaint,
    );

    // Draw corner brackets
    final cornerPaint = Paint()
      ..color = AppTheme.primaryGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = cornerThickness
      ..strokeCap = StrokeCap.round;

    final corners = [
      // Top-left
      Offset(centerX - halfBox, centerY - halfBox),
      // Top-right
      Offset(centerX + halfBox, centerY - halfBox),
      // Bottom-left
      Offset(centerX - halfBox, centerY + halfBox),
      // Bottom-right
      Offset(centerX + halfBox, centerY + halfBox),
    ];

    for (final corner in corners) {
      final isLeft = corner.dx < centerX;
      final isTop = corner.dy < centerY;

      // Horizontal line
      canvas.drawLine(
        corner,
        Offset(
          corner.dx + (isLeft ? cornerLength : -cornerLength),
          corner.dy,
        ),
        cornerPaint,
      );
      // Vertical line
      canvas.drawLine(
        corner,
        Offset(
          corner.dx,
          corner.dy + (isTop ? cornerLength : -cornerLength),
        ),
        cornerPaint,
      );
    }

    // Guide box border
    final borderPaint = Paint()
      ..color = AppTheme.primaryGreen.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(centerX, centerY),
        width: guideBoxSize,
        height: guideBoxSize,
      ),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}