// lib/ui/screens/check_bill_screen.dart
// Daily weight × rate calculator with camera, voice, and keypad

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../providers/scan_provider.dart';
import '../../data/bill_repository.dart';
import '../../core/bill_math.dart';
import '../../core/rate_parser.dart';
import '../../utils/app_theme.dart';
import '../../ui/widgets/numeric_keypad.dart';
import '../../ui/widgets/camera_scanner_view.dart';

class CheckBillScreen extends StatefulWidget {
  static const routeName = '/check-bill';

  const CheckBillScreen({super.key});

  @override
  State<CheckBillScreen> createState() => _CheckBillScreenState();
}

class _CheckBillScreenState extends State<CheckBillScreen> {
  final BillRepository _billRepository = BillRepository();
  final _itemController = TextEditingController();

  double _scannedWeight = 0;
  double _ratePerKg = 0;
  String _itemName = '';
  bool _isSaving = false;

  // Preset rates
  final List<double> _presetRates = [20, 30, 40, 50, 60, 80, 100];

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
  void dispose() {
    _itemController.dispose();
    super.dispose();
  }

  double get _totalAmount => BillMath.calculateTotal(_scannedWeight, _ratePerKg);

  void _onRateSelected(double rate) {
    setState(() {
      _ratePerKg = rate;
    });
  }

  void _onVoiceRateParsed(ParsedRate parsed) {
    setState(() {
      _ratePerKg = parsed.ratePerKg;
      if (parsed.hasWeight && _scannedWeight == 0) {
        _scannedWeight = parsed.weightGrams;
      }
      if (_itemName.isEmpty && parsed.item != 'unknown') {
        _itemName = parsed.item;
        _itemController.text = parsed.item;
      }
    });
  }

  Future<void> _saveBill() async {
    if (_scannedWeight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please scan or enter a weight'),
          backgroundColor: AppTheme.dangerRed,
        ),
      );
      return;
    }

    if (_ratePerKg <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter or speak a rate'),
          backgroundColor: AppTheme.dangerRed,
        ),
      );
      return;
    }

    if (_itemName.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter an item name'),
          backgroundColor: AppTheme.dangerRed,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _billRepository.insertBill(
        Bill(
          itemName: _itemName.trim(),
          weightGrams: _scannedWeight,
          ratePerKg: _ratePerKg,
          totalAmount: _totalAmount,
          createdAt: DateTime.now(),
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bill saved: ${_itemName} - ₹${_totalAmount.toStringAsFixed(2)}'),
            backgroundColor: AppTheme.primaryGreen,
          ),
        );
        _resetForm();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: AppTheme.dangerRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _resetForm() {
    setState(() {
      _scannedWeight = 0;
      _ratePerKg = 0;
      _itemName = '';
      _itemController.clear();
      context.read<ScanProvider>().clearFrames();
    });
  }

  void _showWeightKeypad() {
    NumericKeypadBottomSheet.show(
      context,
      initialValue: _scannedWeight > 0 ? _scannedWeight.toStringAsFixed(1) : '',
      title: 'Enter Weight',
      label: 'Weight',
      hint: 'e.g., 250.5',
      allowDecimal: true,
      maxDecimalPlaces: 1,
      maxIntegerDigits: 6,
      onNumberChanged: (_) {},
      onConfirm: (value) {
        setState(() => _scannedWeight = value);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scanProvider = context.watch<ScanProvider>();
    final profileProvider = context.watch<PhoneProfileProvider>();

    // Listen to voice events
    if (scanProvider.isListening && scanProvider.lastParsedRate != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _onVoiceRateParsed(scanProvider.lastParsedRate!);
      });
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      appBar: AppBar(
        title: Text('Check Bill', style: AppTheme.titleLarge.copyWith(color: Colors.white)),
        backgroundColor: AppTheme.primaryGreen,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // Camera Preview Section
          SizedBox(
            height: 280,
            child: Stack(
              children: [
                CameraScannerView(
                  cameras: scanProvider.cameras,
                  controller: scanProvider.cameraController,
                  onTorchToggle: () {},
                  isTorchOn: scanProvider.isTorchOn,
                  overlayText: 'Align 7-segment display in frame',
                ),
                // Weight pill overlay
                if (_scannedWeight > 0 || scanProvider.stabilizedWeight != null)
                  Positioned(
                    bottom: 16,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.spacingL,
                          vertical: AppTheme.spacingM,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                          boxShadow: AppTheme.elevatedShadow,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Weight: ',
                              style: AppTheme.bodyLarge.copyWith(color: Colors.white70),
                            ),
                            GestureDetector(
                              onTap: _showWeightKeypad,
                              child: Text(
                                '${(_scannedWeight > 0 ? _scannedWeight : scanProvider.stabilizedWeight!).toStringAsFixed(1)} g',
                                style: AppTheme.monospaceMedium.copyWith(color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: AppTheme.spacingS),
                            Icon(
                              Icons.edit_rounded,
                              size: 18,
                              color: Colors.white70,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Weight Input / Edit
          if (_scannedWeight == 0 && scanProvider.stabilizedWeight == null)
            Container(
              height: 100,
              color: AppTheme.surfaceWhite,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Scan weight or tap to enter manually',
                      style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: AppTheme.spacingM),
                    OutlinedButton.icon(
                      onPressed: _showWeightKeypad,
                      icon: const Icon(Icons.keyboard_rounded),
                      label: Text('Enter Weight', style: AppTheme.labelLarge),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryGreen,
                        side: BorderSide(color: AppTheme.primaryGreen),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.spacingXL,
                          vertical: AppTheme.spacingM,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Item Name Input
          Container(
            color: AppTheme.surfaceWhite,
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: TextField(
              controller: _itemController,
              decoration: InputDecoration(
                labelText: 'Item Name',
                hintText: 'e.g., Tomato, Potato, Paneer',
                prefixIcon: Icon(Icons.shopping_basket_rounded, color: AppTheme.primaryGreen),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  borderSide: BorderSide(color: AppTheme.primaryGreen, width: 2),
                ),
              ),
              onChanged: (value) => _itemName = value,
              textCapitalization: TextCapitalization.words,
            ),
          ),

          const SizedBox(height: AppTheme.spacingM),

          // Voice Rate Input
          Container(
            color: AppTheme.surfaceWhite,
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.mic_rounded, color: AppTheme.primaryGreen),
                    const SizedBox(width: AppTheme.spacingS),
                    Text('Speak Rate', style: AppTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: AppTheme.spacingS),
                Text(
                  'Say "Tomato 30 rupees per kilo" or "Aloo 20 rupaye kilo"',
                  style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: AppTheme.spacingM),
                SizedBox(
                  width: double.infinity,
                  height: 64,
                  child: ElevatedButton.icon(
                    onPressed: scanProvider.isListening ? scanProvider.stopListening : () {
                      scanProvider.startListening().listen((_) {}, onError: (e) {});
                    },
                    icon: Icon(
                      scanProvider.isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 28,
                    ),
                    label: Text(
                      scanProvider.isListening ? 'Listening...' : 'Tap to Speak',
                      style: AppTheme.titleMedium,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: scanProvider.isListening ? AppTheme.dangerRed : AppTheme.primaryGreen,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Heard: "${scanProvider.lastTranscript}"',
                          style: AppTheme.bodySmall,
                        ),
                        if (scanProvider.lastParsedRate != null) ...[
                          const SizedBox(height: AppTheme.spacingXS),
                          Text(
                            'Parsed: ${scanProvider.lastParsedRate!.item} @ ₹${scanProvider.lastParsedRate!.ratePerKg.toStringAsFixed(0)}/kg',
                            style: AppTheme.labelMedium.copyWith(color: AppTheme.primaryGreen),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: AppTheme.spacingM),

          // Quick Rate Keypad
          Container(
            color: AppTheme.surfaceWhite,
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Quick Rates', style: AppTheme.titleMedium),
                const SizedBox(height: AppTheme.spacingM),
                Wrap(
                  spacing: AppTheme.spacingS,
                  runSpacing: AppTheme.spacingS,
                  children: _presetRates.map((rate) {
                    final isSelected = _ratePerKg == rate;
                    return FilterChip(
                      label: Text('₹${rate.toInt()}/kg', style: AppTheme.labelMedium),
                      selected: isSelected,
                      onSelected: (_) => _onRateSelected(rate),
                      selectedColor: AppTheme.primaryGreen.withValues(alpha: 0.2),
                      checkmarkColor: AppTheme.primaryGreen,
                      labelStyle: AppTheme.labelMedium.copyWith(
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

          const Spacer(),

          // Live Total Display
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppTheme.spacingL),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primaryGreen, AppTheme.primaryGreenDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryGreen.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  'Total Amount',
                  style: AppTheme.bodyMedium.copyWith(color: Colors.white70),
                ),
                const SizedBox(height: AppTheme.spacingS),
                Text(
                  '₹${_totalAmount.toStringAsFixed(2)}',
                  style: AppTheme.monospaceLarge.copyWith(color: Colors.white),
                ),
                const SizedBox(height: AppTheme.spacingM),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: (_scannedWeight > 0 && _ratePerKg > 0 && _itemName.isNotEmpty && !_isSaving)
                        ? _saveBill
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.primaryGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusL),
                      ),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            'Save Bill',
                            style: AppTheme.titleMedium.copyWith(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      // Bottom sheet for weight keypad - using NumericKeypadBottomSheet instead
      // bottomSheet: removed since we use showModalBottomSheet
    );
  }
}