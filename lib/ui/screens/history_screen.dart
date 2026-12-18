import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/bill.dart';
import '../../data/models.dart';
import '../i18n.dart';
import '../theme.dart';
import '../map/map_widgets.dart' show MapS;
import '../map/my_map_checks.dart';
import 'home_screen.dart' show BillTile, CheckTile;

/// Two tabs: Bills (with total spent) and Scale checks (PRD §9).
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final hasMap = state.mapSync != null;
    return DefaultTabController(
      length: hasMap ? 3 : 2,
      child: Scaffold(
        appBar: AppBar(
          title: BiText(S.history),
          bottom: TabBar(
            tabs: [
              Tab(key: const Key('tab_bills'), text: S.bills.of(context)),
              Tab(
                key: const Key('tab_checks'),
                text: S.scaleChecks.of(context),
              ),
              if (hasMap)
                Tab(
                  key: const Key('tab_map_checks'),
                  text: MapS.myMapChecks.of(context),
                ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _BillsTab(key: ValueKey('b${state.historyVersion}')),
            _ChecksTab(key: ValueKey('c${state.historyVersion}')),
            if (hasMap) const MyMapChecksTab(),
          ],
        ),
      ),
    );
  }
}

class _BillsTab extends StatelessWidget {
  const _BillsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    final theme = Theme.of(context);
    return FutureBuilder(
      future: Future.wait([store.listBills(), store.totalSpent()]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final bills = snap.data![0] as List<BillRecord>;
        final total = snap.data![1] as double;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.marketYellow,
                borderRadius: BorderRadius.circular(AppSpace.radius),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: BiText(
                      S.totalSpent,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    formatRupees(total),
                    key: const Key('total_spent'),
                    style: theme.textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (bills.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: BiText(
                  S.nothingYet,
                  textAlign: TextAlign.center,
                  color: AppColors.inkMuted,
                ),
              ),
            for (final b in bills) ...[
              BillTile(bill: b),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

class _ChecksTab extends StatelessWidget {
  const _ChecksTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return FutureBuilder(
      future: store.listScaleChecks(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final checks = snap.data!;
        if (checks.isEmpty) {
          return Center(child: BiText(S.nothingYet, color: AppColors.inkMuted));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final c in checks) ...[
              CheckTile(check: c),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}
