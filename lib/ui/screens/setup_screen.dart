import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/scale_check.dart';
import '../../data/models.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';

/// First launch and "edit phone weight" (PRD §5.3, §9).
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.editing = false});

  /// True when opened from Home to change the phone weight.
  final bool editing;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _note = TextEditingController();
  int? _weight;
  AppLanguage _language = AppLanguage.both;
  bool _saving = false;
  bool _loadedFromState = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadedFromState) return;
    _loadedFromState = true;
    final state = AppScope.read(context);
    _weight = state.profile?.weightGrams;
    _note.text = state.profile?.note ?? '';
    _language = state.language;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  static String? validatePhoneWeight(double v) {
    if (v != v.roundToDouble()) return 'Use whole grams, like 210.';
    if (v < minPhoneWeight || v > maxPhoneWeight) {
      return 'Phone weight must be between 100 g and 400 g.';
    }
    return null;
  }

  Future<void> _typeWeight() async {
    final v = await showKeypad(
      context,
      title: S.phoneWeight,
      helper: S.phoneWeightHelp,
      suffix: 'g',
      initial: _weight?.toDouble(),
      allowDecimal: false,
      maxIntegerDigits: 3,
      validate: validatePhoneWeight,
    );
    if (v != null) setState(() => _weight = v.round());
  }

  Future<void> _save() async {
    final w = _weight;
    if (w == null) return;
    setState(() => _saving = true);
    final note = _note.text.trim();
    await AppScope.read(context).savePhone(
      weightGrams: w,
      note: note.isEmpty ? null : note,
      language: _language,
    );
    if (!mounted) return;
    if (widget.editing) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: widget.editing ? AppBar(title: BiText(S.phoneWeight)) : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            if (!widget.editing) ...[
              const SizedBox(height: 8),
              const _Logo(),
              const SizedBox(height: 12),
              Text(
                'SahiTaul',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: AppColors.deepGreen,
                ),
              ),
              Text(
                'सही तौल',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: AppColors.deepGreenLight,
                ),
              ),
              const SizedBox(height: 4),
              BiText(
                S.tagline,
                style: theme.textTheme.bodyLarge,
                color: AppColors.inkMuted,
              ),
              const SizedBox(height: 24),
            ],
            BiText(S.phoneWeight, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            BiText(
              S.phoneWeightHelp,
              style: theme.textTheme.bodyMedium,
              color: AppColors.inkMuted,
            ),
            const SizedBox(height: 12),
            ValueTile(
              key: const Key('phone_weight_tile'),
              label: S.phoneWeight,
              value: _weight == null ? null : '$_weight g',
              highlight: _weight == null,
              onTap: _typeWeight,
            ),
            const SizedBox(height: 12),
            NoticeLine(
              text: S.coverReminder.en,
              icon: Icons.phone_android_rounded,
              color: AppColors.deepGreen,
            ),
            const SizedBox(height: 20),
            TextField(
              key: const Key('phone_note'),
              controller: _note,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: S.note.of(context),
                hintText: 'Blue cover',
              ),
            ),
            const SizedBox(height: 12),
            BiText(S.language, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (lang, label) in [
                  (AppLanguage.english, 'English'),
                  (AppLanguage.hindi, 'हिन्दी'),
                  (AppLanguage.both, 'Both · दोनों'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _language == lang,
                    onSelected: (_) => setState(() => _language = lang),
                  ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomAction(
        child: MainButton(
          key: const Key('setup_save'),
          label: widget.editing ? S.save : S.saveAndStart,
          onPressed: _weight == null || _saving ? null : _save,
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: AppColors.marketYellow,
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Icon(
          Icons.scale_rounded,
          size: 42,
          color: AppColors.deepGreen,
        ),
      ),
    );
  }
}
