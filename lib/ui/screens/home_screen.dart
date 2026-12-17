// lib/ui/screens/home_screen.dart
// Home screen with action cards and recent history

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../providers/scan_provider.dart';
import '../../data/bill_repository.dart';
import '../../data/scale_check_repository.dart';
import '../../data/bill_repository.dart' show Bill;
import '../../data/scale_check_repository.dart' show ScaleCheck;
import '../../core/scale_math.dart' show ScaleStatus;
import '../../utils/app_theme.dart';
import '../../ui/widgets/numeric_keypad.dart';
import 'check_bill_screen.dart';
import 'check_scale_screen.dart';
import 'history_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatefulWidget {
  static const routeName = '/home';

  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BillRepository _billRepository = BillRepository();
  final ScaleCheckRepository _scaleCheckRepository = ScaleCheckRepository();

  List<Bill> _recentBills = [];
  List<ScaleCheck> _recentChecks = [];
  double _totalSpending = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final bills = await _billRepository.getAllBills(limit: 3);
      final checks = await _scaleCheckRepository.getAllChecks(limit: 3);
      final total = await _billRepository.getTotalSpending();

      if (mounted) {
        setState(() {
          _recentBills = bills;
          _recentChecks = checks;
          _totalSpending = total;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _recalibrate() async {
    final provider = context.read<PhoneProfileProvider>();
    final result = await NumericKeypadBottomSheet.show(
      context,
      title: 'Recalibrate Phone Weight',
      initialValue: provider.phoneWeight.toStringAsFixed(1),
      allowDecimal: true,
      maxDecimalPlaces: 1,
      maxIntegerDigits: 3,
      label: 'Phone Weight',
      hint: 'Weight in grams',
      onNumberChanged: (value) {},
      onConfirm: (value) {},
    );

    if (result != null && mounted) {
      await provider.updatePhoneWeight(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Phone weight updated to ${result.toStringAsFixed(1)} g'),
            backgroundColor: AppTheme.primaryGreen,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = context.watch<PhoneProfileProvider>();

    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadData,
          color: AppTheme.primaryGreen,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppTheme.spacingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with phone weight badge
                _buildHeader(profileProvider),

                const SizedBox(height: AppTheme.spacingXL),

                // Action Cards
                _buildActionCards(),

                const SizedBox(height: AppTheme.spacingXL),

                // Total Spending
                _buildTotalSpending(),

                const SizedBox(height: AppTheme.spacingL),

                // Recent History
                _buildRecentSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(PhoneProfileProvider provider) {
    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppTheme.spacingM),
              decoration: BoxDecoration(
                color: AppTheme.primaryGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppTheme.radiusM),
              ),
              child: Icon(
                Icons.scale_rounded,
                size: 32,
                color: AppTheme.primaryGreen,
              ),
            ),
            const SizedBox(width: AppTheme.spacingM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Phone Weight',
                    style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        '${provider.phoneWeight.toStringAsFixed(1)} g',
                        style: AppTheme.headlineSmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (provider.deviceLabel != null) ...[
                        const SizedBox(width: AppTheme.spacingS),
                        Flexible(
                          child: Text(
                            provider.deviceLabel!,
                            style: AppTheme.bodyMedium.copyWith(
                              color: AppTheme.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: _recalibrate,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: Text('Recalibrate', style: AppTheme.labelMedium),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCards() {
    return Column(
      children: [
        // Check Bill Card
        _ActionCard(
          title: 'Check Bill',
          subtitle: 'Scan weight, speak rate, calculate total',
          icon: Icons.receipt_long_rounded,
          iconColor: AppTheme.primaryGreen,
          onTap: () => Navigator.pushNamed(context, CheckBillScreen.routeName),
        ),

        const SizedBox(height: AppTheme.spacingM),

        // Check Scale Card
        _ActionCard(
          title: 'Check Scale',
          subtitle: '3-step wizard to verify scale accuracy',
          icon: Icons.balance_rounded,
          iconColor: AppTheme.warningAmber,
          onTap: () => Navigator.pushNamed(context, CheckScaleScreen.routeName),
        ),
      ],
    );
  }

  Widget _buildTotalSpending() {
    return Card(
      elevation: 0,
      color: AppTheme.primaryGreen,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Spending',
                    style: AppTheme.bodyMedium.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingXS),
                  Text(
                    '₹${_totalSpending.toStringAsFixed(2)}',
                    style: AppTheme.monospaceMedium.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pushNamed(context, HistoryScreen.routeName),
              icon: const Icon(Icons.history_rounded, size: 20, color: Colors.white),
              label: Text('View All', style: AppTheme.labelLarge.copyWith(color: Colors.white)),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Recent Activity', style: AppTheme.titleMedium),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, HistoryScreen.routeName),
              child: Text('View All', style: AppTheme.labelMedium.copyWith(color: AppTheme.primaryGreen)),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spacingM),

        if (_isLoading)
          const Center(child: CircularProgressIndicator())
        else if (_recentBills.isEmpty && _recentChecks.isEmpty)
          _buildEmptyState()
        else
          Column(
            children: [
              if (_recentBills.isNotEmpty) ...[
                _buildSectionHeader('Recent Bills'),
                ..._recentBills.map((bill) => _buildBillTile(bill)).toList(),
                const SizedBox(height: AppTheme.spacingL),
              ],
              if (_recentChecks.isNotEmpty) ...[
                _buildSectionHeader('Recent Scale Checks'),
                ..._recentChecks.map((check) => _buildCheckTile(check)).toList(),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingXXL),
        child: Column(
          children: [
            Icon(
              Icons.inbox_rounded,
              size: 48,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(height: AppTheme.spacingM),
            Text(
              'No activity yet',
              style: AppTheme.titleMedium.copyWith(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: AppTheme.spacingS),
            Text(
              'Start by checking a bill or verifying a scale',
              style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacingS),
      child: Text(title, style: AppTheme.titleSmall),
    );
  }

  Widget _buildBillTile(Bill bill) {
    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      margin: const EdgeInsets.only(bottom: AppTheme.spacingS),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacingM,
          vertical: AppTheme.spacingS,
        ),
        leading: Container(
          padding: const EdgeInsets.all(AppTheme.spacingS),
          decoration: BoxDecoration(
            color: AppTheme.primaryGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppTheme.radiusS),
          ),
          child: Icon(Icons.shopping_basket_rounded, color: AppTheme.primaryGreen, size: 24),
        ),
        title: Text(bill.itemName, style: AppTheme.bodyLarge),
        subtitle: Text(
          '${bill.weightGrams.toStringAsFixed(0)} g @ ₹${bill.ratePerKg.toStringAsFixed(0)}/kg',
          style: AppTheme.bodySmall,
        ),
        trailing: Text(
          '₹${bill.totalAmount.toStringAsFixed(2)}',
          style: AppTheme.monospaceSmall.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildCheckTile(ScaleCheck check) {
    final status = ScaleStatus.values.firstWhere(
      (s) => s.name == check.status,
      orElse: () => ScaleStatus.yellow,
    );
    final statusColor = AppTheme.getStatusColor(status);

    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      margin: const EdgeInsets.only(bottom: AppTheme.spacingS),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacingM,
          vertical: AppTheme.spacingS,
        ),
        leading: Container(
          padding: const EdgeInsets.all(AppTheme.spacingS),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppTheme.radiusS),
          ),
          child: Icon(
            status == ScaleStatus.green
                ? Icons.check_circle_rounded
                : status == ScaleStatus.yellow
                    ? Icons.warning_amber_rounded
                    : Icons.error_rounded,
            color: statusColor,
            size: 24,
          ),
        ),
        title: Text(
          check.status.toUpperCase(),
          style: AppTheme.bodyLarge.copyWith(
            color: statusColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'k=${check.factorK.toStringAsFixed(3)}  b=${check.offsetB.toStringAsFixed(1)}g',
          style: AppTheme.bodySmall.copyWith(fontFamily: 'monospace'),
        ),
        trailing: check.estimatedOvercharge != null && check.estimatedOvercharge! > 0
            ? Text(
                '₹${check.estimatedOvercharge!.toStringAsFixed(2)} overcharge',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.dangerRed,
                  fontWeight: FontWeight.w500,
                ),
              )
            : null,
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        child: Container(
          height: 130,
          padding: const EdgeInsets.all(AppTheme.spacingL),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppTheme.spacingM),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                ),
                child: Icon(icon, size: 40, color: iconColor),
              ),
              const SizedBox(width: AppTheme.spacingL),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title, style: AppTheme.headlineSmall),
                    const SizedBox(height: AppTheme.spacingXS),
                    Text(subtitle, style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 28, color: AppTheme.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}