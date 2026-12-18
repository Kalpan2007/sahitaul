// lib/ui/screens/check_scale_screen.dart
// 3-Step Guided Wizard for Scale Check

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../providers/scan_provider.dart';
import '../../core/scale_math.dart'
    show ScaleCheckInput, ScaleCheckResult, ScaleMath, ScaleStatus;
import '../../core/rate_parser.dart';
import '../../utils/app_theme.dart';
import '../../ui/widgets/numeric_keypad.dart';
import '../../ui/widgets/camera_scanner_view.dart';
import '../../ui/widgets/scale_check_diagrams.dart';
import 'result_screen.dart';

class CheckScaleScreen extends StatefulWidget {
  static const routeName = '/check-scale';

  const CheckScaleScreen({super.key});

  @override
  State<CheckScaleScreen> createState() => _CheckScaleScreenState();
}

class _CheckScaleScreenState extends State<CheckScaleScreen> {
  // Step 0: Pre-check
  double _stepSize = 5; // 1, 2, 5, 10, 20

  // Step 1: A - Phone alone
  double _readingA = 0;

  // Step 2: G - Goods alone
  double _readingG = 0;

  // Step 3: T - Both together
  double _readingT = 0;

  // Rate for overcharge calculation
  double _ratePerKg = 0;

  int _currentStep = 0;
  bool _isFirstRun = true;
  bool _isConfirming = false;
  ScaleCheckResult? _firstResult;

  final List<double> _stepSizes = [1, 2, 5, 10, 20];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final profileProvider = context.read<PhoneProfileProvider>();
      if (!profileProvider.hasProfile) {
        profileProvider.loadProfile();
      }
      final scanProvider = context.read<ScanProvider>();
      scanProvider.initializeCameras();
      scanProvider.initializeVoice();
    });
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = context.watch<PhoneProfileProvider>();
    final scanProvider = context.watch<ScanProvider>();

    if (!profileProvider.hasProfile) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text('Loading profile...', style: AppTheme.bodyMedium),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      appBar: AppBar(
        title: Text(
          _isConfirming ? 'Confirm Scale Check' : 'Check Scale',
          style: AppTheme.titleLarge.copyWith(color: Colors.white),
        ),
        backgroundColor: AppTheme.primaryGreen,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        automaticallyImplyLeading: _currentStep > 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Step indicator
            _buildStepIndicator(),

            // Scrollable step content
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(16),
                child: _buildStepContent(profileProvider, scanProvider),
              ),
            ),

            // Bottom navigation bar
            _buildNavigation(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIndicator() {
    final steps = [
      {'label': 'Ready', 'number': 0},
      {'label': 'Phone (A)', 'number': 1},
      {'label': 'Goods (G)', 'number': 2},
      {'label': 'Both (T)', 'number': 3},
    ];

    return Container(
      color: AppTheme.surfaceWhite,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: steps.map((step) {
              final stepNumber = step['number'] as int;
              final isDone = _currentStep > stepNumber;
              final isCurrent = _currentStep == stepNumber;
              final isActive = _currentStep >= stepNumber;

              return Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppTheme.primaryGreen
                            : AppTheme.surfaceGrey,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isCurrent
                              ? AppTheme.primaryGreenDark
                              : (isActive
                                  ? AppTheme.primaryGreen
                                  : AppTheme.borderColor),
                          width: isCurrent ? 2.5 : 1,
                        ),
                      ),
                      child: Center(
                        child: isDone
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : Text(
                                '$stepNumber',
                                style: TextStyle(
                                  color: isActive
                                      ? Colors.white
                                      : AppTheme.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step['label'] as String,
                      style: AppTheme.labelSmall.copyWith(
                        color: isActive
                            ? AppTheme.textPrimary
                            : AppTheme.textSecondary,
                        fontWeight:
                            isCurrent ? FontWeight.w700 : FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (_currentStep + 1) / steps.length,
              minHeight: 4,
              backgroundColor: AppTheme.surfaceGrey,
              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryGreen),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent(
    PhoneProfileProvider profileProvider,
    ScanProvider scanProvider,
  ) {
    switch (_currentStep) {
      case 0:
        return _buildPreCheckStep(profileProvider);
      case 1:
        return _buildStep1PhoneAlone(scanProvider);
      case 2:
        return _buildStep2GoodsAlone(scanProvider);
      case 3:
        return _buildStep3BothTogether(scanProvider);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildPreCheckStep(PhoneProfileProvider profileProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScaleCheckDiagrams.preCheckDiagram(),

        const SizedBox(height: 16),

        // Step size selector
        _buildSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Scale Step Size (d)', style: AppTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'The smallest increment your scale shows (e.g., 5g means it shows 0, 5, 10, 15...)',
                style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _stepSizes.map((size) {
                  final isSelected = _stepSize == size;
                  return FilterChip(
                    label: Text('${size.toInt()} g'),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _stepSize = size),
                    selectedColor:
                        AppTheme.primaryGreen.withValues(alpha: 0.16),
                    checkmarkColor: AppTheme.primaryGreen,
                    labelStyle: AppTheme.labelLarge.copyWith(
                      color: isSelected
                          ? AppTheme.primaryGreen
                          : AppTheme.textPrimary,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w400,
                    ),
                    side: BorderSide(
                      color: isSelected
                          ? AppTheme.primaryGreen
                          : AppTheme.borderColor,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        // Warning if step size is too large
        if (ScaleMath.largeStepWarning(
            profileProvider.phoneWeight, _stepSize)) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.warningAmber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.warningAmber.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.warningAmber),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Step size ${_stepSize.toInt()}g may be too large for reliable testing with a ${profileProvider.phoneWeight.toStringAsFixed(0)}g phone. Consider a finer scale.',
                    style: AppTheme.bodyMedium.copyWith(
                      color: AppTheme.warningAmberDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Hygiene reminder (kept intact)
        _buildSectionCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.health_and_safety_rounded,
                color: AppTheme.primaryGreen,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hygiene Reminder',
                      style: AppTheme.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• Place phone in a clean bag or wipe the scale pan\n• Ensure scale shows 0 before starting\n• Keep hands clean when handling goods',
                      style: AppTheme.bodyMedium.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep1PhoneAlone(ScanProvider scanProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScaleCheckDiagrams.phoneAloneDiagram(),
        const SizedBox(height: 16),
        _buildVoiceInputCard(
          label: 'Reading A (Phone Only)',
          value: _readingA,
          unit: 'g',
          hint: 'Say "Two hundred ten grams" or tap the box above to type',
          scanProvider: scanProvider,
          onVoiceResult: (value) => setState(() => _readingA = value),
          onKeypadTap: () => _showKeypadForReading(
            'A',
            _readingA,
            (v) => setState(() => _readingA = v),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2GoodsAlone(ScanProvider scanProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScaleCheckDiagrams.goodsAloneDiagram(),
        const SizedBox(height: 16),
        _buildCameraInputCard(
          label: 'Reading G (Goods Only)',
          value: _readingG,
          unit: 'g',
          hint: 'Align 7-segment display in camera frame or tap box to type',
          scanProvider: scanProvider,
          onWeightDetected: (v) => setState(() => _readingG = v),
          onKeypadTap: () => _showKeypadForReading(
            'G',
            _readingG,
            (v) => setState(() => _readingG = v),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3BothTogether(ScanProvider scanProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScaleCheckDiagrams.bothTogetherDiagram(),
        const SizedBox(height: 16),
        _buildVoiceInputCard(
          label: 'Reading T (Phone + Goods)',
          value: _readingT,
          unit: 'g',
          hint: 'Say "Five hundred grams" or tap the box above to type',
          scanProvider: scanProvider,
          onVoiceResult: (value) => setState(() => _readingT = value),
          onKeypadTap: () => _showKeypadForReading(
            'T',
            _readingT,
            (v) => setState(() => _readingT = v),
          ),
        ),
        const SizedBox(height: 16),
        _buildSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rate (Optional)', style: AppTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Enter rate per kg to estimate overcharge amount',
                style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showRateKeypad,
                      icon: const Icon(Icons.keyboard_rounded),
                      label: Text(
                        _ratePerKg > 0
                            ? '₹${_ratePerKg.toInt()}/kg'
                            : 'Enter Rate',
                        style: AppTheme.labelLarge,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryGreen,
                        side: BorderSide(color: AppTheme.primaryGreen),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  if (_ratePerKg > 0) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => setState(() => _ratePerKg = 0),
                      icon: const Icon(Icons.clear_rounded),
                      color: AppTheme.textSecondary,
                      tooltip: 'Clear rate',
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: child,
    );
  }

  Widget _buildValuePill({
    required double value,
    required String unit,
    required VoidCallback onTap,
  }) {
    final hasValue = value > 0;
    return Material(
      color: hasValue
          ? AppTheme.primaryGreen.withValues(alpha: 0.08)
          : AppTheme.surfaceGrey,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasValue ? AppTheme.primaryGreen : AppTheme.borderColor,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    hasValue ? value.toStringAsFixed(1) : 'Tap to enter',
                    style: (hasValue
                            ? AppTheme.monospaceLarge
                            : AppTheme.titleMedium)
                        .copyWith(
                      color: hasValue
                          ? AppTheme.primaryGreen
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
              if (hasValue) ...[
                const SizedBox(width: 8),
                Text(
                  unit,
                  style: AppTheme.headlineSmall.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Icon(
                Icons.edit_rounded,
                color: hasValue ? AppTheme.primaryGreen : AppTheme.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVoiceInputCard({
    required String label,
    required double value,
    required String unit,
    required String hint,
    required ScanProvider scanProvider,
    required Function(double) onVoiceResult,
    required VoidCallback onKeypadTap,
  }) {
    final isListening = scanProvider.isListening;

    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTheme.titleMedium),
          const SizedBox(height: 12),

          // Large 1-tap reading pill
          _buildValuePill(value: value, unit: unit, onTap: onKeypadTap),

          const SizedBox(height: 14),

          // Voice button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: isListening
                  ? scanProvider.stopListening
                  : () {
                      scanProvider
                          .startListening(timeout: const Duration(seconds: 8))
                          .listen(
                        (_) {},
                        onError: (_) {},
                        onDone: () {
                          final transcript = scanProvider.lastTranscript;
                          if (transcript.isNotEmpty) {
                            final parsed = RateParser.parse(transcript);
                            final weightMatch = RegExp(
                              r'(\d+(?:\.\d+)?)\s*(?:grams?|g|kg|kilo)',
                            ).firstMatch(transcript.toLowerCase());
                            if (weightMatch != null) {
                              double weight =
                                  double.parse(weightMatch.group(1)!);
                              if (transcript.toLowerCase().contains('kg') ||
                                  transcript.toLowerCase().contains('kilo')) {
                                weight *= 1000;
                              }
                              onVoiceResult(weight);
                            } else if (parsed.ratePerKg > 0 &&
                                parsed.hasWeight) {
                              onVoiceResult(parsed.weightGrams);
                            }
                          }
                        },
                      );
                    },
              icon: Icon(
                isListening ? Icons.stop_rounded : Icons.mic_rounded,
                size: 24,
              ),
              label: Text(
                isListening
                    ? 'Listening... Tap to stop'
                    : 'Tap to Speak Weight',
                style: AppTheme.titleSmall.copyWith(color: Colors.white),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isListening ? AppTheme.dangerRed : AppTheme.primaryGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          if (scanProvider.lastTranscript.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceGrey,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Heard: "${scanProvider.lastTranscript}"',
                style: AppTheme.bodySmall,
              ),
            ),
          ],

          const SizedBox(height: 10),
          Text(
            hint,
            style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraInputCard({
    required String label,
    required double value,
    required String unit,
    required String hint,
    required ScanProvider scanProvider,
    required ValueChanged<double> onWeightDetected,
    required VoidCallback onKeypadTap,
  }) {
    final cameraHeight =
        (MediaQuery.of(context).size.height * 0.24).clamp(180.0, 220.0);

    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTheme.titleMedium),
          const SizedBox(height: 12),

          // Large 1-tap reading pill
          _buildValuePill(value: value, unit: unit, onTap: onKeypadTap),

          const SizedBox(height: 14),

          // Bounded camera preview (180..220) with Capture button & OCR
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: cameraHeight,
              width: double.infinity,
              child: CameraScannerView(
                cameras: scanProvider.cameras,
                controller: scanProvider.cameraController,
                isTorchOn: scanProvider.isTorchOn,
                overlayText: 'Align scale display',
                onWeightDetected: onWeightDetected,
                onCaptureTap: onKeypadTap,
              ),
            ),
          ),

          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: scanProvider.isListening
                  ? scanProvider.stopListening
                  : () {
                      scanProvider
                          .startListening(timeout: const Duration(seconds: 8))
                          .listen(
                        (_) {},
                        onError: (_) {},
                        onDone: () {
                          final transcript = scanProvider.lastTranscript;
                          if (transcript.isNotEmpty) {
                            final weightMatch = RegExp(
                              r'(\d+(?:\.\d+)?)\s*(?:grams?|g|kg|kilo)',
                            ).firstMatch(transcript.toLowerCase());
                            if (weightMatch != null && mounted) {
                              var w = double.parse(weightMatch.group(1)!);
                              if (transcript.toLowerCase().contains('kg') ||
                                  transcript.toLowerCase().contains('kilo')) {
                                w *= 1000;
                              }
                              onWeightDetected(w);
                            }
                          }
                        },
                      );
                    },
              icon: Icon(
                scanProvider.isListening ? Icons.stop_rounded : Icons.mic_rounded,
                size: 20,
              ),
              label: Text(
                scanProvider.isListening ? 'Listening...' : 'Speak Weight',
                style: AppTheme.labelLarge,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryGreen,
                side: BorderSide(color: AppTheme.primaryGreen),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),
          Text(
            hint,
            style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  void _showKeypadForReading(
    String label,
    double currentValue,
    Function(double) onConfirm,
  ) {
    NumericKeypadBottomSheet.show(
      context,
      initialValue: currentValue > 0 ? currentValue.toStringAsFixed(1) : '',
      title: 'Enter Reading $label',
      label: 'Weight (g)',
      hint: 'e.g., 250.5',
      allowDecimal: true,
      maxDecimalPlaces: 1,
      maxIntegerDigits: 6,
      onNumberChanged: (_) {},
      onConfirm: (value) {
        onConfirm(value);
      },
    );
  }

  void _showRateKeypad() {
    NumericKeypadBottomSheet.show(
      context,
      initialValue: _ratePerKg > 0 ? _ratePerKg.toStringAsFixed(0) : '',
      title: 'Enter Rate per kg',
      label: 'Rate (₹/kg)',
      hint: 'e.g., 30',
      allowDecimal: false,
      maxDecimalPlaces: 0,
      maxIntegerDigits: 4,
      onNumberChanged: (_) {},
      onConfirm: (value) {
        setState(() => _ratePerKg = value);
      },
    );
  }

  Widget _buildNavigation() {
    final canProceed = _canProceed();
    final isLastStep = _currentStep == 3;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Row(
        children: [
          if (_currentStep > 0) ...[
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _currentStep--),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryGreen,
                  side: BorderSide(color: AppTheme.primaryGreen),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'Back',
                  style: AppTheme.labelLarge,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: canProceed ? _handleNext : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                isLastStep ? 'Check Scale' : 'Next',
                style: AppTheme.titleSmall.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _canProceed() {
    switch (_currentStep) {
      case 0:
        return true;
      case 1:
        return _readingA > 0;
      case 2:
        return _readingG > 0;
      case 3:
        return _readingT > 0;
      default:
        return false;
    }
  }

  void _handleNext() async {
    if (_currentStep < 3) {
      setState(() => _currentStep++);
    } else {
      await _runScaleCheck();
    }
  }

  Future<void> _runScaleCheck() async {
    final profileProvider = context.read<PhoneProfileProvider>();

    final input = ScaleCheckInput(
      P: profileProvider.phoneWeight,
      d: _stepSize,
      A: _readingA,
      G: _readingG,
      T: _readingT,
      ratePerKg: _ratePerKg,
    );

    final result = ScaleMath.check(input);

    if (_isFirstRun && result.requiresConfirmation) {
      // First RED - need confirmation run
      _firstResult = result;
      _isFirstRun = false;
      _isConfirming = true;
      _currentStep = 1; // Restart from step 1

      // Clear readings for re-entry
      setState(() {
        _readingA = 0;
        _readingG = 0;
        _readingT = 0;
      });

      if (mounted) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Scale Looks Wrong', style: AppTheme.titleLarge),
            content: Text(
              'The first check showed a RED result. Please repeat the 3-step check once to confirm.',
              style: AppTheme.bodyMedium,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'OK, Repeat Check',
                  style: AppTheme.labelLarge.copyWith(
                    color: AppTheme.primaryGreen,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    } else {
      // Final result
      ScaleCheckResult finalResult;
      bool confirmedTwice = false;

      if (_isConfirming) {
        confirmedTwice = _firstResult!.status == ScaleStatus.red &&
            result.status == ScaleStatus.red;

        if (confirmedTwice) {
          finalResult = result.copyWith(
            requiresConfirmation: false,
            explanation: '${result.explanation} Confirmed by repeat test.',
          );
        } else {
          finalResult = result;
        }
      } else {
        finalResult = result;
      }

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ResultScreen(
              result: finalResult,
              input: input,
              confirmedTwice: confirmedTwice,
            ),
          ),
        );
      }
    }
  }
}

// Extension to copy ScaleCheckResult with modifications
extension ScaleCheckResultExtension on ScaleCheckResult {
  ScaleCheckResult copyWith({
    double? k,
    double? b,
    double? W,
    double? overcharge,
    ScaleStatus? status,
    bool? requiresConfirmation,
    String? explanation,
  }) {
    return ScaleCheckResult(
      k: k ?? this.k,
      b: b ?? this.b,
      W: W ?? this.W,
      overcharge: overcharge ?? this.overcharge,
      status: status ?? this.status,
      requiresConfirmation: requiresConfirmation ?? this.requiresConfirmation,
      explanation: explanation ?? this.explanation,
    );
  }
}
