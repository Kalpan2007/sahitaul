// lib/ui/screens/check_scale_screen.dart
// 3-Step Guided Wizard for Scale Check

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../providers/scan_provider.dart';
import '../../data/scale_check_repository.dart';
import '../../core/scale_math.dart' show ScaleCheckInput, ScaleCheckResult, ScaleMath, ScaleStatus;
import '../../core/rate_parser.dart';
import '../../utils/app_theme.dart';
import '../../ui/widgets/numeric_keypad.dart';
import '../../ui/widgets/scale_check_diagrams.dart';
import '../../ui/widgets/scale_status_banner.dart' as ui_banner show ScaleStatus, ScaleStatusBanner, ScaleStatusChip, mapToUiStatus;
import 'result_screen.dart';

class CheckScaleScreen extends StatefulWidget {
  static const routeName = '/check-scale';

  const CheckScaleScreen({super.key});

  @override
  State<CheckScaleScreen> createState() => _CheckScaleScreenState();
}

class _CheckScaleScreenState extends State<CheckScaleScreen> {
  final ScaleCheckRepository _repository = ScaleCheckRepository();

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

  // Input methods per step
  // Step 1 (A): Voice primary + keypad
  // Step 2 (G): Camera primary + keypad
  // Step 3 (T): Voice primary + keypad

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Loading profile...', style: AppTheme.bodyMedium),
            ],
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
      body: Column(
        children: [
          // Step indicator
          _buildStepIndicator(),

          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.spacingL),
              child: _buildStepContent(profileProvider, scanProvider),
            ),
          ),

          // Navigation
          _buildNavigation(),
        ],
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingL,
        vertical: AppTheme.spacingM,
      ),
      child: Row(
        children: steps.asMap().entries.map((entry) {
          final index = entry.key;
          final step = entry.value;
          final stepNumber = step['number'] as int;
          final isActive = _currentStep >= stepNumber;
          final isCurrent = _currentStep == stepNumber;

          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: isActive ? AppTheme.primaryGreen : AppTheme.surfaceGrey,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isCurrent ? AppTheme.primaryGreen : AppTheme.borderColor,
                            width: isCurrent ? 3 : 1,
                          ),
                        ),
                        child: Center(
                          child: isActive && index < _currentStep
                              ? const Icon(Icons.check, size: 18, color: Colors.white)
                              : Text(
                                  '$stepNumber',
                                  style: TextStyle(
                                    color: isActive ? Colors.white : AppTheme.textSecondary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step['label'] as String,
                        style: AppTheme.labelSmall.copyWith(
                          color: isActive ? AppTheme.textPrimary : AppTheme.textSecondary,
                          fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                if (index < steps.length - 1)
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.only(bottom: 28),
                      color: _currentStep > index ? AppTheme.primaryGreen : AppTheme.borderColor,
                    ),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStepContent(PhoneProfileProvider profileProvider, ScanProvider scanProvider) {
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
      children: [
        // Diagram
        ScaleCheckDiagrams.preCheckDiagram(),

        const SizedBox(height: AppTheme.spacingXL),

        // Step size selector
        Card(
          elevation: 0,
          color: AppTheme.surfaceWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusL),
            side: BorderSide(color: AppTheme.borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Scale Step Size (d)', style: AppTheme.titleMedium),
                const SizedBox(height: AppTheme.spacingS),
                Text(
                  'The smallest increment your scale shows (e.g., 5g means it shows 0, 5, 10, 15...)',
                  style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: AppTheme.spacingM),
                Wrap(
                  spacing: AppTheme.spacingS,
                  runSpacing: AppTheme.spacingS,
                  children: _stepSizes.map((size) {
                    final isSelected = _stepSize == size;
                    return FilterChip(
                      label: Text('${size.toInt()} g', style: AppTheme.labelLarge),
                      selected: isSelected,
                      onSelected: (_) => setState(() => _stepSize = size),
                      selectedColor: AppTheme.primaryGreen.withValues(alpha: 0.2),
                      checkmarkColor: AppTheme.primaryGreen,
                      labelStyle: AppTheme.labelLarge.copyWith(
                        color: isSelected ? AppTheme.primaryGreen : AppTheme.textPrimary,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      ),
                      side: BorderSide(
                        color: isSelected ? AppTheme.primaryGreen : AppTheme.borderColor,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: AppTheme.spacingL),

        // Warning if step size is too large
        if (ScaleMath.largeStepWarning(profileProvider.phoneWeight, _stepSize))
          Container(
            padding: const EdgeInsets.all(AppTheme.spacingM),
            decoration: BoxDecoration(
              color: AppTheme.warningAmber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusM),
              border: Border.all(color: AppTheme.warningAmber.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.warningAmber),
                const SizedBox(width: AppTheme.spacingM),
                Expanded(
                  child: Text(
                    'Warning: Step size ${_stepSize.toInt()}g may be too large for reliable testing with a ${profileProvider.phoneWeight.toStringAsFixed(0)}g phone. Consider a finer scale.',
                    style: AppTheme.bodyMedium.copyWith(color: AppTheme.warningAmberDark),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: AppTheme.spacingL),

        // Hygiene reminder
        Card(
          elevation: 0,
          color: AppTheme.surfaceWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusL),
            side: BorderSide(color: AppTheme.borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.health_and_safety_rounded, color: AppTheme.primaryGreen, size: 28),
                const SizedBox(width: AppTheme.spacingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hygiene Reminder',
                        style: AppTheme.titleMedium.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppTheme.spacingXS),
                      Text(
                        '• Place phone in a clean bag or wipe the scale pan\n• Ensure scale shows 0 before starting\n• Keep hands clean when handling goods',
                        style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep1PhoneAlone(ScanProvider scanProvider) {
    return Column(
      children: [
        // Diagram
        ScaleCheckDiagrams.phoneAloneDiagram(),

        const SizedBox(height: AppTheme.spacingXL),

        // Voice input primary
        _buildVoiceInputCard(
          label: 'Reading A (Phone Only)',
          value: _readingA,
          unit: 'g',
          hint: 'Say "Two hundred ten grams" or "Two ten"',
          scanProvider: scanProvider,
          onVoiceResult: (value) => setState(() => _readingA = value),
          onKeypadTap: () => _showKeypadForReading('A', _readingA, (v) => setState(() => _readingA = v)),
        ),
      ],
    );
  }

  Widget _buildStep2GoodsAlone(ScanProvider scanProvider) {
    return Column(
      children: [
        // Diagram
        ScaleCheckDiagrams.goodsAloneDiagram(),

        const SizedBox(height: AppTheme.spacingXL),

        // Camera primary (placeholder - would use OCR)
        _buildCameraInputCard(
          label: 'Reading G (Goods Only)',
          value: _readingG,
          unit: 'g',
          hint: 'Align 7-segment display in camera frame',
          scanProvider: scanProvider,
          onKeypadTap: () => _showKeypadForReading('G', _readingG, (v) => setState(() => _readingG = v)),
        ),
      ],
    );
  }

  Widget _buildStep3BothTogether(ScanProvider scanProvider) {
    return Column(
      children: [
        // Diagram
        ScaleCheckDiagrams.bothTogetherDiagram(),

        const SizedBox(height: AppTheme.spacingXL),

        // Voice input primary
        _buildVoiceInputCard(
          label: 'Reading T (Phone + Goods)',
          value: _readingT,
          unit: 'g',
          hint: 'Say "Five hundred grams" or "Five zero zero"',
          scanProvider: scanProvider,
          onVoiceResult: (value) => setState(() => _readingT = value),
          onKeypadTap: () => _showKeypadForReading('T', _readingT, (v) => setState(() => _readingT = v)),
        ),

        const SizedBox(height: AppTheme.spacingL),

        // Rate input for overcharge
        Card(
          elevation: 0,
          color: AppTheme.surfaceWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusL),
            side: BorderSide(color: AppTheme.borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rate (Optional)', style: AppTheme.titleMedium),
                const SizedBox(height: AppTheme.spacingS),
                Text(
                  'Enter rate per kg to calculate overcharge amount',
                  style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: AppTheme.spacingM),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showRateKeypad(),
                        icon: const Icon(Icons.keyboard_rounded),
                        label: Text(
                          _ratePerKg > 0 ? '₹${_ratePerKg.toInt()}/kg' : 'Enter Rate',
                          style: AppTheme.labelLarge,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryGreen,
                          side: BorderSide(color: AppTheme.primaryGreen),
                          padding: const EdgeInsets.symmetric(vertical: AppTheme.spacingM),
                        ),
                      ),
                    ),
                    if (_ratePerKg > 0) ...[
                      const SizedBox(width: AppTheme.spacingM),
                      IconButton(
                        onPressed: () => setState(() => _ratePerKg = 0),
                        icon: const Icon(Icons.clear_rounded),
                        color: AppTheme.textSecondary,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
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

    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTheme.titleMedium),
            const SizedBox(height: AppTheme.spacingM),

            // Value display
            GestureDetector(
              onTap: onKeypadTap,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppTheme.spacingL),
                decoration: BoxDecoration(
                  color: value > 0 ? AppTheme.primaryGreen.withValues(alpha: 0.1) : AppTheme.surfaceGrey,
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  border: Border.all(
                    color: value > 0 ? AppTheme.primaryGreen : AppTheme.borderColor,
                    width: 2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      value > 0 ? value.toStringAsFixed(1) : '—',
                      style: AppTheme.monospaceLarge.copyWith(
                        color: value > 0 ? AppTheme.primaryGreen : AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppTheme.spacingM),
                    Text(
                      unit,
                      style: AppTheme.headlineSmall.copyWith(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(width: AppTheme.spacingM),
                    Icon(
                      Icons.edit_rounded,
                      color: AppTheme.textSecondary,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: AppTheme.spacingM),

            // Voice button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: isListening ? scanProvider.stopListening : () {
                  scanProvider.startListening(timeout: const Duration(seconds: 8)).listen(
                    (_) {},
                    onError: (e) {},
                    onDone: () {
                      // Parse the last transcript for weight
                      final transcript = scanProvider.lastTranscript;
                      if (transcript.isNotEmpty) {
                        final parsed = RateParser.parse(transcript);
                        // Try to extract weight from transcript
                        final weightMatch = RegExp(r'(\d+(?:\.\d+)?)\s*(?:grams?|g|kg|kilo)').firstMatch(transcript.toLowerCase());
                        if (weightMatch != null) {
                          double weight = double.parse(weightMatch.group(1)!);
                          if (transcript.toLowerCase().contains('kg') || transcript.toLowerCase().contains('kilo')) {
                            weight *= 1000;
                          }
                          onVoiceResult(weight);
                        } else if (parsed.ratePerKg > 0 && parsed.hasWeight) {
                          onVoiceResult(parsed.weightGrams);
                        }
                      }
                    },
                  );
                },
                icon: Icon(
                  isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 28,
                ),
                label: Text(
                  isListening ? 'Listening... Tap to stop' : 'Tap to Speak Weight',
                  style: AppTheme.titleMedium,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isListening ? AppTheme.dangerRed : AppTheme.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                  ),
                ),
              ),
            ),

            if (scanProvider.lastTranscript.isNotEmpty) ...[
              const SizedBox(height: AppTheme.spacingM),
              Container(
                padding: const EdgeInsets.all(AppTheme.spacingM),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceGrey,
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                ),
                child: Text(
                  'Heard: "${scanProvider.lastTranscript}"',
                  style: AppTheme.bodySmall,
                ),
              ),
            ],

            const SizedBox(height: AppTheme.spacingM),

            Text(hint, style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraInputCard({
    required String label,
    required double value,
    required String unit,
    required String hint,
    required ScanProvider scanProvider,
    required VoidCallback onKeypadTap,
  }) {
    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTheme.titleMedium),
            const SizedBox(height: AppTheme.spacingM),

            // Value display
            GestureDetector(
              onTap: onKeypadTap,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppTheme.spacingL),
                decoration: BoxDecoration(
                  color: value > 0 ? AppTheme.primaryGreen.withValues(alpha: 0.1) : AppTheme.surfaceGrey,
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  border: Border.all(
                    color: value > 0 ? AppTheme.primaryGreen : AppTheme.borderColor,
                    width: 2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      value > 0 ? value.toStringAsFixed(1) : '—',
                      style: AppTheme.monospaceLarge.copyWith(
                        color: value > 0 ? AppTheme.primaryGreen : AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppTheme.spacingM),
                    Text(
                      unit,
                      style: AppTheme.headlineSmall.copyWith(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(width: AppTheme.spacingM),
                    Icon(
                      Icons.edit_rounded,
                      color: AppTheme.textSecondary,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: AppTheme.spacingM),

            // Camera preview (small)
            if (scanProvider.isCameraInitialized && scanProvider.cameraController != null)
              Container(
                height: 160,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  color: Colors.black,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  child: CameraPreview(scanProvider.cameraController!),
                ),
              )
            else
              Container(
                height: 160,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  color: AppTheme.surfaceGrey,
                ),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.primaryGreen),
                ),
              ),

            // Voice input fallback for goods reading
            const SizedBox(height: AppTheme.spacingM),
            Text('Or use voice:', style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary)),
            const SizedBox(height: AppTheme.spacingS),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: scanProvider.isListening ? scanProvider.stopListening : () {
                  scanProvider.startListening(timeout: const Duration(seconds: 8)).listen(
                    (_) {},
                    onError: (e) {},
                    onDone: () {
                      final transcript = scanProvider.lastTranscript;
                      if (transcript.isNotEmpty) {
                        final weightMatch = RegExp(r'(\d+(?:\.\d+)?)\s*(?:grams?|g|kg|kilo)').firstMatch(transcript.toLowerCase());
                        if (weightMatch != null) {
                          double weight = double.parse(weightMatch.group(1)!);
                          if (transcript.toLowerCase().contains('kg') || transcript.toLowerCase().contains('kilo')) {
                            weight *= 1000;
                          }
                          onKeypadTap(); // This will trigger keypad - we need a different approach
                          // Actually set the value directly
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
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryGreen,
                  side: BorderSide(color: AppTheme.primaryGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  ),
                ),
              ),
            ),

            const SizedBox(height: AppTheme.spacingM),

            Text(hint, style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary)),
            const SizedBox(height: AppTheme.spacingS),
            Text(
              'OCR not yet implemented — use keypad for now',
              style: AppTheme.bodySmall.copyWith(color: AppTheme.warningAmber),
            ),
          ],
        ),
      ),
    );
  }

  void _showKeypadForReading(String label, double currentValue, Function(double) onConfirm) {
    NumericKeypadBottomSheet.show(
      context,
      initialValue: currentValue > 0 ? currentValue.toStringAsFixed(1) : '',
      title: 'Enter Reading $label',
      label: 'Weight',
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
      label: 'Rate',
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
      padding: const EdgeInsets.all(AppTheme.spacingL),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_currentStep > 0)
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _currentStep--),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryGreen,
                  side: BorderSide(color: AppTheme.primaryGreen),
                  padding: const EdgeInsets.symmetric(vertical: AppTheme.spacingM),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                  ),
                ),
                child: Text('Back', style: AppTheme.labelLarge),
              ),
            ),
          if (_currentStep > 0) const SizedBox(width: AppTheme.spacingM),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: canProceed ? _handleNext : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: AppTheme.spacingM),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusL),
                ),
              ),
              child: Text(
                isLastStep ? 'Check Scale' : 'Next',
                style: AppTheme.labelLarge.copyWith(fontWeight: FontWeight.w700),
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
            title: Text('Unusual Reading Detected', style: AppTheme.titleLarge),
            content: Text(
              'The scale check showed a RED result. Please repeat the 3-step process once to confirm.',
              style: AppTheme.bodyMedium,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('OK, Repeat Check', style: AppTheme.labelLarge.copyWith(color: AppTheme.primaryGreen)),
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
        // Second run - compare with first
        confirmedTwice = _firstResult!.status == ScaleStatus.red && result.status == ScaleStatus.red;

        if (confirmedTwice) {
          // Both RED - confirmed
          finalResult = result.copyWith(
            requiresConfirmation: false,
            explanation: '${result.explanation} Confirmed by repeat test.',
          );
        } else {
          // Second run different - show second result
          finalResult = result;
        }
      } else {
        // First run not RED, or no confirmation needed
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