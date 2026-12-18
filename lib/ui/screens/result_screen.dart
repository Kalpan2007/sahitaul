// lib/ui/screens/result_screen.dart
// Result screen showing scale check outcome with explanation

import 'package:flutter/material.dart';
import '../../data/scale_check_repository.dart';
import '../../core/scale_math.dart' show ScaleCheckResult, ScaleCheckInput;
import '../../utils/app_theme.dart';
import '../../ui/theme/app_colors.dart' show StatusColors;
import '../../ui/widgets/scale_status_banner.dart' as ui_banner
    show ScaleStatus, ScaleStatusBanner, mapToUiStatus;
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

    _uiStatus = uiStatus;

    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      appBar: AppBar(
        title: Text(
          'Scale Check Result',
          style: AppTheme.titleLarge.copyWith(color: Colors.white),
        ),
        backgroundColor: statusColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Status Banner
              ui_banner.ScaleStatusBanner(
                status: _uiStatus,
                confirmedTwice: widget.confirmedTwice,
                showIcon: true,
                compact: false,
              ),

              const SizedBox(height: 16),

              // Main Result Card
              _buildResultCard(statusColor),

              const SizedBox(height: 16),

              // Breakdown Card
              _buildBreakdownCard(),

              const SizedBox(height: 16),

              // Explanation Card
              _buildExplanationCard(),

              // Overcharge Card (if applicable)
              if (widget.result.overcharge > 0) ...[
                const SizedBox(height: 16),
                _buildOverchargeCard(),
              ],

              const SizedBox(height: 20),

              // Save Button
              _buildSaveButton(),

              const SizedBox(height: 12),

              // Done Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.popUntil(
                      context,
                      (route) => route.settings.name == HomeScreen.routeName,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryGreen,
                    side: BorderSide(color: AppTheme.primaryGreen, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Done',
                    style: AppTheme.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard(Color statusColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Text(
            'Scale Factor (k)',
            style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.result.k.toStringAsFixed(4),
              style: AppTheme.monospaceLarge.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 6,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.surfaceGrey,
              borderRadius: BorderRadius.circular(3),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: _getKPosition(widget.result.k),
              child: Container(
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: _buildKLabel('0.95', AppTheme.dangerRed)),
              Flexible(child: _buildKLabel('1.00', AppTheme.primaryGreen)),
              Flexible(child: _buildKLabel('1.05', AppTheme.dangerRed)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _uiStatus == ui_banner.ScaleStatus.ok
                ? 'Scale looks accurate'
                : _uiStatus == ui_banner.ScaleStatus.checkAgain
                    ? 'Slightly off — check again recommended'
                    : 'Scale looks wrong — significant deviation',
            style: AppTheme.bodyMedium.copyWith(
              color: statusColor,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  double _getKPosition(double k) {
    return ((k - 0.95) / 0.10).clamp(0.0, 1.0);
  }

  Widget _buildKLabel(String label, Color color) {
    return Text(
      label,
      style: AppTheme.labelSmall.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildBreakdownCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Breakdown', style: AppTheme.titleMedium),
          const SizedBox(height: 14),
          _buildBreakdownRow(
            'Phone Weight (P)',
            '${widget.input.P.toStringAsFixed(1)} g',
          ),
          _buildBreakdownRow('Scale Step (d)', '${widget.input.d.toInt()} g'),
          _buildBreakdownRow(
            'Reading A (Phone)',
            '${widget.input.A.toStringAsFixed(1)} g',
          ),
          _buildBreakdownRow(
            'Reading G (Goods)',
            '${widget.input.G.toStringAsFixed(1)} g',
          ),
          _buildBreakdownRow(
            'Reading T (Both)',
            '${widget.input.T.toStringAsFixed(1)} g',
          ),
          const Divider(height: 20),
          _buildBreakdownRow(
            'Offset (b)',
            '${widget.result.b.toStringAsFixed(1)} g',
            isHighlight: true,
          ),
          _buildBreakdownRow(
            'Factor (k)',
            widget.result.k.toStringAsFixed(4),
            isHighlight: true,
          ),
          if (widget.input.ratePerKg > 0) ...[
            const Divider(height: 20),
            _buildBreakdownRow(
              'Goods Weight (W)',
              '${widget.result.W.toStringAsFixed(1)} g',
              isHighlight: true,
            ),
            _buildBreakdownRow(
              'Rate',
              '₹${widget.input.ratePerKg.toStringAsFixed(0)}/kg',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(
    String label,
    String value, {
    bool isHighlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: (isHighlight
                      ? AppTheme.monospaceSmall
                      : AppTheme.bodyMedium)
                  .copyWith(
                fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
                color:
                    isHighlight ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplanationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: AppTheme.primaryGreen,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Explanation', style: AppTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.result.explanation,
            style: AppTheme.bodyMedium.copyWith(height: 1.5),
          ),
          if (widget.result.requiresConfirmation) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.warningAmber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.warningAmber.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: AppTheme.warningAmber,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'This result requires confirmation. Please repeat the 3-step check to verify.',
                      style: AppTheme.bodyMedium.copyWith(
                        color: AppTheme.warningAmberDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (widget.confirmedTwice) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.dangerRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.dangerRed.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_rounded,
                    color: AppTheme.dangerRed,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Confirmed by repeat test. Scale looks wrong across both checks.',
                      style: AppTheme.bodyMedium.copyWith(
                        color: AppTheme.dangerRed,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOverchargeCard() {
    final overcharge = widget.result.overcharge;
    final goodsKg = widget.result.W / 1000;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.dangerRed.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.currency_rupee_rounded,
                color: AppTheme.dangerRed,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Estimated Overcharge',
                  style: AppTheme.titleMedium.copyWith(
                    color: AppTheme.dangerRed,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '₹${overcharge.toStringAsFixed(2)}',
              style: AppTheme.monospaceLarge.copyWith(
                color: AppTheme.dangerRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Based on ${goodsKg.toStringAsFixed(3)} kg @ ₹${widget.input.ratePerKg.toStringAsFixed(0)}/kg',
            style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'This is the estimated extra amount you may have paid due to scale inaccuracy. '
              'Actual overcharge depends on the true weight of goods.',
              style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isSaving ? null : _saveResult,
        icon: _isSaving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.save_rounded, size: 22),
        label: Text(
          _isSaving ? 'Saving...' : 'Save to History',
          style: AppTheme.titleMedium.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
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
            content: const Text('Scale check saved to history'),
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
