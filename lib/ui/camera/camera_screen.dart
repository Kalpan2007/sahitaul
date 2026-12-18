// Live camera reading of a scale display (PRD §6).
//
// Frames: at most 5 per second, gated by FrameThrottle so slow frames are
// dropped, never queued. Cropping and reading run in a background isolate.
// A value is captured when 5 of the last 7 frames agree; the user then
// confirms or edits it. If nothing is stable in time, the keypad opens.
// Camera frames are never saved.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart' show FrameThrottle;

import '../../core/bill.dart' show formatGrams;
import '../../vision/digit_reader.dart';
import '../../vision/frame_crop.dart';
import '../../vision/isolate_reader.dart';
import '../../vision/reading_session.dart';
import '../i18n.dart';
import '../theme.dart';

/// What the camera screen ended with.
class CameraOutcome {
  const CameraOutcome.use(double this.grams) : edit = false, message = null;
  const CameraOutcome.edit(double this.grams) : edit = true, message = null;
  const CameraOutcome.typeInstead(String this.message)
    : grams = null,
      edit = true;

  final double? grams;

  /// Open the keypad (pre-filled with [grams] if any).
  final bool edit;

  /// Shown to the user before the keypad opens.
  final String? message;
}

/// Guide box, as fractions of the preview area.
const _guide = NormRect(0.07, 0.26, 0.86, 0.22);
const _minFrameGap = Duration(milliseconds: 200); // ≤ 5 frames per second

class CameraReadingScreen extends StatefulWidget {
  const CameraReadingScreen({
    super.key,
    required this.reader,
    required this.kgDisplay,
    this.onUnitChanged,
  });

  final IsolateDigitReader reader;
  final bool kgDisplay;
  final void Function(bool kg)? onUnitChanged;

  @override
  State<CameraReadingScreen> createState() => _CameraReadingScreenState();
}

class _CameraReadingScreenState extends State<CameraReadingScreen>
    with WidgetsBindingObserver {
  CameraController? _camera;
  final _throttle = FrameThrottle();
  final _clock = Stopwatch();
  final _session = ReadingSession();
  Timer? _ticker;
  Duration _lastFrameAt = -_minFrameGap;
  Size _previewArea = Size.zero;
  late bool _kg = widget.kgDisplay;
  bool _torch = false;
  bool _starting = false;
  bool _closed = false;

  // Debug overlay (debug builds only).
  FrameResult? _lastResult;
  ui.Image? _cropImage;
  ui.Image? _processedImage;
  int _frames = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _clock.start();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_session.tick(_clock.elapsed)) _onPhaseChanged();
    });
    _startCamera();
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(const []);
    _ticker?.cancel();
    _stopCamera();
    _cropImage?.dispose();
    _processedImage?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _stopCamera();
    } else if (state == AppLifecycleState.resumed) {
      _startCamera();
    }
  }

  Future<void> _startCamera() async {
    if (_camera != null || _starting || _closed) return;
    _starting = true;
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        _finish(const CameraOutcome.typeInstead('No camera found.'));
        return;
      }
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final cam = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await cam.initialize();
      if (_closed) {
        await cam.dispose();
        return;
      }
      await cam.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (_torch) await cam.setFlashMode(FlashMode.torch);
      _camera = cam;
      _session.restart(_clock.elapsed);
      await cam.startImageStream(_onFrame);
      if (mounted) setState(() {});
    } on CameraException catch (e) {
      final denied = e.code.startsWith('CameraAccess');
      _finish(
        CameraOutcome.typeInstead(
          denied
              ? 'Camera permission is off. You can type the number.'
              : 'Camera could not start. You can type the number.',
        ),
      );
    } finally {
      _starting = false;
    }
  }

  Future<void> _stopCamera() async {
    final cam = _camera;
    _camera = null;
    _throttle.reset();
    if (cam == null) return;
    try {
      if (cam.value.isStreamingImages) await cam.stopImageStream();
    } catch (_) {}
    await cam.dispose();
  }

  void _onFrame(CameraImage image) {
    final cam = _camera;
    if (cam == null || _session.phase != SessionPhase.searching) return;
    final now = _clock.elapsed;
    if (now - _lastFrameAt < _minFrameGap) return;
    if (_previewArea.isEmpty) return;
    final rotation = cam.description.sensorOrientation;
    final plane = image.planes.first;
    final upright = uprightSize(image.width, image.height, rotation);
    final box = screenBoxToImage(
      screen: Size2(_previewArea.width, _previewArea.height),
      image: upright,
      boxOnScreen: _guide,
    );
    // run() starts the task right away, which copies the frame bytes
    // before the camera reuses its buffer. Busy → this frame is dropped.
    _throttle.run(() async {
      _lastFrameAt = now;
      final result = await widget.reader.readFrame(
        YPlane(
          bytes: plane.bytes,
          width: image.width,
          height: image.height,
          rowStride: plane.bytesPerRow,
        ),
        rotation: rotation,
        box: box,
        kgDisplay: _kg,
        withCrop: kDebugMode,
      );
      if (_closed) return;
      _frames++;
      final changed = _session.add(result.reading, _clock.elapsed);
      if (kDebugMode) _showDebug(result);
      if (changed) {
        _onPhaseChanged();
      } else if (mounted) {
        setState(() {});
      }
    });
  }

  void _onPhaseChanged() {
    if (!mounted) return;
    switch (_session.phase) {
      case SessionPhase.stable:
        HapticFeedback.lightImpact();
        setState(() {});
      case SessionPhase.gaveUp:
        _finish(CameraOutcome.typeInstead(S.cantRead.of(context)));
      case SessionPhase.searching:
        setState(() {});
    }
  }

  void _finish(CameraOutcome outcome) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(outcome);
  }

  void _tryAgain() {
    setState(() => _session.restart(_clock.elapsed));
  }

  Future<void> _toggleTorch() async {
    setState(() => _torch = !_torch);
    try {
      await _camera?.setFlashMode(_torch ? FlashMode.torch : FlashMode.off);
    } catch (_) {
      if (mounted) setState(() => _torch = false);
    }
  }

  void _setUnit(bool kg) {
    if (kg == _kg) return;
    setState(() {
      _kg = kg;
      _session.restart(_clock.elapsed);
    });
    widget.onUnitChanged?.call(kg);
  }

  Future<void> _showDebug(FrameResult r) async {
    _lastResult = r;
    final crop = r.crop;
    final processed = r.reading.processed;
    final ci = crop == null ? null : await _toImage(crop);
    final pi = processed == null ? null : await _toImage(processed);
    if (!mounted) {
      ci?.dispose();
      pi?.dispose();
      return;
    }
    setState(() {
      _cropImage?.dispose();
      _processedImage?.dispose();
      _cropImage = ci;
      _processedImage = pi;
    });
  }

  Future<void> _testWithImage() async {
    const channel = MethodChannel('sahitaul/debug_image');
    final bytes = await channel.invokeMethod<Uint8List>('pick');
    if (bytes == null || !mounted) return;
    final gray = await _decodeGray(bytes);
    final reading = await widget.reader.read(gray, kgDisplay: _kg);
    final processed = reading.processed == null
        ? null
        : await _toImage(reading.processed!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Test with image'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (processed != null)
              SizedBox(height: 90, child: RawImage(image: processed)),
            const SizedBox(height: 8),
            Text('Read: ${reading.text ?? '–'}'),
            Text(
              'Value: ${reading.grams == null ? 'none' : formatGrams(reading.grams!)}',
            ),
            Text('Confidence: ${reading.minConfidence.toStringAsFixed(2)}'),
            if (reading.note != null) Text('Note: ${reading.note}'),
            Text('Time: ${reading.elapsed.inMilliseconds} ms'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    processed?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cam = _camera;
    final stable = _session.phase == SessionPhase.stable;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              kg: _kg,
              torch: _torch,
              onClose: () => Navigator.of(context).pop(),
              onTorch: _toggleTorch,
              onUnit: _setUnit,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  _previewArea = Size(c.maxWidth, c.maxHeight);
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      if (cam != null && cam.value.isInitialized)
                        _CoverPreview(controller: cam)
                      else
                        const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.marketYellow,
                          ),
                        ),
                      CustomPaint(painter: _GuidePainter(stable: stable)),
                      Positioned(
                        left: c.maxWidth * _guide.left,
                        right: c.maxWidth * (1 - _guide.left - _guide.width),
                        top: c.maxHeight * (_guide.top + _guide.height) + 12,
                        child: Text(
                          _kg
                              ? 'Fit the numbers inside the box. Scale shows kg.'
                              : 'Fit the numbers inside the box. Scale shows grams.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (kDebugMode)
                        Positioned(
                          left: 8,
                          right: 8,
                          top: 8,
                          child: _DebugPanel(
                            result: _lastResult,
                            crop: _cropImage,
                            processed: _processedImage,
                            voting: _session.describe(),
                            frames: _frames,
                            onTestImage: _testWithImage,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            _BottomPanel(
              session: _session,
              onUse: () => _finish(CameraOutcome.use(_session.stableGrams!)),
              onEdit: () => _finish(CameraOutcome.edit(_session.stableGrams!)),
              onTryAgain: _tryAgain,
              onType: () =>
                  _finish(CameraOutcome.typeInstead(S.typeNumber.of(context))),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverPreview extends StatelessWidget {
  const _CoverPreview({required this.controller});
  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final size = controller.value.previewSize;
    if (size == null) return CameraPreview(controller);
    // previewSize is in sensor orientation (landscape); the screen is
    // portrait, so swap.
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.height,
          height: size.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

class _GuidePainter extends CustomPainter {
  _GuidePainter({required this.stable});
  final bool stable;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromLTWH(
      size.width * _guide.left,
      size.height * _guide.top,
      size.width * _guide.width,
      size.height * _guide.height,
    );
    final rbox = RRect.fromRectAndRadius(box, const Radius.circular(16));
    final shade = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(rbox)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(shade, Paint()..color = Colors.black54);
    canvas.drawRRect(
      rbox,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stable ? 5 : 3
        ..color = stable ? AppColors.verdictGreen : AppColors.marketYellow,
    );
  }

  @override
  bool shouldRepaint(_GuidePainter old) => old.stable != stable;
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.kg,
    required this.torch,
    required this.onClose,
    required this.onTorch,
    required this.onUnit,
  });
  final bool kg;
  final bool torch;
  final VoidCallback onClose;
  final VoidCallback onTorch;
  final void Function(bool kg) onUnit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            key: const Key('camera_close'),
            tooltip: 'Close',
            onPressed: onClose,
            icon: const Icon(
              Icons.close_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const Spacer(),
          SegmentedButton<bool>(
            key: const Key('camera_unit'),
            segments: const [
              ButtonSegment(value: false, label: Text('g')),
              ButtonSegment(value: true, label: Text('kg')),
            ],
            selected: {kg},
            showSelectedIcon: false,
            onSelectionChanged: (s) => onUnit(s.first),
            style: SegmentedButton.styleFrom(
              backgroundColor: Colors.white12,
              foregroundColor: Colors.white,
              selectedBackgroundColor: AppColors.marketYellow,
              selectedForegroundColor: AppColors.ink,
            ),
          ),
          const Spacer(),
          IconButton(
            key: const Key('camera_torch'),
            tooltip: torch ? 'Torch off' : 'Torch on',
            onPressed: onTorch,
            icon: Icon(
              torch
                  ? Icons.flashlight_on_rounded
                  : Icons.flashlight_off_rounded,
              color: torch ? AppColors.marketYellow : Colors.white,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.session,
    required this.onUse,
    required this.onEdit,
    required this.onTryAgain,
    required this.onType,
  });
  final ReadingSession session;
  final VoidCallback onUse;
  final VoidCallback onEdit;
  final VoidCallback onTryAgain;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grams = session.stableGrams;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: session.phase == SessionPhase.stable && grams != null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Captured', style: theme.textTheme.titleMedium),
                Container(
                  key: const Key('camera_pill'),
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.marketYellow,
                    borderRadius: BorderRadius.circular(40),
                  ),
                  child: Text(formatGrams(grams), style: bigNumberStyle),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('camera_edit'),
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_rounded),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        key: const Key('camera_use'),
                        onPressed: onUse,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Use this'),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: onTryAgain,
                  child: const Text('Read again'),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Hold the phone steady',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _VoteDots(
                  count: session.voter.bestCount,
                  needed: session.voter.needed,
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  key: const Key('camera_type'),
                  onPressed: onType,
                  icon: const Icon(Icons.dialpad_rounded),
                  label: Text(S.typeNumber.of(context)),
                ),
              ],
            ),
    );
  }
}

/// "3 of 5 needed" shown as dots that fill up.
class _VoteDots extends StatelessWidget {
  const _VoteDots({required this.count, required this.needed});
  final int count;
  final int needed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < needed; i++)
          Container(
            width: 14,
            height: 14,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < count ? AppColors.deepGreen : AppColors.line,
            ),
          ),
      ],
    );
  }
}

class _DebugPanel extends StatelessWidget {
  const _DebugPanel({
    required this.result,
    required this.crop,
    required this.processed,
    required this.voting,
    required this.frames,
    required this.onTestImage,
  });
  final FrameResult? result;
  final ui.Image? crop;
  final ui.Image? processed;
  final String voting;
  final int frames;
  final VoidCallback onTestImage;

  @override
  Widget build(BuildContext context) {
    final r = result?.reading;
    const style = TextStyle(color: Colors.white, fontSize: 12, height: 1.3);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (crop != null)
                Expanded(
                  child: SizedBox(height: 56, child: RawImage(image: crop)),
                ),
              const SizedBox(width: 6),
              if (processed != null)
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: RawImage(image: processed),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'raw: ${r?.text ?? '–'}  value: ${r?.grams ?? '–'}  '
            'conf: ${r?.minConfidence.toStringAsFixed(2) ?? '–'}',
            style: style,
          ),
          Text(
            'vote: $voting  frames: $frames  '
            '${r?.elapsed.inMilliseconds ?? 0} ms',
            style: style,
          ),
          if (r?.note != null) Text('note: ${r!.note}', style: style),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('debug_test_image'),
              onPressed: onTestImage,
              child: const Text('Test with image'),
            ),
          ),
        ],
      ),
    );
  }
}

Future<ui.Image> _toImage(GrayImage g) {
  final rgba = Uint8List(g.width * g.height * 4);
  for (var i = 0; i < g.pixels.length; i++) {
    final v = g.pixels[i];
    rgba[i * 4] = v;
    rgba[i * 4 + 1] = v;
    rgba[i * 4 + 2] = v;
    rgba[i * 4 + 3] = 255;
  }
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    g.width,
    g.height,
    ui.PixelFormat.rgba8888,
    c.complete,
  );
  return c.future;
}

Future<GrayImage> _decodeGray(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes, targetHeight: 480);
  final frame = await codec.getNextFrame();
  final img = frame.image;
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final rgba = data!.buffer.asUint8List();
  final gray = Uint8List(img.width * img.height);
  for (var i = 0; i < gray.length; i++) {
    gray[i] =
        (0.299 * rgba[i * 4] +
                0.587 * rgba[i * 4 + 1] +
                0.114 * rgba[i * 4 + 2])
            .round();
  }
  final out = GrayImage(img.width, img.height, gray);
  img.dispose();
  return out;
}
