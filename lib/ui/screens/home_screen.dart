// lib/ui/screens/home_screen.dart
// Home screen with action cards and recent history

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../data/bill_repository.dart';
import '../../data/scale_check_repository.dart';
import '../../core/scale_math.dart' show ScaleStatus;
import '../../utils/app_theme.dart';
import '../../ui/widgets/numeric_keypad.dart';
import 'check_bill_screen.dart';
import 'check_scale_screen.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  static const routeName = '/home';

  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BillRepository _billRepository = BillRepository();
  final ScaleCheckRepository _scaleCheckRepository = ScaleCheckRepository();

  List<_RecentActivityItem> _recentItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }
    try {
      final bills = await _billRepository.getAllBills(limit: 3);
      final checks = await _scaleCheckRepository.getAllChecks(limit: 3);

      final merged = <_RecentActivityItem>[
        ...bills.map((b) => _RecentActivityItem.bill(b)),
        ...checks.map((c) => _RecentActivityItem.check(c)),
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      if (mounted) {
        setState(() {
          _recentItems = merged.take(3).toList();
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
            content: Text(
              'Phone weight updated to ${_formatWeight(result)}',
            ),
            backgroundColor: AppTheme.primaryGreen,
          ),
        );
      }
    }
  }

  String _formatWeight(double grams) {
    if (grams % 1 == 0) {
      return '${grams.toStringAsFixed(0)} g';
    }
    return '${grams.toStringAsFixed(1)} g';
  }

  Future<void> _openRoute(String routeName) async {
    await Navigator.pushNamed(context, routeName);
    if (mounted) {
      _loadData();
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
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spacingL,
              vertical: AppTheme.spacingL,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Clean FinTech Header
                _buildHeader(profileProvider),

                const SizedBox(height: AppTheme.spacingXL),

                // Two bold, spacious, high-contrast action cards
                _ActionCard(
                  title: 'Check Bill',
                  subtitle: 'Scan weight, speak rate, calculate total',
                  icon: Icons.receipt_long_rounded,
                  accentColor: AppTheme.primaryGreen,
                  onTap: () => _openRoute(CheckBillScreen.routeName),
                ),

                const SizedBox(height: AppTheme.spacingM),

                _ActionCard(
                  title: 'Check Scale',
                  subtitle: '3-step wizard to verify scale accuracy',
                  icon: Icons.balance_rounded,
                  accentColor: AppTheme.warningAmberDark,
                  onTap: () => _openRoute(CheckScaleScreen.routeName),
                ),

                const SizedBox(height: AppTheme.spacingXL),

                // Recent Activity (max 3 items) + View All
                _buildRecentSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(PhoneProfileProvider provider) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppTheme.spacingM,
      runSpacing: AppTheme.spacingS,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'SahiTaul · सही तौल',
              style: AppTheme.headlineSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (provider.deviceLabel != null &&
                provider.deviceLabel!.trim().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                provider.deviceLabel!,
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
        Material(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
          child: InkWell(
            onTap: _recalibrate,
            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                border: Border.all(
                  color: AppTheme.primaryGreen.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.smartphone_rounded,
                    size: 16,
                    color: AppTheme.primaryGreen,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Phone: ${_formatWeight(provider.phoneWeight)}',
                      style: AppTheme.labelLarge.copyWith(
                        color: AppTheme.primaryGreenDark,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.edit_rounded,
                    size: 14,
                    color: AppTheme.primaryGreen,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Recent Activity',
                style: AppTheme.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => _openRoute(HistoryScreen.routeName),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryGreen,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spacingS,
                  vertical: AppTheme.spacingXS,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View All',
                    style: AppTheme.labelLarge.copyWith(
                      color: AppTheme.primaryGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: AppTheme.primaryGreen,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spacingM),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppTheme.spacingXL),
            child: Center(
              child: CircularProgressIndicator(color: AppTheme.primaryGreen),
            ),
          )
        else if (_recentItems.isEmpty)
          _buildEmptyState()
        else
          Column(
            children: _recentItems.map((item) {
              if (item.bill != null) {
                return _buildBillTile(item.bill!);
              }
              return _buildCheckTile(item.check!);
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingXL),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppTheme.spacingM),
            decoration: BoxDecoration(
              color: AppTheme.surfaceGrey,
              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
            ),
            child: const Icon(
              Icons.inbox_rounded,
              size: 36,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: AppTheme.spacingM),
          Text(
            'No activity yet',
            style: AppTheme.titleSmall.copyWith(color: AppTheme.textPrimary),
          ),
          const SizedBox(height: AppTheme.spacingXS),
          Text(
            'Start by checking a bill or verifying a scale',
            style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBillTile(Bill bill) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingS),
      padding: const EdgeInsets.all(AppTheme.spacingM),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primaryGreen.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusS),
            ),
            child: const Icon(
              Icons.shopping_basket_rounded,
              color: AppTheme.primaryGreen,
              size: 22,
            ),
          ),
          const SizedBox(width: AppTheme.spacingM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bill.itemName,
                  style: AppTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${bill.weightGrams.toStringAsFixed(0)} g @ ₹${bill.ratePerKg.toStringAsFixed(0)}/kg',
                  style: AppTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.spacingS),
          Flexible(
            flex: 0,
            child: Text(
              '₹${bill.totalAmount.toStringAsFixed(2)}',
              style: AppTheme.monospaceSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckTile(ScaleCheck check) {
    final status = ScaleStatus.values.firstWhere(
      (s) => s.name == check.status,
      orElse: () => ScaleStatus.yellow,
    );
    final statusColor = AppTheme.getStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingS),
      padding: const EdgeInsets.all(AppTheme.spacingM),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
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
              size: 22,
            ),
          ),
          const SizedBox(width: AppTheme.spacingM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scale: ${check.status.toUpperCase()}',
                  style: AppTheme.titleSmall.copyWith(color: statusColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'k=${check.factorK.toStringAsFixed(3)} · b=${check.offsetB.toStringAsFixed(1)}g',
                  style: AppTheme.bodySmall.copyWith(fontFamily: 'monospace'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (check.estimatedOvercharge > 0) ...[
            const SizedBox(width: AppTheme.spacingS),
            Flexible(
              flex: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spacingS,
                  vertical: AppTheme.spacingXS,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.dangerRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusS),
                ),
                child: Text(
                  '+₹${check.estimatedOvercharge.toStringAsFixed(0)}',
                  style: AppTheme.labelMedium.copyWith(
                    color: AppTheme.dangerRed,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentActivityItem {
  final Bill? bill;
  final ScaleCheck? check;
  final DateTime createdAt;

  _RecentActivityItem.bill(Bill this.bill)
      : check = null,
        createdAt = bill.createdAt;

  _RecentActivityItem.check(ScaleCheck this.check)
      : bill = null,
        createdAt = check.createdAt;
}

class _ActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceWhite,
      borderRadius: BorderRadius.circular(AppTheme.radiusL),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        child: Container(
          constraints: const BoxConstraints(minHeight: 108),
          padding: const EdgeInsets.all(AppTheme.spacingL),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusL),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.25),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                ),
                child: Icon(icon, size: 32, color: accentColor),
              ),
              const SizedBox(width: AppTheme.spacingM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: AppTheme.headlineSmall.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppTheme.bodyMedium.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTheme.spacingS),
              Icon(
                Icons.arrow_forward_rounded,
                size: 22,
                color: accentColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
