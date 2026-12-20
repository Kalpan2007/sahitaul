// Push-to-talk sheet. Listens once, shows what was heard in an editable
// field, previews how it will be understood, and returns the text only when
// the user taps "Use this" (PRD §7: show the heard text before using it).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../voice/voice_input.dart';
import '../i18n.dart';
import '../theme.dart';

class VoicePreview {
  const VoicePreview.ok(this.message) : ok = true;
  const VoicePreview.error(this.message) : ok = false;
  final String message;
  final bool ok;
}

/// Returns the confirmed text, or null if the sheet was closed.
Future<String?> showVoiceSheet(
  BuildContext context, {
  required Tr title,
  required String example,
  required VoicePreview Function(String text) preview,
}) {
  final state = AppScope.read(context);
  final voice = state.services.voice;
  if (voice == null) return Future.value(null);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => AppScope(
      state: state,
      child: _VoiceSheet(
        voice: voice,
        locale: state.speechLocale,
        title: title,
        example: example,
        preview: preview,
      ),
    ),
  );
}

enum _Phase { listening, heard, failed }

class _VoiceSheet extends StatefulWidget {
  const _VoiceSheet({
    required this.voice,
    required this.locale,
    required this.title,
    required this.example,
    required this.preview,
  });

  final VoiceInput voice;
  final String locale;
  final Tr title;
  final String example;
  final VoicePreview Function(String) preview;

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> with WidgetsBindingObserver {
  final _controller = TextEditingController();
  _Phase _phase = _Phase.listening;
  String _partial = '';
  String? _error;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    widget.voice.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Release the microphone when the app goes to the background. Not on
    // `inactive`: that also fires while the permission dialog is shown.
    final background =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    if (background && _phase == _Phase.listening) {
      widget.voice.stop();
    }
  }

  Future<void> _listen() async {
    setState(() {
      _phase = _Phase.listening;
      _partial = '';
      _error = null;
    });
    final outcome = await widget.voice.listenOnce(
      localeId: widget.locale,
      onPartial: (w) {
        if (!_closed && mounted) setState(() => _partial = w);
      },
    );
    if (_closed || !mounted) return;
    if (outcome.hasWords) {
      HapticFeedback.lightImpact();
      _controller.text = outcome.words!.trim();
      setState(() => _phase = _Phase.heard);
    } else {
      // Keep any partial words so the user can still fix and use them.
      if (_partial.trim().isNotEmpty) {
        _controller.text = _partial.trim();
        setState(() => _phase = _Phase.heard);
        return;
      }
      setState(() {
        _phase = _Phase.failed;
        _error = outcome.errorMessage ?? "Didn't hear anything. Try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = _controller.text;
    final preview = text.trim().isEmpty ? null : widget.preview(text);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BiText(widget.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'For example: "${widget.example}"',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.inkMuted,
            ),
          ),
          const SizedBox(height: 16),
          if (_phase == _Phase.listening) _listening(theme),
          if (_phase != _Phase.listening) ...[
            if (_error != null) ...[
              Text(
                _error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.tomato,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              key: const Key('voice_text'),
              controller: _controller,
              style: theme.textTheme.titleLarge,
              decoration: const InputDecoration(
                labelText: 'Heard (you can edit)',
                prefixIcon: Icon(Icons.edit_rounded),
              ),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
            ),
            if (preview != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    preview.ok
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    color: preview.ok
                        ? AppColors.verdictGreen
                        : AppColors.tomato,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      preview.message,
                      key: const Key('voice_preview'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: preview.ok ? AppColors.ink : AppColors.tomato,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('voice_again'),
                    onPressed: _listen,
                    icon: const Icon(Icons.mic_rounded),
                    label: const Text('Speak again'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('voice_use'),
                    onPressed: preview?.ok == true
                        ? () =>
                              Navigator.of(context).pop(_controller.text.trim())
                        : null,
                    child: const Text('Use this'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _listening(ThemeData theme) {
    return Column(
      children: [
        const _PulsingMic(),
        const SizedBox(height: 12),
        Text(
          _partial.isEmpty ? 'Listening… speak now' : _partial,
          key: const Key('voice_partial'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('voice_stop'),
            onPressed: widget.voice.stop,
            icon: const Icon(Icons.stop_rounded),
            label: const Text("I'm done"),
          ),
        ),
      ],
    );
  }
}

class _PulsingMic extends StatefulWidget {
  const _PulsingMic();

  @override
  State<_PulsingMic> createState() => _PulsingMicState();
}

class _PulsingMicState extends State<_PulsingMic>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: 96 + 16 * _c.value,
        height: 96 + 16 * _c.value,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.tomato.withValues(alpha: 0.15 + 0.1 * _c.value),
        ),
        child: const Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: AppColors.tomato,
            child: Icon(Icons.mic_rounded, color: Colors.white, size: 40),
          ),
        ),
      ),
    );
  }
}
