import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/bill.dart';
import '../../core/scale_check.dart';
import '../../data/models.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'check_bill_screen.dart';
import 'check_scale_screen.dart';
import '../map/map_screen.dart';
import '../map/map_widgets.dart' show MapS;
import 'history_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final phone = state.profile!;

    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.scale_rounded, color: AppColors.deepGreen),
            const SizedBox(width: 8),
            Text(
              'SahiTaul',
              style: theme.textTheme.titleLarge?.copyWith(
                color: AppColors.deepGreen,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('open_history'),
            tooltip: S.history.en,
            icon: const Icon(Icons.history_rounded, size: 28),
            onPressed: () => open(const HistoryScreen()),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _PhoneBadge(
              grams: phone.weightGrams,
              note: phone.note,
              onEdit: () => open(const SetupScreen(editing: true)),
            ),
            const SizedBox(height: 16),
            _BigAction(
              key: const Key('home_check_bill'),
              title: S.checkBill,
              subtitle: S.checkBillHelp,
              icon: Icons.receipt_long_rounded,
              background: AppColors.ink,
              foreground: Colors.white,
              onTap: () => open(const CheckBillScreen()),
            ),
            const SizedBox(height: 12),
            _BigAction(
              key: const Key('home_check_scale'),
              title: S.checkScale,
              subtitle: S.checkScaleHelp,
              icon: Icons.balance_rounded,
              background: AppColors.card,
              foreground: AppColors.ink,
              outlined: true,
              onTap: () => open(const CheckScaleScreen()),
            ),
            if (state.mapSync != null) ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  key: const Key('home_trust_map'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  leading: const Icon(
                    Icons.map_rounded,
                    size: 34,
                    color: AppColors.deepGreen,
                  ),
                  title: BiText(
                    MapS.trustMap,
                    style: theme.textTheme.titleMedium,
                  ),
                  subtitle: Text(MapS.trustMapHelp.of(context)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => open(const MapScreen()),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: BiText(S.recent, style: theme.textTheme.titleMedium),
                ),
                TextButton(
                  onPressed: () => open(const HistoryScreen()),
                  child: Text(S.history.of(context)),
                ),
              ],
            ),
            _RecentList(version: state.historyVersion),
          ],
        ),
      ),
    );
  }
}

class _PhoneBadge extends StatelessWidget {
  const _PhoneBadge({required this.grams, this.note, required this.onEdit});
  final int grams;
  final String? note;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.marketYellow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        side: const BorderSide(color: AppColors.ink, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(
            children: [
              const Icon(Icons.phone_android_rounded, color: AppColors.ink),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Phone: $grams g',
                      key: const Key('phone_badge'),
                      style: theme.textTheme.titleMedium,
                    ),
                    if (note != null)
                      Text(
                        note!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Change phone weight',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigAction extends StatelessWidget {
  const _BigAction({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.outlined = false,
  });

  final Tr title;
  final Tr subtitle;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  /// 2 px ink border, for a light card on the cream ground.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpace.radius + 4),
        side: outlined
            ? const BorderSide(color: AppColors.ink, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpace.radius + 4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 16, 22),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: foreground.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, size: 34, color: foreground),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BiText(
                      title,
                      style: theme.textTheme.headlineSmall,
                      color: foreground,
                    ),
                    const SizedBox(height: 2),
                    BiText(
                      subtitle,
                      style: theme.textTheme.bodyMedium,
                      color: foreground.withValues(alpha: 0.85),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: foreground, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentList extends StatelessWidget {
  const _RecentList({required this.version});
  final int version;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return FutureBuilder(
      key: ValueKey(version),
      future: Future.wait([
        store.listBills(limit: 3),
        store.listScaleChecks(limit: 3),
      ]),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox(height: 48);
        final bills = snap.data![0] as List<BillRecord>;
        final checks = snap.data![1] as List<ScaleCheckRecord>;
        final items = <(DateTime, Widget)>[
          for (final b in bills) (b.createdAt, BillTile(bill: b)),
          for (final c in checks) (c.createdAt, CheckTile(check: c)),
        ]..sort((a, b) => b.$1.compareTo(a.$1));
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: BiText(S.nothingYet, color: AppColors.inkMuted),
          );
        }
        return Column(
          children: [
            for (final i in items.take(3)) ...[i.$2, const SizedBox(height: 8)],
          ],
        );
      },
    );
  }
}

/// One saved bill in a list.
class BillTile extends StatelessWidget {
  const BillTile({super.key, required this.bill});
  final BillRecord bill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          const Icon(Icons.receipt_long_rounded, color: AppColors.deepGreen),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bill.item == null || bill.item!.isEmpty
                      ? 'Bill'
                      : _capitalise(bill.item!),
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  '${formatKg(bill.weightGrams)} × ${formatRatePerKg(bill.ratePerKg)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formatRupees(bill.totalRupees),
            style: theme.textTheme.titleLarge,
          ),
        ],
      ),
    );
  }
}

/// One saved scale check in a list.
class CheckTile extends StatelessWidget {
  const CheckTile({super.key, required this.check});
  final ScaleCheckRecord check;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppColors.verdict(check.status);
    final word = ScaleCheckText.verdictWord(check.status);
    final notConfirmed = check.status == ScaleStatus.red && !check.confirmed;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(7),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notConfirmed ? '$word (not confirmed)' : word,
                  style: theme.textTheme.titleMedium?.copyWith(color: color),
                ),
                Text(
                  'Phone ${formatGrams(check.phoneWeight)} · '
                  'step ${check.stepGrams} g · ${_date(check.createdAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (check.overchargeRupees != null && check.overchargeRupees! > 0)
            Text(
              '+${formatRupees(check.overchargeRupees!)}',
              style: theme.textTheme.titleMedium,
            ),
        ],
      ),
    );
  }
}

String _capitalise(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _date(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${months[d.month - 1]}, $hh:$mm';
}
