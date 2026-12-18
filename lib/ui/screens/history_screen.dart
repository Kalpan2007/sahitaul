// lib/ui/screens/history_screen.dart
// History screen with Bills and Scale Checks tabs

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../data/bill_repository.dart';
import '../../data/scale_check_repository.dart';
import '../../core/scale_math.dart' as core_math show ScaleStatus, ScaleCheckInput, ScaleCheckResult, ScaleMath;
import '../../utils/app_theme.dart';
import '../../ui/theme/app_colors.dart' show StatusColors;
import '../../ui/widgets/scale_status_banner.dart' as ui_banner show ScaleStatus, ScaleStatusChip, mapToUiStatus;


class HistoryScreen extends StatefulWidget {
  static const routeName = '/history';

  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> with SingleTickerProviderStateMixin {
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
    setState(() => _isLoadingBills = true);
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
    setState(() => _isLoadingChecks = true);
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
        content: Text('Delete "${bill.itemName}" (₹${bill.totalAmount.toStringAsFixed(2)})?', style: AppTheme.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: AppTheme.labelLarge.copyWith(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: AppTheme.labelLarge.copyWith(color: AppTheme.dangerRed)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _billRepository.deleteBill(bill.id!);
        if (mounted) {
          await _loadBills();
          await _loadTotalSpending();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Bill deleted'), backgroundColor: AppTheme.primaryGreen),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete: $e'), backgroundColor: AppTheme.dangerRed),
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
        content: Text('Delete this scale check (${check.status.toUpperCase()})?', style: AppTheme.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: AppTheme.labelLarge.copyWith(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: AppTheme.labelLarge.copyWith(color: AppTheme.dangerRed)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _scaleCheckRepository.deleteCheck(check.id!);
        if (mounted) {
          await _loadChecks();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Scale check deleted'), backgroundColor: AppTheme.primaryGreen),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete: $e'), backgroundColor: AppTheme.dangerRed),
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
        title: Text('History', style: AppTheme.titleLarge.copyWith(color: Colors.white)),
        backgroundColor: AppTheme.primaryGreen,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: AppTheme.labelLarge,
          unselectedLabelStyle: AppTheme.labelLarge,
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long_rounded), text: 'Bills'),
            Tab(icon: Icon(Icons.balance_rounded), text: 'Scale Checks'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Total spending banner (only on Bills tab)
          AnimatedBuilder(
            animation: _tabController,
            builder: (context, child) {
              if (_tabController.index == 0) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppTheme.spacingL),
                  color: AppTheme.primaryGreen,
                  child: Column(
                    children: [
                      Text('Total Spending', style: AppTheme.bodyMedium.copyWith(color: Colors.white70)),
                      const SizedBox(height: AppTheme.spacingXS),
                      Text(
                        '₹${_totalSpending.toStringAsFixed(2)}',
                        style: AppTheme.monospaceLarge.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),

          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildBillsTab(),
                _buildChecksTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBillsTab() {
    if (_isLoadingBills && _bills.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.primaryGreen));
    }

    if (_bills.isEmpty) {
      return RefreshIndicator(
        onRefresh: _onRefresh,
        color: AppTheme.primaryGreen,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.receipt_long_rounded, size: 64, color: AppTheme.textSecondary),
                    const SizedBox(height: AppTheme.spacingM),
                    Text('No bills yet', style: AppTheme.titleMedium.copyWith(color: AppTheme.textSecondary)),
                    const SizedBox(height: AppTheme.spacingS),
                    Text('Tap "Check Bill" on home to add your first bill', style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary), textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppTheme.primaryGreen,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppTheme.spacingL),
        itemCount: _bills.length,
        itemBuilder: (context, index) {
          final bill = _bills[index];
          return Dismissible(
            key: ValueKey(bill.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: AppTheme.spacingL),
              decoration: BoxDecoration(
                color: AppTheme.dangerRed,
                borderRadius: BorderRadius.circular(AppTheme.radiusM),
              ),
              child: const Icon(Icons.delete_rounded, color: Colors.white, size: 28),
            ),
            confirmDismiss: (direction) async {
              await _deleteBill(bill);
              return false; // We handle removal in _deleteBill
            },
            child: _buildBillCard(bill),
          );
        },
      ),
    );
  }

  Widget _buildChecksTab() {
    if (_isLoadingChecks && _checks.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.primaryGreen));
    }

    if (_checks.isEmpty) {
      return RefreshIndicator(
        onRefresh: _onRefresh,
        color: AppTheme.primaryGreen,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.balance_rounded, size: 64, color: AppTheme.textSecondary),
                    const SizedBox(height: AppTheme.spacingM),
                    Text('No scale checks yet', style: AppTheme.titleMedium.copyWith(color: AppTheme.textSecondary)),
                    const SizedBox(height: AppTheme.spacingS),
                    Text('Tap "Check Scale" on home to verify a scale', style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary), textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppTheme.primaryGreen,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppTheme.spacingL),
        itemCount: _checks.length,
        itemBuilder: (context, index) {
          final check = _checks[index];
          return Dismissible(
            key: ValueKey(check.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: AppTheme.spacingL),
              decoration: BoxDecoration(
                color: AppTheme.dangerRed,
                borderRadius: BorderRadius.circular(AppTheme.radiusM),
              ),
              child: const Icon(Icons.delete_rounded, color: Colors.white, size: 28),
            ),
            confirmDismiss: (direction) async {
              await _deleteCheck(check);
              return false;
            },
            child: _buildCheckCard(check),
          );
        },
      ),
    );
  }

  Widget _buildBillCard(Bill bill) {
    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      margin: const EdgeInsets.only(bottom: AppTheme.spacingM),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingS),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppTheme.radiusS),
                  ),
                  child: Icon(Icons.shopping_basket_rounded, color: AppTheme.primaryGreen, size: 24),
                ),
                const SizedBox(width: AppTheme.spacingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bill.itemName, style: AppTheme.titleMedium),
                      Text(
                        '${_formatDate(bill.createdAt)}  •  ${bill.weightGrams.toStringAsFixed(0)} g @ ₹${bill.ratePerKg.toStringAsFixed(0)}/kg',
                        style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                Text(
                  '₹${bill.totalAmount.toStringAsFixed(2)}',
                  style: AppTheme.monospaceLarge.copyWith(fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
              ],
            ),
          ],
        ),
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

    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      margin: const EdgeInsets.only(bottom: AppTheme.spacingM),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        side: BorderSide(color: statusColor.withValues(alpha: 0.3), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingM),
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
                        style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary),
                      ),
                      Text(
                        'Phone: ${check.phoneWeight.toStringAsFixed(0)}g  •  Step: ${check.stepSize.toInt()}g',
                        style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary, fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
                if (check.estimatedOvercharge != null && check.estimatedOvercharge! > 0)
                  Text(
                    '₹${check.estimatedOvercharge!.toStringAsFixed(2)} overcharge',
                    style: AppTheme.bodyMedium.copyWith(color: AppTheme.dangerRed, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingM),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildCheckDetail('k', check.factorK.toStringAsFixed(4)),
                _buildCheckDetail('b', '${check.offsetB.toStringAsFixed(1)}g'),
                _buildCheckDetail('W', '${check.goodsWeight.toStringAsFixed(0)}g'),
              ],
            ),
            if (check.ratePerKg > 0) ...[
              const SizedBox(height: AppTheme.spacingM),
              Divider(color: AppTheme.borderColor),
              const SizedBox(height: AppTheme.spacingM),
              Text('Rate: ₹${check.ratePerKg.toStringAsFixed(0)}/kg', style: AppTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCheckDetail(String label, String value) {
    return Column(
      children: [
        Text(label, style: AppTheme.labelSmall.copyWith(color: AppTheme.textSecondary)),
        const SizedBox(height: 2),
        Text(value, style: AppTheme.monospaceSmall.copyWith(fontWeight: FontWeight.w600)),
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