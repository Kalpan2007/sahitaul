import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../map/map_models.dart';
import '../../map/map_sync.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'map_widgets.dart';

/// History → My map checks (PRD §9.7, §9.9): the user's own checks on the
/// server, each with delete, plus checks still waiting for internet.
class MyMapChecksTab extends StatefulWidget {
  const MyMapChecksTab({super.key});

  @override
  State<MyMapChecksTab> createState() => _MyMapChecksTabState();
}

class _MyMapChecksTabState extends State<MyMapChecksTab> {
  late Future<(List<PendingMapCheck>, List<MyMapCheck>?)> _future = _load();

  Future<(List<PendingMapCheck>, List<MyMapCheck>?)> _load() async {
    final state = AppScope.read(context);
    final pending = await state.store.listPendingMapChecks();
    List<MyMapCheck>? mine;
    try {
      mine = await state.mapSync!.repo.myChecks();
    } on MapOffline {
      mine = null;
    } on MapServerError {
      mine = null;
    }
    return (pending, mine);
  }

  void _reload() {
    final next = _load();
    setState(() {
      _future = next;
    });
  }

  Future<void> _delete(MyMapCheck c) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AppScope.read(context).mapSync!.repo.deleteMyCheck(c.id);
      _reload();
    } on MapOffline {
      messenger.showSnackBar(SnackBar(content: Text(MapS.needsInternet.en)));
    } on MapServerError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (pending, mine) = snap.data!;
        final stopped = pending.any((p) => p.tries >= MapSync.maxTries);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (pending.isNotEmpty) ...[
              BiText(MapS.waiting, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final p in pending)
                Card(
                  child: ListTile(
                    key: Key('pending_${p.id}'),
                    leading: const Icon(Icons.cloud_upload_outlined),
                    title: Text(p.draft.shopName),
                    subtitle: Text(formatMapDate(p.draft.checkedAt)),
                  ),
                ),
              if (stopped)
                TextButton.icon(
                  key: const Key('pending_retry'),
                  onPressed: () async {
                    await AppScope.read(context).mapSync!.retryStopped();
                    _reload();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(MapS.tryAgain.of(context)),
                ),
              const SizedBox(height: 16),
            ],
            if (mine == null)
              NoticeLine(text: MapS.needsInternet.en)
            else if (mine.isEmpty && pending.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: BiText(
                  S.nothingYet,
                  textAlign: TextAlign.center,
                  color: AppColors.inkMuted,
                ),
              )
            else
              for (final c in mine)
                Card(
                  child: ListTile(
                    key: Key('my_check_${c.id}'),
                    title: Text(c.shopName),
                    subtitle: Text(
                      '${c.status} · ${formatMapDate(c.checkedAt)}'
                      '${c.counted ? '' : ' · not counted'}',
                    ),
                    trailing: IconButton(
                      key: Key('delete_${c.id}'),
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => _delete(c),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
