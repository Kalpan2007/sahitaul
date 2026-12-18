// lib/ui/screens/result_screen.dart
// Result screen showing scale check outcome with explanation

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../data/scale_check_repository.dart';
import '../../core/scale_math.dart' show ScaleCheckResult, ScaleCheckInput, ScaleStatus;
import '../../utils/app_theme.dart';
import '../../ui/theme/app_colors.dart' show StatusColors;
import '../../ui/widgets/scale_status_banner.dart' as ui_banner show ScaleStatus, ScaleStatusBanner, ScaleStatusChip, mapToUiStatus;
import 'home_screen.dart';

class ResultScreen extends StatefulWidget {
  static const routeName = '/result';

  final ScaleCheckResult result;
  final ScaleCheckInput input;
  final bool confirmedTwice;

  const ResultScreen({
    super.key,
    required this.result,
    required this.input,
    this.confirmedTwice = false,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final ScaleCheckRepository _repository = ScaleCheckRepository();
  bool _isSaving = false;
  late ui_banner.ScaleStatus _uiStatus;

  @override
  Widget build(BuildContext context) {
    final uiStatus = ui_banner.mapToUiStatus(widget.result.status);
    final statusColor = StatusColors.getStatusColor(uiStatus);

    // Store uiStatus as a field for use in helper methods
    _uiStatus = uiStatus;

    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      appBar: AppBar(
        title: Text('Scale Check Result', style: AppTheme.titleLarge.copyWith(color: Colors.white)),
        backgroundColor: statusColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Column(
          children: [
            // Status Banner
            ui_banner.ScaleStatusBanner(
              status: _uiStatus,
              confirmedTwice: widget.confirmedTwice,
              showIcon: true,
              compact: false,
            ),

            const SizedBox(height: AppTheme.spacingXL),

            // Main Result Card
            _buildResultCard(statusColor),

            const SizedBox(height: AppTheme.spacingL),

            // Breakdown Card
            _buildBreakdownCard(),

            const SizedBox(height: AppTheme.spacingL),

            // Explanation Card
            _buildExplanationCard(),

            const SizedBox(height: AppTheme.spacingL),

            // Overcharge Card (if applicable)
            if (widget.result.overcharge > 0)
              _buildOverchargeCard(),

            const SizedBox(height: AppTheme.spacingL),

            // Save Button
            _buildSaveButton(),

            const SizedBox(height: AppTheme.spacingXL),

            // Done Button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.popUntil(context, (route) => route.settings.name == HomeScreen.routeName);
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryGreen,
                  side: BorderSide(color: AppTheme.primaryGreen, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                  ),
                ),
                child: Text('Done', style: AppTheme.titleMedium.copyWith(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(Color statusColor) {
    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        side: BorderSide(color: statusColor.withValues(alpha: 0.3), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingXL),
        child: Column(
          children: [
            Text(
              'Scale Factor (k)',
              style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: AppTheme.spacingS),
            Text(
              widget.result.k.toStringAsFixed(4),
              style: AppTheme.monospaceLarge.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppTheme.spacingM),
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.surfaceGrey,
                borderRadius: BorderRadius.circular(2),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: _getKPosition(widget.result.k),
                child: Container(
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spacingM),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildKLabel('0.95', AppTheme.dangerRed),
                _buildKLabel('1.00', AppTheme.primaryGreen),
                _buildKLabel('1.05', AppTheme.dangerRed),
              ],
            ),
            const SizedBox(height: AppTheme.spacingM),
            Text(
              _uiStatus == ui_banner.ScaleStatus.ok ? 'Perfect calibration' :
              _uiStatus == ui_banner.ScaleStatus.checkAgain ? 'Slightly off - acceptable' :
              'Significant deviation detected',
              style: AppTheme.bodyMedium.copyWith(color: statusColor, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  double _getKPosition(double k) {
    // Map k from 0.95-1.05 to 0-1
    return ((k - 0.95) / 0.10).clamp(0.0, 1.0);
  }

  Widget _buildKLabel(String label, Color color) {
    return Text(
      label,
      style: AppTheme.labelSmall.copyWith(color: color, fontWeight: FontWeight.w500),
    );
  }

  Widget _buildBreakdownCard() {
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
            Text('Breakdown', style: AppTheme.titleMedium),
            const SizedBox(height: AppTheme.spacingM),

            _buildBreakdownRow('Phone Weight (P)', '${widget.input.P.toStringAsFixed(1)} g'),
            _buildBreakdownRow('Scale Step (d)', '${widget.input.d.toInt()} g'),
            _buildBreakdownRow('Reading A (Phone)', '${widget.input.A.toStringAsFixed(1)} g'),
            _buildBreakdownRow('Reading G (Goods)', '${widget.input.G.toStringAsFixed(1)} g'),
            _buildBreakdownRow('Reading T (Both)', '${widget.input.T.toStringAsFixed(1)} g'),

            const Divider(height: AppTheme.spacingL),

            _buildBreakdownRow('Offset (b)', '${widget.result.b.toStringAsFixed(1)} g', isHighlight: true),
            _buildBreakdownRow('Factor (k)', widget.result.k.toStringAsFixed(4), isHighlight: true),

            if (widget.input.ratePerKg > 0) ...[
              const Divider(height: AppTheme.spacingL),
              _buildBreakdownRow('Goods Weight (W)', '${widget.result.W.toStringAsFixed(1)} g', isHighlight: true),
              _buildBreakdownRow('Rate', '₹${widget.input.ratePerKg.toStringAsFixed(0)}/kg'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacingS),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary)),
          Text(
            value,
            style: (isHighlight ? AppTheme.monospaceMedium : AppTheme.bodyMedium).copyWith(
              fontWeight: isHighlight ? FontWeight.w600 : FontWeight.w400,
              color: isHighlight ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplanationCard() {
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
            Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppTheme.primaryGreen, size: 24),
                const SizedBox(width: AppTheme.spacingS),
                Text('Explanation', style: AppTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppTheme.spacingM),
            Text(
              widget.result.explanation,
              style: AppTheme.bodyMedium.copyWith(height: 1.5),
            ),

            if (widget.result.requiresConfirmation) ...[
              const SizedBox(height: AppTheme.spacingM),
              Container(
                padding: const EdgeInsets.all(AppTheme.spacingM),
                decoration: BoxDecoration(
                  color: AppTheme.warningAmber.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  border: Border.all(color: AppTheme.warningAmber.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, color: AppTheme.warningAmber, size: 20),
                    const SizedBox(width: AppTheme.spacingM),
                    Expanded(
                      child: Text(
                        'This result requires confirmation. Please repeat the 3-step check to verify.',
                        style: AppTheme.bodyMedium.copyWith(color: AppTheme.warningAmberDark),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (widget.confirmedTwice) ...[
              const SizedBox(height: AppTheme.spacingM),
              Container(
                padding: const EdgeInsets.all(AppTheme.spacingM),
                decoration: BoxDecoration(
                  color: AppTheme.dangerRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  border: Border.all(color: AppTheme.dangerRed.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.verified_rounded, color: AppTheme.dangerRed, size: 20),
                    const SizedBox(width: AppTheme.spacingM),
                    Expanded(
                      child: Text(
                        'Confirmed by repeat test. The scale consistently shows incorrect readings.',
                        style: AppTheme.bodyMedium.copyWith(color: AppTheme.dangerRed),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOverchargeCard() {
    final overcharge = widget.result.overcharge;
    final goodsKg = widget.result.W / 1000;

    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        side: BorderSide(color: AppTheme.dangerRed.withValues(alpha: 0.3), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.currency_rupee_rounded, color: AppTheme.dangerRed, size: 24),
                const SizedBox(width: AppTheme.spacingS),
                Text('Estimated Overcharge', style: AppTheme.titleMedium.copyWith(color: AppTheme.dangerRed)),
              ],
            ),
            const SizedBox(height: AppTheme.spacingM),
            Text(
              '₹${overcharge.toStringAsFixed(2)}',
              style: AppTheme.monospaceLarge.copyWith(
                color: AppTheme.dangerRed,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppTheme.spacingS),
            Text(
              'Based on ${goodsKg.toStringAsFixed(3)} kg @ ₹${widget.input.ratePerKg.toStringAsFixed(0)}/kg',
              style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: AppTheme.spacingM),
            Container(
              padding: const EdgeInsets.all(AppTheme.spacingM),
              decoration: BoxDecoration(
                color: AppTheme.surfaceGrey,
                borderRadius: BorderRadius.circular(AppTheme.radiusM),
              ),
              child: Text(
                'This is the estimated extra amount you may have paid due to scale inaccuracy. '
                'Actual overcharge depends on the true weight of goods.',
                style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _isSaving ? null : _saveResult,
        icon: _isSaving
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.save_rounded, size: 24),
        label: Text(_isSaving ? 'Saving...' : 'Save to History', style: AppTheme.titleMedium.copyWith(fontWeight: FontWeight.w700)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryGreen,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusL),
          ),
        ),
      ),
    );
  }

  Future<void> _saveResult() async {
    setState(() => _isSaving = true);

    try {
      await _repository.insertCheck(
        ScaleCheck(
          phoneWeight: widget.input.P,
          stepSize: widget.input.d,
          readingA: widget.input.A,
          readingG: widget.input.G,
          readingT: widget.input.T,
          ratePerKg: widget.input.ratePerKg,
          factorK: widget.result.k,
          offsetB: widget.result.b,
          goodsWeight: widget.result.W,
          estimatedOvercharge: widget.result.overcharge,
          status: widget.result.status.name,
          confirmedTwice: widget.confirmedTwice,
          createdAt: DateTime.now(),
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Scale check saved to history'),
            backgroundColor: AppTheme.primaryGreen,
          ),
        );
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
}