// lib/vision/camera_scanner_view.dart
// Flutter widget for camera preview with 7-segment guide box overlay.
// Uses FrameThrottle and rotationForFrame from flutter_litert.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:camera/camera.dart';
import 'package:flutter_litert/flutter_litert.dart' hide FrameThrottle;
import 'package:flutter_litert/src/util/camera_overlay.dart' show rotationForFrame, CameraFrameRotation;
import 'package:flutter_litert/src/util/frame_throttle.dart';

/// Camera scanner view with guide box for 7-segment display
class CameraScannerView extends StatefulWidget {
  final Function(CameraImage, Rect, int) onFrame;
  final VoidCallback? onTorchToggle;
  final bool torchEnabled;
  final Size? previewSize;

  const CameraScannerView({
    super.key,
    required this.onFrame,
    this.onTorchToggle,
    this.torchEnabled = false,
    this.previewSize,
  });

  @override
  State<CameraScannerView> createState() => _CameraScannerViewState();
}

class _CameraScannerViewState extends State<CameraScannerView> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isInitialized = false;
  FrameThrottle? _frameThrottle;
  int _sensorOrientation = 0;
  DeviceOrientation? _deviceOrientation;

  // Guide box dimensions (60% width, 30% height of preview)
  static const double _guideBoxWidthRatio = 0.6;
  static const double _guideBoxHeightRatio = 0.3;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        throw Exception('No cameras available');
      }

      // Use back camera
      final camera = _cameras!.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );

      _sensorOrientation = camera.sensorOrientation;

      _controller = CameraController(
        camera,
        ResolutionPreset.medium, // 720p
        imageFormatGroup: ImageFormatGroup.yuv420,
        enableAudio: false,
      );

      await _controller!.initialize();

      // Initialize FrameThrottle
      _frameThrottle = FrameThrottle();

      // Start image stream
      await _controller!.startImageStream(_processFrame);

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('Camera initialization error: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Get device orientation for rotation calculation
    final mediaQuery = MediaQuery.of(context);
    _deviceOrientation = mediaQuery.orientation == Orientation.landscape
        ? DeviceOrientation.landscapeLeft
        : DeviceOrientation.portraitUp;
  }

  void _processFrame(CameraImage image) {
    // Use FrameThrottle to drop slow frames, never queue
    // FrameThrottle.run takes a Future<T> Function() task
    if (_frameThrottle == null) {
      return;
    }

    _frameThrottle!.run(() async {
      // Calculate rotation for this frame
      // rotationForFrame takes DeviceOrientation enum and returns CameraFrameRotation?
      final rotation = rotationForFrame(
        width: image.width,
        height: image.height,
        sensorOrientation: _sensorOrientation,
        isFrontCamera: false, // we use back camera
        deviceOrientation: _deviceOrientation ?? DeviceOrientation.portraitUp,
      );

      // Calculate guide box rect in normalized coordinates (0-1)
      // The guide box is centered in the preview
      final guideRect = _calculateGuideRect(image);

      // Send frame to processor - convert CameraFrameRotation? to int for rotation parameter
      final rotationInt = rotation?.index ?? 0;
      widget.onFrame(image, guideRect, rotationInt);
    });
  }

  /// Convert DeviceOrientation to degrees (0, 90, 180, 270)
  int _deviceOrientationToDegrees(DeviceOrientation? orientation) {
    switch (orientation) {
      case DeviceOrientation.portraitUp:
        return 0;
      case DeviceOrientation.landscapeRight:
        return 90;
      case DeviceOrientation.portraitDown:
        return 180;
      case DeviceOrientation.landscapeLeft:
        return 270;
      default:
        return 0; // Default to portrait
    }
  }

  Rect _calculateGuideRect(CameraImage image) {
    // Image dimensions (accounting for rotation)
    final isLandscape = _sensorOrientation == 90 || _sensorOrientation == 270;
    final imgWidth = isLandscape ? image.height : image.width;
    final imgHeight = isLandscape ? image.width : image.height;

    // Guide box is 60% width, 30% height, centered
    final boxWidth = imgWidth * _guideBoxWidthRatio;
    final boxHeight = imgHeight * _guideBoxHeightRatio;
    final left = (imgWidth - boxWidth) / 2;
    final top = (imgHeight - boxHeight) / 2;

    // Normalize to 0-1
    return Rect.fromLTWH(
      left / imgWidth,
      top / imgHeight,
      boxWidth / imgWidth,
      boxHeight / imgHeight,
    );
  }

  Future<void> _toggleTorch() async {
    if (_controller != null && _controller!.value.isInitialized) {
      await _controller!.setFlashMode(
        widget.torchEnabled ? FlashMode.off : FlashMode.torch,
      );
      widget.onTorchToggle?.call();
    }
  }

  @override
  void dispose() {
    _controller?.stopImageStream();
    _controller?.dispose();
    _controller = null;
    _frameThrottle = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized || _controller == null || !_controller!.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // Camera preview
        CameraPreview(_controller!),

        // Guide box overlay
        CustomPaint(
          painter: _GuideBoxPainter(
            guideBoxWidthRatio: _guideBoxWidthRatio,
            guideBoxHeightRatio: _guideBoxHeightRatio,
            sensorOrientation: _sensorOrientation,
            previewSize: _controller!.value.previewSize!,
          ),
        ),

        // Torch toggle button
        Positioned(
          top: 48,
          right: 16,
          child: _TorchButton(
            isOn: widget.torchEnabled,
            onToggle: _toggleTorch,
          ),
        ),

        // Instruction text
        Positioned(
          bottom: 100,
          left: 24,
          right: 24,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Align the 7-segment display inside the box',
              style: TextStyle(color: Colors.white, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

/// Painter for the guide box overlay
class _GuideBoxPainter extends CustomPainter {
  final double guideBoxWidthRatio;
  final double guideBoxHeightRatio;
  final int sensorOrientation;
  final Size previewSize;

  _GuideBoxPainter({
    required this.guideBoxWidthRatio,
    required this.guideBoxHeightRatio,
    required this.sensorOrientation,
    required this.previewSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final cornerPaint = Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Calculate guide box in preview coordinates
    final isLandscape = sensorOrientation == 90 || sensorOrientation == 270;
    final previewWidth = isLandscape ? previewSize.height : previewSize.width;
    final previewHeight = isLandscape ? previewSize.width : previewSize.height;

    // Scale to actual widget size
    final scaleX = size.width / previewWidth;
    final scaleY = size.height / previewHeight;

    final boxWidth = previewWidth * guideBoxWidthRatio * scaleX;
    final boxHeight = previewHeight * guideBoxHeightRatio * scaleY;
    final left = (size.width - boxWidth) / 2;
    final top = (size.height - boxHeight) / 2;

    final rect = Rect.fromLTWH(left, top, boxWidth, boxHeight);
    final cornerLength = 24.0 * (scaleX + scaleY) / 2;

    // Draw corner brackets
    _drawCorner(canvas, cornerPaint, rect.topLeft, 1, -1, cornerLength); // Top-left
    _drawCorner(canvas, cornerPaint, rect.topRight, -1, -1, cornerLength); // Top-right
    _drawCorner(canvas, cornerPaint, rect.bottomLeft, 1, 1, cornerLength); // Bottom-left
    _drawCorner(canvas, cornerPaint, rect.bottomRight, -1, 1, cornerLength); // Bottom-right

    // Draw center crosshair
    final crosshairPaint = Paint()
      ..color = Colors.greenAccent.withValues(alpha: 0.5)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(rect.center.dx, rect.top),
      Offset(rect.center.dx, rect.bottom),
      crosshairPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.center.dy),
      Offset(rect.right, rect.center.dy),
      crosshairPaint,
    );
  }

  void _drawCorner(Canvas canvas, Paint paint, Offset corner,
                   double dirX, double dirY, double length) {
    canvas.drawLine(
      corner,
      Offset(corner.dx + dirX * length, corner.dy),
      paint,
    );
    canvas.drawLine(
      corner,
      Offset(corner.dx, corner.dy + dirY * length),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _GuideBoxPainter &&
        oldDelegate.sensorOrientation != sensorOrientation &&
        oldDelegate.previewSize != previewSize;
  }
}

/// Torch toggle button
class _TorchButton extends StatelessWidget {
  final bool isOn;
  final VoidCallback onToggle;

  const _TorchButton({required this.isOn, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.5),
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(
          isOn ? Icons.flash_on : Icons.flash_off,
          color: isOn ? Colors.amber : Colors.white,
          size: 28,
        ),
        onPressed: onToggle,
        tooltip: isOn ? 'Turn off torch' : 'Turn on torch',
      ),
    }
  }
}