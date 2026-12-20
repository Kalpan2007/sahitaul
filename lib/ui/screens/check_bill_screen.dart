import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/bill.dart';
import '../../core/price_board.dart';
import '../../core/rate_parser.dart';
import '../../core/upi_bill.dart';
import '../../data/models.dart';
import '../camera/camera_reading.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';
import '../widgets/voice_sheet.dart';

/// Daily bill check: weight × price per kg (PRD §5, §9).
class CheckBillScreen extends StatefulWidget {
  const CheckBillScreen({super.key});

  @override
  State<CheckBillScreen> createState() => _CheckBillScreenState();
}

class _CheckBillScreenState extends State<CheckBillScreen> {
  final _item = TextEditingController();
  double? _weight;
  WeightSource _weightSource = WeightSource.keypad;
  double? _rate;
  bool _rateFromVoice = false;

  /// Set when the price came from voice, so the unit can be changed.
  double? _spokenPrice;
  double _unitGrams = 1000;
  bool _unitAssumed = false;
  bool _saving = false;

  @override
  void dispose() {
    _item.dispose();
    super.dispose();
  }

  String? _validateWeight(double v) {
    final e = computeBill(v, 1).error;
    return e == BillError.rateNotPositive ? null : e?.message;
  }

  Future<void> _typeWeight() async {
    final state = AppScope.read(context);
    final v = await showKeypad(
      context,
      title: S.weight,
      initial: _weight,
      weightUnits: true,
      initialUnit: state.displayUnit,
      validate: _validateWeight,
    );
    if (v != null) {
      setState(() {
        _weight = v;
        _weightSource = WeightSource.keypad;
      });
    }
  }

  Future<void> _readWeightWithCamera() async {
    final grams = await readWeightWithCamera(context);
    if (grams != null && mounted) {
      setState(() {
        _weight = grams;
        _weightSource = WeightSource.camera;
      });
    }
  }

  Future<void> _typeRate() async {
    final v = await showKeypad(
      context,
      title: S.pricePerKg,
      suffix: '₹/kg',
      initial: _rate,
      maxDecimals: 2,
      maxIntegerDigits: 5,
      validate: (v) => v <= 0 ? BillError.rateNotPositive.message : null,
    );
    if (v != null) {
      setState(() {
        _rate = v;
        _rateFromVoice = false;
        _spokenPrice = null;
        _unitAssumed = false;
      });
    }
  }

  static VoicePreview previewRate(String text) {
    final r = RateParser.parse(text);
    if (!r.isValid) return VoicePreview.error(r.error!.message);
    final item = r.item == null ? '' : '${r.item} · ';
    final perKg = formatRatePerKg(r.ratePerKg!);
    return VoicePreview.ok(
      r.unitAssumed ? '$item$perKg (per kg?)' : '$item$perKg',
    );
  }

  Future<void> _speakRate() async {
    final text = await showVoiceSheet(
      context,
      title: S.sayPrice,
      example: 'Tomato 40 rupees kilo',
      preview: previewRate,
    );
    if (!mounted) return;
    setState(() {}); // mic may now be hidden if voice turned out unavailable
    if (text == null) return;
    final r = RateParser.parse(text);
    if (!r.isValid) return;
    setState(() {
      _rate = r.ratePerKg;
      _rateFromVoice = true;
      _spokenPrice = r.price;
      _unitGrams = r.unitGrams ?? 1000;
      _unitAssumed = r.unitAssumed;
      if (r.item != null) _item.text = r.item!;
    });
  }

  void _setUnit(double grams) {
    final price = _spokenPrice;
    if (price == null) return;
    setState(() {
      _unitGrams = grams;
      _rate = price * 1000 / grams;
    });
  }

  Future<void> _save(BillResult bill) async {
    setState(() => _saving = true);
    final state = AppScope.read(context);
    final item = _item.text.trim();
    await state.addBill(
      BillRecord(
        item: item.isEmpty ? null : item.toLowerCase(),
        weightGrams: bill.weightGrams,
        ratePerKg: bill.ratePerKg,
        totalRupees: bill.totalRupees!,
        weightSource: _weightSource,
        createdAt: state.services.now(),
      ),
    );
    if (normalizePriceItem(item) != null &&
        state.mapSync != null &&
        state.services.trustMap != null) {
      // Best-effort community rate share; never blocks offline bill saving.
      _shareRateInBackground(state, item, bill.ratePerKg);
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Bill saved · ${formatRupees(bill.totalRupees!)}'),
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _shareRateInBackground(
    AppState state,
    String item,
    double ratePerKg,
  ) async {
    try {
      final fix = await state.services.trustMap!.location.current();
      await state.mapSync!.repo.submitPriceReport(
        item: item,
        ratePerKg: ratePerKg,
        lat: fix.lat,
        lng: fix.lng,
      );
    } catch (_) {
      // Offline or location unavailable: local bill is already saved.
    }
  }

  Future<void> _payViaUpi(BillResult bill) async {
    final total = bill.totalRupees!;
    if (total > maxUpiAmountRupees) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Amount exceeds UPI limit (₹1,00,000).')),
      );
      return;
    }
    final state = AppScope.read(context);
    final lastUpi = await state.store.getSetting('last_upi_id');
    if (!mounted) return;

    final payee = await showDialog<UpiPayee>(
      context: context,
      builder: (dialog) =>
          _UpiDialog(total: total, initialValue: lastUpi ?? ''),
    );
    if (payee == null || !mounted) return;

    await state.store.setSetting('last_upi_id', payee.pa);
    final item = _item.text.trim();
    final note = item.isEmpty
        ? 'SahiTaul ${formatKg(bill.weightGrams)}'
        : '$item ${formatKg(bill.weightGrams)}';
    final uri = buildUpiPayUri(
      pa: payee.pa,
      pn: payee.pn ?? 'Shop',
      amountRupees: total,
      tn: note,
    );
    if (uri == null) return;

    final launched = await state.services.shareAndPay.launchUpi(uri.toString());
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No UPI app found on this phone.')),
      );
    }
  }

  Future<void> _shareParchi(BillResult bill) async {
    final state = AppScope.read(context);
    final parchi = buildDigitalParchi(
      item: _item.text,
      weightGrams: bill.weightGrams,
      ratePerKg: bill.ratePerKg,
      totalRupees: bill.totalRupees!,
    );
    final shared = await state.services.shareAndPay.shareText(
      parchi,
      subject: 'SahiTaul Digital Parchi',
    );
    if (!shared && mounted) {
      await Clipboard.setData(ClipboardData(text: parchi));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Parchi copied to clipboard.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final voice = state.services.voice;
    final canSpeak = voice != null && voice.mayBeAvailable;
    final canUseCamera = state.services.digitReaderFactory != null;

    final w = _weight;
    final r = _rate;
    final bill = (w != null && r != null) ? computeBill(w, r) : null;

    return Scaffold(
      appBar: AppBar(title: BiText(S.checkBill)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            ValueTile(
              key: const Key('bill_weight'),
              label: S.weight,
              value: w == null ? null : formatGrams(w),
              source: w == null ? null : _sourceLabel(_weightSource),
              highlight: w == null,
              onTap: _typeWeight,
            ),
            if (canUseCamera) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('camera_button'),
                onPressed: _readWeightWithCamera,
                icon: const Icon(Icons.photo_camera_rounded),
                label: Text(S.useCamera.of(context)),
              ),
            ],
            const SizedBox(height: 12),
            ValueTile(
              key: const Key('bill_rate'),
              label: S.pricePerKg,
              value: r == null ? null : formatRatePerKg(r),
              source: r == null ? null : (_rateFromVoice ? 'Voice' : 'Typed'),
              highlight: w != null && r == null,
              onTap: _typeRate,
              trailing: canSpeak
                  ? IconButton.filled(
                      key: const Key('mic_rate'),
                      tooltip: S.sayPrice.en,
                      iconSize: 30,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.tomato,
                        minimumSize: const Size(56, 56),
                      ),
                      onPressed: _speakRate,
                      icon: const Icon(Icons.mic_rounded),
                    )
                  : null,
            ),
            if (_unitAssumed && _spokenPrice != null) ...[
              const SizedBox(height: 10),
              _UnitChooser(
                price: _spokenPrice!,
                unitGrams: _unitGrams,
                onChanged: _setUnit,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('bill_item'),
              controller: _item,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: S.item.of(context),
                hintText: 'Tomato',
                prefixIcon: const Icon(Icons.shopping_basket_rounded),
              ),
            ),
            const SizedBox(height: 20),
            _TotalCard(bill: bill),
            if (bill != null && bill.isValid) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('pay_upi'),
                      onPressed: () => _payViaUpi(bill),
                      icon: const Icon(Icons.currency_rupee_rounded),
                      label: const Text('Pay via UPI'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('share_parchi'),
                      onPressed: () => _shareParchi(bill),
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Share Parchi'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: BottomAction(
        child: MainButton(
          key: const Key('save_bill'),
          label: S.saveBill,
          icon: Icons.check_rounded,
          onPressed: bill != null && bill.isValid && !_saving
              ? () => _save(bill)
              : null,
        ),
      ),
    );
  }

  String _sourceLabel(WeightSource s) => switch (s) {
    WeightSource.camera => 'Camera',
    WeightSource.voice => 'Voice',
    WeightSource.keypad => 'Typed',
  };
}

/// "Per kg?" — shown when no unit was heard (PRD §5.2 rule 3).
class _UnitChooser extends StatelessWidget {
  const _UnitChooser({
    required this.price,
    required this.unitGrams,
    required this.onChanged,
  });

  final double price;
  final double unitGrams;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = formatRupees(price).replaceAll('.00', '');
    return Container(
      key: const Key('per_kg_prompt'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E6),
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        border: Border.all(color: AppColors.marketYellow, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Per kg?', style: theme.textTheme.titleMedium),
          Text(
            'We heard $p but no unit. Choose what $p is for:',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (grams, label) in [
                (1000.0, '1 kg'),
                (500.0, '½ kg'),
                (250.0, 'Pav (250 g)'),
                (100.0, '100 g'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: unitGrams == grams,
                  onSelected: (_) => onChanged(grams),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UpiDialog extends StatefulWidget {
  const _UpiDialog({required this.total, required this.initialValue});

  final double total;
  final String initialValue;

  @override
  State<_UpiDialog> createState() => _UpiDialogState();
}

class _UpiDialogState extends State<_UpiDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('upi_dialog'),
      title: const Text('Pay via UPI'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Amount: ${formatRupees(widget.total)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('upi_id_field'),
            controller: _controller,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Shop UPI ID or QR link',
              hintText: 'shop@okaxis',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('upi_launch'),
          onPressed: () {
            final parsed = extractUpiPayee(_controller.text);
            if (parsed == null) {
              setState(() {
                _error = 'Enter a valid UPI ID (e.g. name@bank).';
              });
              return;
            }
            Navigator.of(context).pop(parsed);
          },
          child: const Text('Open UPI App'),
        ),
      ],
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.bill});
  final BillResult? bill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = bill;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(AppSpace.radius + 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BiText(
            S.total,
            style: theme.textTheme.titleMedium,
            color: Colors.white70,
          ),
          const SizedBox(height: 4),
          if (b == null)
            Text(
              'Enter weight and price',
              style: theme.textTheme.titleLarge?.copyWith(color: Colors.white),
            )
          else if (!b.isValid)
            Text(
              b.error!.message,
              style: theme.textTheme.titleLarge?.copyWith(
                color: AppColors.marketYellow,
              ),
            )
          else ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatRupees(b.totalRupees!),
                key: const Key('bill_total'),
                style: bigNumberStyle.copyWith(
                  color: AppColors.marketYellow,
                  fontSize: 56,
                ),
              ),
            ),
            Text(
              b.workingLine,
              key: const Key('bill_line'),
              style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }
}
