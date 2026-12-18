// lib/ui/screens/check_bill_screen.dart
// Daily weight × rate calculator with camera, voice, and keypad

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

  double _effectiveWeight(ScanProvider scanProvider) {
    if (_scannedWeight > 0) return _scannedWeight;
    return scanProvider.stabilizedWeight ?? 0;
  }

  double _calculateTotal(double weightGrams) =>
      BillMath.calculateTotal(weightGrams, _ratePerKg);

  void _onRateSelected(double rate) {
    setState(() {
      _ratePerKg = rate;
    });
  }

  void _onVoiceRateParsed(ParsedRate parsed) {
    setState(() {
      if (parsed.ratePerKg > 0) {
        _ratePerKg = parsed.ratePerKg;
      }
      if (parsed.hasWeight && parsed.weightGrams > 0) {
        _scannedWeight = parsed.weightGrams;
      }
      if (parsed.item != 'unknown') {
        final formatted =
            parsed.item[0].toUpperCase() + parsed.item.substring(1);
        _itemName = formatted;
        _itemController.text = formatted;
      }
    });
  }

  Future<void> _saveBill(double weightGrams) async {
    if (weightGrams <= 0) {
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

    final effectiveItemName =
        _itemName.trim().isEmpty ? 'Groceries' : _itemName.trim();

    setState(() => _isSaving = true);
    final totalAmount = _calculateTotal(weightGrams);

    try {
      await _billRepository.insertBill(
        Bill(
          itemName: effectiveItemName,
          weightGrams: weightGrams,
          ratePerKg: _ratePerKg,
          totalAmount: totalAmount,
          createdAt: DateTime.now(),
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Bill saved: ${_itemName.trim()} - ₹${totalAmount.toStringAsFixed(2)}',
            ),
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

  void _showWeightKeypad(double currentWeight) {
    NumericKeypadBottomSheet.show(
      context,
      initialValue: currentWeight > 0 ? currentWeight.toStringAsFixed(1) : '',
      title: 'Enter Weight',
      label: 'Weight (g)',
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

  void _showRateKeypad() {
    NumericKeypadBottomSheet.show(
      context,
      initialValue: _ratePerKg > 0 ? _ratePerKg.toStringAsFixed(0) : '',
      title: 'Enter Rate per kg',
      label: 'Rate (₹/kg)',
      hint: 'e.g., 40',
      allowDecimal: false,
      maxDecimalPlaces: 0,
      maxIntegerDigits: 4,
      onNumberChanged: (_) {},
      onConfirm: (value) {
        setState(() => _ratePerKg = value);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scanProvider = context.watch<ScanProvider>();
    final effectiveWeight = _effectiveWeight(scanProvider);
    final totalAmount = _calculateTotal(effectiveWeight);
    final cameraHeight =
        (MediaQuery.of(context).size.height * 0.25).clamp(180.0, 220.0);

    // Listen to voice events
    if (scanProvider.isListening && scanProvider.lastParsedRate != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _onVoiceRateParsed(scanProvider.lastParsedRate!);
        }
      });
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      appBar: AppBar(
        title: Text(
          'Check Bill',
          style: AppTheme.titleLarge.copyWith(color: Colors.white),
        ),
        backgroundColor: AppTheme.primaryGreen,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Bounded Camera Preview Card
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: cameraHeight,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      CameraScannerView(
                        cameras: scanProvider.cameras,
                        controller: scanProvider.cameraController,
                        onTorchToggle: () {},
                        isTorchOn: scanProvider.isTorchOn,
                        overlayText: 'Align scale display',
                        onWeightDetected: (weight) {
                          setState(() => _scannedWeight = weight);
                        },
                        onCaptureTap: () => _showWeightKeypad(effectiveWeight),
                      ),
                      if (effectiveWeight > 0)
                        Positioned(
                          bottom: 12,
                          left: 12,
                          right: 12,
                          child: Center(
                            child: GestureDetector(
                              onTap: () => _showWeightKeypad(effectiveWeight),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.78),
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.radiusFull),
                                  boxShadow: AppTheme.elevatedShadow,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '${effectiveWeight.toStringAsFixed(1)} g',
                                        style: AppTheme.titleMedium.copyWith(
                                          color: Colors.white,
                                          fontFamily: 'monospace',
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.edit_rounded,
                                      size: 16,
                                      color: Colors.white70,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // 1-Tap Weight & Rate Edit Pills
              _buildCard(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildEditPill(
                        label: 'Weight',
                        value: effectiveWeight > 0
                            ? '${effectiveWeight.toStringAsFixed(1)} g'
                            : 'Tap to enter',
                        isSet: effectiveWeight > 0,
                        icon: Icons.scale_rounded,
                        onTap: () => _showWeightKeypad(effectiveWeight),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildEditPill(
                        label: 'Rate',
                        value: _ratePerKg > 0
                            ? '₹${_ratePerKg.toStringAsFixed(0)}/kg'
                            : 'Tap to enter',
                        isSet: _ratePerKg > 0,
                        icon: Icons.currency_rupee_rounded,
                        onTap: _showRateKeypad,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Item Name & Quick Rates Card
              _buildCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _itemController,
                      decoration: InputDecoration(
                        labelText: 'Item Name',
                        hintText: 'e.g., Tomato, Potato, Paneer',
                        prefixIcon: Icon(
                          Icons.shopping_basket_rounded,
                          color: AppTheme.primaryGreen,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: AppTheme.primaryGreen,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                      onChanged: (value) => setState(() => _itemName = value),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 16),
                    Text('Quick Rates', style: AppTheme.titleSmall),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _presetRates.map((rate) {
                        final isSelected = _ratePerKg == rate;
                        return FilterChip(
                          label: Text('₹${rate.toInt()}/kg'),
                          selected: isSelected,
                          onSelected: (_) => _onRateSelected(rate),
                          selectedColor:
                              AppTheme.primaryGreen.withValues(alpha: 0.16),
                          checkmarkColor: AppTheme.primaryGreen,
                          labelStyle: AppTheme.labelMedium.copyWith(
                            color: isSelected
                                ? AppTheme.primaryGreen
                                : AppTheme.textPrimary,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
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

              const SizedBox(height: 16),

              // Voice Rate Input Card
              _buildCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.mic_rounded, color: AppTheme.primaryGreen),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Speak Item & Rate',
                            style: AppTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Say "500 gram tomato 40 rupees kilo" or "Aloo 30 rs"',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: scanProvider.isListening
                            ? scanProvider.stopListening
                            : () {
                                scanProvider
                                    .startListening()
                                    .listen((_) {}, onError: (_) {});
                              },
                        icon: Icon(
                          scanProvider.isListening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          size: 24,
                        ),
                        label: Text(
                          scanProvider.isListening
                              ? 'Listening... Tap to Stop'
                              : 'Tap to Speak',
                          style: AppTheme.titleSmall.copyWith(
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: scanProvider.isListening
                              ? AppTheme.dangerRed
                              : AppTheme.primaryGreen,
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Heard: "${scanProvider.lastTranscript}"',
                              style: AppTheme.bodySmall,
                            ),
                            if (scanProvider.lastParsedRate != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Parsed: ${scanProvider.lastParsedRate!.item} @ ₹${scanProvider.lastParsedRate!.ratePerKg.toStringAsFixed(0)}/kg',
                                style: AppTheme.labelMedium.copyWith(
                                  color: AppTheme.primaryGreen,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Live Total & Save Bill Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primaryGreen, AppTheme.primaryGreenDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryGreen.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      'Total Amount',
                      style: AppTheme.bodyMedium.copyWith(color: Colors.white70),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '₹${totalAmount.toStringAsFixed(2)}',
                        style: AppTheme.monospaceLarge.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: (effectiveWeight > 0 &&
                                _ratePerKg > 0 &&
                                _itemName.trim().isNotEmpty &&
                                !_isSaving)
                            ? () => _saveBill(effectiveWeight)
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.primaryGreen,
                          disabledBackgroundColor:
                              Colors.white.withValues(alpha: 0.45),
                          disabledForegroundColor:
                              AppTheme.primaryGreenDark.withValues(alpha: 0.6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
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
                                style: AppTheme.titleMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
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

  Widget _buildEditPill({
    required String label,
    required String value,
    required bool isSet,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isSet
          ? AppTheme.primaryGreen.withValues(alpha: 0.08)
          : AppTheme.surfaceGrey,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSet ? AppTheme.primaryGreen : AppTheme.borderColor,
              width: isSet ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isSet ? AppTheme.primaryGreen : AppTheme.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTheme.labelSmall.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: AppTheme.titleSmall.copyWith(
                        color: isSet
                            ? AppTheme.primaryGreen
                            : AppTheme.textPrimary,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.edit_rounded,
                size: 16,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
