import 'package:flutter/material.dart';

import '../domain/mileage.dart';
import 'theme.dart';

/// One figure with its label, e.g. "4.9 km/L · Overall".
class Stat extends StatelessWidget {
  const Stat(this.value, this.label, {this.ink, super.key});
  final String value;
  final String label;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: t.titleLarge?.copyWith(color: ink)),
        Text(
          label,
          style: t.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// A row of [Stat]s that wraps on a narrow phone.
class StatRow extends StatelessWidget {
  const StatRow(this.stats, {super.key});
  final List<Stat> stats;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 24,
    runSpacing: 12,
    children: [
      for (final s in stats)
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 110),
          child: s,
        ),
    ],
  );
}

/// Flags listed with their severity, worst first.
class FlagList extends StatelessWidget {
  const FlagList(this.flags, {this.showInfo = true, super.key});
  final List<Flag> flags;
  final bool showInfo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = [
      for (final f in flags)
        if (showInfo || f.severity != Severity.info) f,
    ]..sort((a, b) => b.severity.index.compareTo(a.severity.index));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final f in shown)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  AppTheme.severityIcon(f.severity),
                  size: 20,
                  color: AppTheme.severityInk(f.severity, scheme),
                  semanticLabel: f.severity.name,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    f.message,
                    style: TextStyle(
                      color: AppTheme.severityInk(f.severity, scheme),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A short severity badge: "2 alerts", "1 to watch".
class SeverityBadge extends StatelessWidget {
  const SeverityBadge(this.severity, this.count, {super.key});
  final Severity severity;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.severityInk(severity, Theme.of(context).colorScheme);
    final text = severity == Severity.alert
        ? '$count alert${count == 1 ? '' : 's'}'
        : '$count to watch';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: ink),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppTheme.severityIcon(severity), size: 16, color: ink),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(color: ink, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Section heading inside a scrolling page.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium,
      semanticsLabel: text,
    ),
  );
}
