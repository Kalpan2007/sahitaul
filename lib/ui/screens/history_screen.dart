// lib/ui/screens/history_screen.dart
// History screen with Bills and Scale Checks tabs

import 'package:flutter/material.dart';
import '../../data/bill_repository.dart';
import '../../data/scale_check_repository.dart';
import '../../core/scale_math.dart' as core_math show ScaleStatus;
import '../../utils/app_theme.dart';
import '../../ui/theme/app_colors.dart' show StatusColors;
import '../../ui/widgets/scale_status_banner.dart'
    as ui_banner show ScaleStatusChip, mapToUiStatus;

class HistoryScreen extends StatefulWidget {
  static const routeName = '/history';

  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  final BillRepository _billRepository = BillRepository();
  final ScaleCheckRepository _scaleCheckRepository = ScaleCheckRepository();

  late TabController _tabController;

  List<Bill> _bills = [];
  List<ScaleCheck> _checks = [];
  double _totalSpending = 0;

  bool _isLoadingBills = false;
  bool _isLoadingChecks = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAllData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    await Future.wait([
      _loadBills(),
      _loadChecks(),
      _loadTotalSpending(),
    ]);
  }

  Future<void> _loadBills() async {
    if (mounted) setState(() => _isLoadingBills = true);
    try {
      final bills = await _billRepository.getAllBills(limit: 100);
      if (mounted) {
        setState(() {
          _bills = bills;
          _isLoadingBills = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingBills = false);
    }
  }

  Future<void> _loadChecks() async {
    if (mounted) setState(() => _isLoadingChecks = true);
    try {
      final checks = await _scaleCheckRepository.getAllChecks(limit: 100);
      if (mounted) {
        setState(() {
          _checks = checks;
          _isLoadingChecks = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingChecks = false);
    }
  }

  Future<void> _loadTotalSpending() async {
    try {
      final total = await _billRepository.getTotalSpending();
      if (mounted) {
        setState(() => _totalSpending = total);
      }
    } catch (e) {
      // Ignore
    }
  }

  Future<void> _onRefresh() async {
    await _loadAllData();
  }

  Future<void> _deleteBill(Bill bill) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Bill', style: AppTheme.titleLarge),
        content: Text(
          'Delete "${bill.itemName}" (₹${bill.totalAmount.toStringAsFixed(2)})?',
          style: AppTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: AppTheme.labelLarge.copyWith(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Delete',
              style: AppTheme.labelLarge.copyWith(color: AppTheme.dangerRed),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _billRepository.deleteBill(bill.id!);
        await _loadBills();
        await _loadTotalSpending();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bill deleted'),
              backgroundColor: AppTheme.primaryGreen,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete: $e'),
              backgroundColor: AppTheme.dangerRed,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteCheck(ScaleCheck check) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Scale Check', style: AppTheme.titleLarge),
        content: Text(
          'Delete this scale check (${check.status.toUpperCase()})?',
          style: AppTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: AppTheme.labelLarge.copyWith(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Delete',
              style: AppTheme.labelLarge.copyWith(color: AppTheme.dangerRed),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _scaleCheckRepository.deleteCheck(check.id!);
        await _loadChecks();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Scale check deleted'),
              backgroundColor: AppTheme.primaryGreen,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete: $e'),
              backgroundColor: AppTheme.dangerRed,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      appBar: AppBar(
        title: Text(
          'History',
          style: AppTheme.titleLarge.copyWith(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: AppTheme.surfaceWhite,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.primaryGreen,
          indicatorWeight: 3,
          labelColor: AppTheme.primaryGreen,
          unselectedLabelColor: AppTheme.textSecondary,
          labelStyle: AppTheme.labelLarge.copyWith(fontWeight: FontWeight.w600),
          unselectedLabelStyle: AppTheme.labelLarge,
          tabs: const [
            Tab(text: 'Bills'),
            Tab(text: 'Scale Checks'),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildBillsTab(),
            _buildChecksTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildBillsTab() {
    if (_isLoadingBills && _bills.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryGreen),
      );
    }

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppTheme.primaryGreen,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.spacingL,
              AppTheme.spacingL,
              AppTheme.spacingL,
              AppTheme.spacingM,
            ),
            sliver: SliverToBoxAdapter(
              child: _buildSpendingSummaryCard(),
            ),
          ),
          if (_bills.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'No bills yet',
                subtitle: 'Tap "Check Bill" on Home to log your first bill',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.spacingL,
                0,
                AppTheme.spacingL,
                AppTheme.spacingL,
              ),
              sliver: SliverList.builder(
                itemCount: _bills.length,
                itemBuilder: (context, index) {
                  final bill = _bills[index];
                  return Dismissible(
                    key: ValueKey(bill.id ?? 'bill_$index'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      margin: const EdgeInsets.only(bottom: AppTheme.spacingS),
                      padding: const EdgeInsets.only(right: AppTheme.spacingL),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerRed,
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                      ),
                      child: const Icon(
                        Icons.delete_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    confirmDismiss: (_) async {
                      await _deleteBill(bill);
                      return false;
                    },
                    child: _buildBillCard(bill),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSpendingSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingL),
      decoration: BoxDecoration(
        color: AppTheme.primaryGreen,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryGreen.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Spending',
                  style: AppTheme.bodyMedium.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppTheme.spacingXS),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '₹${_totalSpending.toStringAsFixed(2)}',
                    style: AppTheme.monospaceMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.spacingM),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppTheme.radiusFull),
            ),
            child: Text(
              '${_bills.length} ${_bills.length == 1 ? 'bill' : 'bills'}',
              style: AppTheme.labelMedium.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecksTab() {
    if (_isLoadingChecks && _checks.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryGreen),
      );
    }

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppTheme.primaryGreen,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (_checks.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(
                icon: Icons.balance_rounded,
                title: 'No scale checks yet',
                subtitle: 'Tap "Check Scale" on Home to verify a scale',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(AppTheme.spacingL),
              sliver: SliverList.builder(
                itemCount: _checks.length,
                itemBuilder: (context, index) {
                  final check = _checks[index];
                  return Dismissible(
                    key: ValueKey(check.id ?? 'check_$index'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      margin: const EdgeInsets.only(bottom: AppTheme.spacingM),
                      padding: const EdgeInsets.only(right: AppTheme.spacingL),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerRed,
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                      ),
                      child: const Icon(
                        Icons.delete_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    confirmDismiss: (_) async {
                      await _deleteCheck(check);
                      return false;
                    },
                    child: _buildCheckCard(check),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.all(AppTheme.spacingXL),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(AppTheme.spacingL),
              decoration: BoxDecoration(
                color: AppTheme.surfaceWhite,
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Icon(icon, size: 40, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: AppTheme.spacingM),
            Text(
              title,
              style: AppTheme.titleMedium.copyWith(color: AppTheme.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppTheme.spacingXS),
            Text(
              subtitle,
              style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillCard(Bill bill) {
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
                  '${_formatDate(bill.createdAt)} · ${bill.weightGrams.toStringAsFixed(0)} g @ ₹${bill.ratePerKg.toStringAsFixed(0)}/kg',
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
              style: AppTheme.titleMedium.copyWith(
                fontFamily: 'monospace',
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

  Widget _buildCheckCard(ScaleCheck check) {
    final coreStatus = core_math.ScaleStatus.values.firstWhere(
      (s) => s.name == check.status,
      orElse: () => core_math.ScaleStatus.yellow,
    );
    final uiStatus = ui_banner.mapToUiStatus(coreStatus);
    final statusColor = StatusColors.getStatusColor(uiStatus);

    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingM),
      padding: const EdgeInsets.all(AppTheme.spacingM),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ui_banner.ScaleStatusChip(
                status: uiStatus,
                confirmedTwice: check.confirmedTwice,
                compact: true,
              ),
              const SizedBox(width: AppTheme.spacingM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatDate(check.createdAt),
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Phone: ${check.phoneWeight.toStringAsFixed(0)}g · Step: ${check.stepSize.toInt()}g',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondary,
                        fontFamily: 'monospace',
                      ),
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
                      '+₹${check.estimatedOvercharge.toStringAsFixed(2)}',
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
          const SizedBox(height: AppTheme.spacingM),
          Container(
            padding: const EdgeInsets.symmetric(
              vertical: AppTheme.spacingS,
              horizontal: AppTheme.spacingM,
            ),
            decoration: BoxDecoration(
              color: AppTheme.surfaceGrey,
              borderRadius: BorderRadius.circular(AppTheme.radiusS),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildCheckDetail('k', check.factorK.toStringAsFixed(4)),
                ),
                Expanded(
                  child: _buildCheckDetail(
                      'b', '${check.offsetB.toStringAsFixed(1)}g'),
                ),
                Expanded(
                  child: _buildCheckDetail(
                      'W', '${check.goodsWeight.toStringAsFixed(0)}g'),
                ),
              ],
            ),
          ),
          if (check.ratePerKg > 0) ...[
            const SizedBox(height: AppTheme.spacingS),
            Text(
              'Rate: ₹${check.ratePerKg.toStringAsFixed(0)}/kg',
              style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCheckDetail(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: AppTheme.labelSmall.copyWith(color: AppTheme.textSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTheme.monospaceSmall.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        if (difference.inMinutes == 0) {
          return 'Just now';
        }
        return '${difference.inMinutes}m ago';
      }
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}
