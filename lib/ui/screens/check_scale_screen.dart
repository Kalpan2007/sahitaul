import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/bill.dart';
import '../../core/rate_parser.dart';
import '../../core/scale_check.dart';
import '../../data/models.dart';
import '../camera/camera_reading.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';
import '../widgets/scale_picture.dart';
import '../widgets/voice_sheet.dart';
import 'result_screen.dart';
import '../../map/map_models.dart' show Shop;

/// Scale check wizard (PRD §4, §9): step 0 = settings, then 3 readings.
class CheckScaleScreen extends StatefulWidget {
  const CheckScaleScreen({
    super.key,
    this.stepGrams,
    this.firstTest,
    this.mapShop,
  });

  /// Pre-filled step size (used by "Test again").
  final double? stepGrams;

  /// Set when this run is the second test after a RED result.
  final ScaleCheckResult? firstTest;

  /// Set when started from a shop on the Trust Map.
  final Shop? mapShop;

  @override
  State<CheckScaleScreen> createState() => _CheckScaleScreenState();
}

class _CheckScaleScreenState extends State<CheckScaleScreen> {
  late double _step = widget.stepGrams ?? 5;
  late int _page = widget.firstTest == null ? 0 : 1; // 0 settings, 1..3 steps
  final _readings = <int, double>{};
  double? _rate;
  String? _error;

  bool get _isSecondTest => widget.firstTest != null;

  Future<void> _typeReading(int step) async {
    final state = AppScope.read(context);
    final v = await showKeypad(
      context,
      title: _titleFor(step),
      initial: _readings[step],
      weightUnits: true,
      initialUnit: state.displayUnit,
      validate: (v) => v <= 0 ? 'Enter the number shown on the scale.' : null,
    );
    if (v != null) _setReading(step, v);
  }

  void _setReading(int step, double grams) {
    setState(() {
      _readings[step] = grams;
      _error = null;
    });
  }

  static VoicePreview previewReading(String text) {
    final g = parseSpokenReading(text);
    return g == null
        ? const VoicePreview.error("Couldn't find a number.")
        : VoicePreview.ok(formatGrams(g));
  }

  Future<void> _speakReading(int step) async {
    final text = await showVoiceSheet(
      context,
      title: _titleFor(step),
      example: 'two thirty  /  do sau tees',
      preview: previewReading,
    );
    if (!mounted) return;
    setState(() {});
    final g = text == null ? null : parseSpokenReading(text);
    if (g != null) _setReading(step, g);
  }

  Future<void> _cameraReading(int step) async {
    final g = await readWeightWithCamera(context);
    if (g != null && mounted) _setReading(step, g);
  }

  Future<void> _typeRate() async {
    final v = await showKeypad(
      context,
      title: S.rateOptional,
      suffix: '₹/kg',
      initial: _rate,
      validate: (v) => v <= 0 ? BillError.rateNotPositive.message : null,
    );
    if (v != null) setState(() => _rate = v);
  }

  Tr _titleFor(int step) => switch (step) {
    1 => S.step1,
    2 => S.step2,
    _ => S.step3,
  };

  void _next() {
    if (_page < 3) {
      setState(() => _page++);
      return;
    }
    _finish();
  }

  void _back() {
    if (_page > (_isSecondTest ? 1 : 0)) {
      setState(() {
        _page--;
        _error = null;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _finish() async {
    final state = AppScope.read(context);
    final result = scaleCheck(
      ScaleCheckInput(
        phoneWeight: state.profile!.weightGrams.toDouble(),
        step: _step,
        readingA: _readings[1]!,
        readingG: _readings[2]!,
        readingT: _readings[3]!,
        ratePerKg: _rate,
      ),
    );
    if (!result.isValid) {
      HapticFeedback.heavyImpact();
      setState(() => _error = result.error!.message);
      return;
    }

    final first = widget.firstTest;
    if (first != null) {
      _showResult(combineTests(first, second: result));
      return;
    }
    if (!needsSecondTest(result)) {
      _showResult(combineTests(result));
      return;
    }

    final repeat = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.replay_rounded, size: 40),
        title: const Text('Please test once more'),
        content: const Text(ScaleCheckText.repeatRed),
        actions: [
          TextButton(
            key: const Key('skip_second_test'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.skip.of(context)),
          ),
          FilledButton(
            key: const Key('repeat_test'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.repeatTest.of(context)),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (repeat == true) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => CheckScaleScreen(
            stepGrams: _step,
            firstTest: result,
            mapShop: widget.mapShop,
          ),
        ),
      );
    } else {
      _showResult(combineTests(result));
    }
  }

  void _showResult(FinalVerdict verdict) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(verdict: verdict, mapShop: widget.mapShop),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canGoOn = _page == 0 || _readings[_page] != null;
    final label = _page == 0
        ? S.start
        : _page == 3
        ? S.seeResult
        : S.next;

    return PopScope(
      canPop: _page == 0 || (_isSecondTest && _page == 1),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: BiText(_isSecondTest ? S.secondTest : S.checkScale),
          leading: BackButton(onPressed: _back),
        ),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: KeyedSubtree(
              key: ValueKey(_page),
              child: _page == 0 ? _settings(context) : _readingStep(context),
            ),
          ),
        ),
        bottomNavigationBar: BottomAction(
          child: MainButton(
            key: const Key('scale_next'),
            label: label,
            icon: _page == 3
                ? Icons.check_rounded
                : Icons.arrow_forward_rounded,
            onPressed: canGoOn ? _next : null,
          ),
        ),
      ),
    );
  }

  Widget _settings(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final phone = state.profile!.weightGrams.toDouble();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        BiText(S.beforeYouStart, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        NoticeLine(
          text: S.hygiene.en,
          icon: Icons.clean_hands_rounded,
          color: AppColors.deepGreen,
        ),
        const SizedBox(height: 20),
        BiText(S.scaleStep, style: theme.textTheme.titleMedium),
        BiText(
          S.scaleStepHelp,
          style: theme.textTheme.bodySmall,
          color: AppColors.inkMuted,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in allowedSteps)
              ChoiceChip(
                key: Key('step_$d'),
                label: Text('$d g'),
                selected: _step == d,
                onSelected: (_) => setState(() => _step = d.toDouble()),
              ),
          ],
        ),
        if (isLargeStep(phone, _step)) ...[
          const SizedBox(height: 12),
          const NoticeLine(text: ScaleCheckText.largeStep),
        ],
        const SizedBox(height: 20),
        BiText(S.displayShows, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<DisplayUnit>(
          segments: const [
            ButtonSegment(
              value: DisplayUnit.grams,
              label: Text('Grams · 1100'),
            ),
            ButtonSegment(
              value: DisplayUnit.kilograms,
              label: Text('Kilo · 1.100'),
            ),
          ],
          selected: {state.displayUnit},
          showSelectedIcon: false,
          onSelectionChanged: (s) => state.setDisplayUnit(s.first),
        ),
        const SizedBox(height: 20),
        Text(
          'You will make 3 readings. Your phone (${phone.toStringAsFixed(0)} g) '
          'is the test weight.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.inkMuted,
          ),
        ),
      ],
    );
  }

  Widget _readingStep(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final step = _page;
    final value = _readings[step];
    final voice = state.services.voice;
    final canSpeak = voice != null && voice.mayBeAvailable;
    // PRD §9: no camera in steps 1 and 3 — the phone is on the scale.
    final canUseCamera = step == 2 && state.services.digitReaderFactory != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        StepProgress(step: step),
        if (_isSecondTest) ...[
          const SizedBox(height: 10),
          const NoticeLine(text: ScaleCheckText.repeatRed),
        ],
        const SizedBox(height: 12),
        ScalePicture(
          kind: switch (step) {
            1 => ScalePictureKind.phone,
            2 => ScalePictureKind.goods,
            _ => ScalePictureKind.both,
          },
        ),
        const SizedBox(height: 8),
        BiText(_titleFor(step), style: theme.textTheme.headlineSmall),
        if (step == 1 || step == 3)
          Text(
            'Place the phone screen-up. Type or speak the reading.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.inkMuted,
            ),
          ),
        const SizedBox(height: 12),
        ValueTile(
          key: Key('reading_$step'),
          label: S.readingShown,
          value: value == null ? null : formatGrams(value),
          highlight: value == null,
          onTap: () => _typeReading(step),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (canSpeak)
              Expanded(
                child: OutlinedButton.icon(
                  key: Key('mic_reading_$step'),
                  onPressed: () => _speakReading(step),
                  icon: const Icon(Icons.mic_rounded),
                  label: Text(S.speak.of(context)),
                ),
              ),
            if (canSpeak && canUseCamera) const SizedBox(width: 10),
            if (canUseCamera)
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('camera_button'),
                  onPressed: () => _cameraReading(step),
                  icon: const Icon(Icons.photo_camera_rounded),
                  label: Text(S.useCamera.of(context)),
                ),
              ),
          ],
        ),
        if (step == 3) ...[
          const SizedBox(height: 16),
          ValueTile(
            key: const Key('scale_rate'),
            label: S.rateOptional,
            value: _rate == null ? null : formatRatePerKg(_rate!),
            onTap: _typeRate,
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          NoticeLine(
            key: const Key('scale_error'),
            text: _error!,
            color: AppColors.tomato,
            icon: Icons.error_outline_rounded,
          ),
        ],
      ],
    );
  }
}
