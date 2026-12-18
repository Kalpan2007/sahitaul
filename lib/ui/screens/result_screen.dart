import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/bill.dart';
import '../../core/scale_check.dart';
import '../../data/models.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../../map/map_models.dart' show Shop;
import '../map/add_to_map.dart';
import '../map/map_widgets.dart' show MapS;
import 'check_scale_screen.dart';

/// Scale check result (PRD §4.5–4.8, §9): verdict first, then one plain
/// sentence, then details.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.verdict, this.mapShop});
  final FinalVerdict verdict;

  /// The shop picked on the Trust Map, if the check started there.
  final Shop? mapShop;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _saved = false;
  bool _saving = false;
  bool _mapBusy = false;
  AddToMapOutcome? _map;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      switch (widget.verdict.status) {
        case ScaleStatus.green:
          HapticFeedback.lightImpact();
        case ScaleStatus.yellow:
          HapticFeedback.mediumImpact();
        case ScaleStatus.red:
          HapticFeedback.heavyImpact();
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final state = AppScope.read(context);
    await state.addScaleCheck(
      ScaleCheckRecord.fromVerdict(widget.verdict, state.services.now()),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = true;
    });
  }

  Future<void> _addToMap() async {
    setState(() => _mapBusy = true);
    final r = await addCheckToMap(
      context,
      widget.verdict,
      shop: widget.mapShop,
    );
    if (!mounted) return;
    setState(() {
      _mapBusy = false;
      if (r != null) _map = r;
    });
  }

  void _testAgain() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CheckScaleScreen(
          stepGrams: widget.verdict.shown.input.step,
          mapShop: widget.mapShop,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = widget.verdict;
    final r = v.shown;
    final lines = ScaleCheckText.explain(r);

    final String sentence;
    if (v.confirmation == Confirmation.disagreed) {
      sentence = ScaleCheckText.disagreed;
    } else if (lines.isNotEmpty) {
      sentence = lines.first;
    } else {
      sentence = '';
    }
    final moreLines = v.confirmation == Confirmation.disagreed
        ? lines
        : lines.skip(1).toList();

    final String? tag = switch (v.confirmation) {
      Confirmation.notConfirmed => ScaleCheckText.notConfirmed,
      Confirmation.confirmed => 'Same result in 2 tests',
      _ => null,
    };

    final showNumbers = v.status != ScaleStatus.yellow;
    final over = showNumbers ? r.overchargeRupees : null;
    final weight = showNumbers ? r.estimatedRealWeight : null;

    return Scaffold(
      appBar: AppBar(
        title: BiText(S.checkScale),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded, size: 28),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            VerdictBanner(status: v.status, sentence: sentence, tag: tag),
            for (final line in moreLines) ...[
              const SizedBox(height: 10),
              Text(line, style: theme.textTheme.titleMedium),
            ],
            if (v.status == ScaleStatus.yellow) ...[
              const SizedBox(height: 10),
              Text(
                'Ask the shop to weigh again, or test once more.',
                style: theme.textTheme.bodyLarge,
              ),
            ],
            if (over != null && over > 0) ...[
              const SizedBox(height: 16),
              _MoneyCard(rupees: over, weight: weight),
            ],
            if (r.largeStepWarning) ...[
              const SizedBox(height: 16),
              const NoticeLine(text: ScaleCheckText.largeStep),
            ],
            if (AppScope.of(context).mapSync != null) ...[
              const SizedBox(height: 16),
              if (_map?.done != true)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('add_to_map'),
                    onPressed: _mapBusy ? null : _addToMap,
                    icon: const Icon(Icons.add_location_alt_rounded),
                    label: Text(
                      widget.mapShop == null
                          ? MapS.addToMap.of(context)
                          : '${MapS.addToMap.of(context)}: ${widget.mapShop!.name}',
                    ),
                  ),
                ),
              if (_map != null) ...[
                const SizedBox(height: 8),
                NoticeLine(
                  key: const Key('map_message'),
                  text: _map!.message,
                  color: _map!.ok
                      ? AppColors.verdictGreen
                      : AppColors.verdictYellow,
                ),
              ],
            ],
            const SizedBox(height: 20),
            BiText(S.details, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            _Details(result: r, showNumbers: showNumbers),
          ],
        ),
      ),
      bottomNavigationBar: BottomAction(
        above: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('test_again'),
              onPressed: _testAgain,
              icon: const Icon(Icons.replay_rounded),
              label: Text(S.testAgain.of(context)),
            ),
          ),
        ),
        child: _saved
            ? MainButton(
                key: const Key('result_done'),
                label: S.done,
                icon: Icons.check_rounded,
                onPressed: () => Navigator.of(context).pop(),
              )
            : MainButton(
                key: const Key('result_save'),
                label: S.save,
                icon: Icons.save_alt_rounded,
                onPressed: _saving ? null : _save,
              ),
      ),
    );
  }
}

class _MoneyCard extends StatelessWidget {
  const _MoneyCard({required this.rupees, this.weight});
  final double rupees;
  final double? weight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You may be charged extra', style: theme.textTheme.titleMedium),
          Text(
            formatRupees(rupees),
            key: const Key('overcharge'),
            style: bigNumberStyle.copyWith(color: AppColors.verdictRed),
          ),
          if (weight != null)
            Text(
              'The goods weigh about ${formatGrams(weight!)}.',
              style: theme.textTheme.bodyLarge,
            ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.result, required this.showNumbers});
  final ScaleCheckResult result;
  final bool showNumbers;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final i = r.input;
    final pct = r.percentOff!;
    final rows = <(String, String)>[
      ('Your phone (P)', formatGrams(i.phoneWeight)),
      ('Phone alone (A)', formatGrams(i.readingA)),
      ('Goods alone (G)', formatGrams(i.readingG)),
      ('Both together (T)', formatGrams(i.readingT)),
      ('Scale step', '${i.step.toStringAsFixed(0)} g'),
      ('Scale adds (k)', '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%'),
      ('Fixed error (b)', '${r.b! >= 0 ? '+' : ''}${formatGrams(r.b!)}'),
      if (showNumbers && r.estimatedRealWeight != null)
        ('Goods weigh', 'about ${formatGrams(r.estimatedRealWeight!)}'),
      if (showNumbers && r.overchargeRupees != null)
        ('Extra charged', formatRupees(r.overchargeRupees!)),
    ];
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                  Text(value, style: theme.textTheme.titleMedium),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
