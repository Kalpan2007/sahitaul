import 'package:flutter/material.dart';

import '../../core/scale_check.dart';
import '../i18n.dart';
import '../theme.dart';

/// A big tappable value with a label, e.g. "Weight · 1,100 g".
/// Tapping it always opens the keypad (1-tap correction, CLAUDE.md §4.2).
class ValueTile extends StatelessWidget {
  const ValueTile({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.source,
    this.highlight = false,
    this.trailing,
  });

  final Tr label;

  /// Shown big. Null shows "Tap to type".
  final String? value;
  final VoidCallback onTap;

  /// Small tag such as "Camera" or "Voice".
  final String? source;
  final bool highlight;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final has = value != null;
    return Material(
      color: highlight ? const Color(0xFFFFF8E6) : Colors.white,
      borderRadius: BorderRadius.circular(AppSpace.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpace.radius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpace.radius),
            border: Border.all(
              color: highlight ? AppColors.marketYellow : AppColors.line,
              width: highlight ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: BiText(
                            label,
                            style: theme.textTheme.labelMedium,
                            color: AppColors.inkMuted,
                          ),
                        ),
                        if (source != null) ...[
                          const SizedBox(width: 8),
                          _Tag(source!),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value ?? S.tapToEnter.of(context),
                        style: has
                            ? bigNumberStyle.copyWith(fontSize: 40)
                            : theme.textTheme.titleLarge?.copyWith(
                                color: AppColors.deepGreenLight,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              trailing ??
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.dialpad_rounded,
                      color: AppColors.deepGreen,
                      semanticLabel: 'Type',
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: AppColors.deepGreen),
      ),
    );
  }
}

/// The one main action at the bottom of a screen.
class MainButton extends StatelessWidget {
  const MainButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final Tr label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 26),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(label.of(context), textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

/// Padding + main button pinned to the bottom of a screen.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child, this.above});
  final Widget child;
  final Widget? above;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cream,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [?above, child],
        ),
      ),
    );
  }
}

/// Coloured verdict banner: word first, then one plain sentence.
class VerdictBanner extends StatelessWidget {
  const VerdictBanner({
    super.key,
    required this.status,
    this.sentence,
    this.tag,
  });

  final ScaleStatus status;
  final String? sentence;

  /// e.g. "not confirmed"
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppColors.verdict(status);
    final icon = switch (status) {
      ScaleStatus.green => Icons.check_circle_rounded,
      ScaleStatus.yellow => Icons.help_rounded,
      ScaleStatus.red => Icons.warning_rounded,
    };
    return Semantics(
      container: true,
      label: 'Result: ${ScaleCheckText.verdictWord(status)}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppSpace.radius + 4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    ScaleCheckText.verdictWord(status),
                    key: const Key('verdict_word'),
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: Colors.white,
                      height: 1.05,
                    ),
                  ),
                ),
              ],
            ),
            if (tag != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  tag!,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
            if (sentence != null) ...[
              const SizedBox(height: 10),
              Text(
                sentence!,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Step 2 of 3" with three segments.
class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.step, this.total = 3});
  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $step of $total',
      child: Row(
        children: [
          Text(
            'Step $step of $total',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(width: 12),
          for (var i = 1; i <= total; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 8,
                decoration: BoxDecoration(
                  color: i <= step ? AppColors.marketYellow : AppColors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            if (i < total) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// A white rounded card.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding ?? const EdgeInsets.all(AppSpace.m),
        child: child,
      ),
    );
  }
}

/// Inline warning/info line with an icon.
class NoticeLine extends StatelessWidget {
  const NoticeLine({
    super.key,
    required this.text,
    this.color = AppColors.verdictYellow,
    this.icon = Icons.info_outline_rounded,
  });
  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
