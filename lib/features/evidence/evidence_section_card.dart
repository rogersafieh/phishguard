/// FR-27: renders one [CheckSection].
///
/// Guarantees, each asserted by a widget test:
///  - the status is a word plus an icon, and every item carries its class as a
///    word plus an icon, never colour alone (FR-27-03, NFR-08);
///  - the risk level badge is drawn only for a section that carries
///    [CheckSection.aiLevel], which only a completed AI section can
///    (FR-27-05);
///  - hosts and domains are plain text inside a bidi isolate, with no
///    recogniser and no tap handler (FR-27-13, NFR-13);
///  - a section built from synthetic data is headed by the synthetic label
///    (FR-27-11).
///
/// Reused by the development harness for its synthetic section, so it takes
/// the run action as a callback and holds no state of its own.
library;

import 'package:flutter/material.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/features/evidence/evidence_adapters.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The status in words.
String statusWord(AppLocalizations l10n, CheckStatus status) =>
    switch (status) {
      CheckStatus.done => l10n.evidenceStatusDone,
      CheckStatus.running => l10n.evidenceStatusRunning,
      CheckStatus.notPerformed => l10n.evidenceStatusNotPerformed,
      CheckStatus.unavailable => l10n.evidenceStatusUnavailable,
      CheckStatus.notApplicable => l10n.evidenceStatusNotApplicable,
    };

/// The status icon (always shown next to its word).
IconData statusIcon(CheckStatus status) => switch (status) {
  CheckStatus.done => Icons.check_circle_outline,
  CheckStatus.running => Icons.hourglass_top,
  CheckStatus.notPerformed => Icons.radio_button_unchecked,
  CheckStatus.unavailable => Icons.cloud_off_outlined,
  CheckStatus.notApplicable => Icons.remove_circle_outline,
};

/// The evidence class in words.
String classWord(AppLocalizations l10n, EvidenceClass cls) => switch (cls) {
  EvidenceClass.verifiedObservation => l10n.evidenceClassObservation,
  EvidenceClass.aiAssessment => l10n.evidenceClassAi,
  EvidenceClass.suspiciousIndicator => l10n.evidenceClassIndicator,
  EvidenceClass.limitation => l10n.evidenceClassLimitation,
};

/// The evidence class icon (always shown next to its word).
IconData classIcon(EvidenceClass cls) => switch (cls) {
  EvidenceClass.verifiedObservation => Icons.fact_check_outlined,
  EvidenceClass.aiAssessment => Icons.psychology_outlined,
  EvidenceClass.suspiciousIndicator => Icons.warning_amber_rounded,
  EvidenceClass.limitation => Icons.info_outline,
};

/// One check's card.
class EvidenceSectionCard extends StatelessWidget {
  /// Creates the card. [onRun] is called for a run or retry offer; when null
  /// no run button is drawn.
  const EvidenceSectionCard({
    required this.section,
    this.onRun,
    this.runLabel,
    super.key,
  });

  /// The section to render.
  final CheckSection section;

  /// Starts the check (through its own consent screen).
  final VoidCallback? onRun;

  /// The run button's label; defaults to "Try again" for a retry.
  final String? runLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final s = section;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Card(
      key: ValueKey('evidence-section-${s.kind?.name ?? 'dev'}'),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (s.provenance?.synthetic ?? false) ...<Widget>[
              _SyntheticLabel(text: l10n.evidenceSyntheticLabel),
              const SizedBox(height: 12),
            ],
            Semantics(
              header: true,
              child: Text(
                s.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 6),
            _StatusChip(status: s.status),
            const SizedBox(height: 8),
            Text(s.scope, style: small),
            if (s.statusReason case final reason?) ...<Widget>[
              const SizedBox(height: 12),
              Text(reason, style: theme.textTheme.bodyMedium),
            ],
            if (s.aiLevel case final level?) ...<Widget>[
              const SizedBox(height: 16),
              Text(
                l10n.evidenceAiLevelLabel,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              RiskLevelBadge(level: level),
              const SizedBox(height: 6),
              Text(l10n.evidenceAiLevelNote, style: small),
            ],
            if (s.note case final note?) ...<Widget>[
              const SizedBox(height: 12),
              _NoteRow(text: note),
            ],
            for (final group in s.groups) ...<Widget>[
              const SizedBox(height: 12),
              if (group.heading case final heading?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    heading,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              for (final item in group.items) _ItemRow(item: item),
            ],
            if (s.limitations.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                l10n.reportLimitationsHeading,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              for (final limitation in s.limitations)
                _ItemRow(
                  item: EvidenceItem(
                    evidenceClass: EvidenceClass.limitation,
                    text: limitation,
                  ),
                ),
            ],
            if (s.provenance case final p?) ...<Widget>[
              const Divider(height: 28),
              Text(
                l10n.evidenceProvenanceHeading,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text('${p.checkName} · ${p.ranWhere}', style: small),
              Text(p.versions, style: small),
              if (p.at case final at?)
                Text(l10n.evidenceCheckedAt(formatCheckTime(at)), style: small),
              if (p.sent case final sent?) Text(sent, style: small),
            ],
            ..._runArea(context, l10n),
          ],
        ),
      ),
    );
  }

  List<Widget> _runArea(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final key = ValueKey('evidence-run-${section.kind?.name ?? 'dev'}');
    switch (section.run) {
      case NoRun():
        return const <Widget>[];
      case RunBlocked(:final reason):
        return <Widget>[
          const SizedBox(height: 12),
          _NoteRow(text: reason, icon: Icons.block),
        ];
      case RunAvailable() || RetryAvailable():
        final retry = section.run is RetryAvailable;
        return <Widget>[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: key,
              onPressed: onRun,
              icon: Icon(retry ? Icons.refresh : Icons.play_arrow_outlined),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  retry ? l10n.evidenceRetry : (runLabel ?? l10n.evidenceRetry),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.evidenceRunNeedsConsent,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ];
    }
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final CheckStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Icon(
            statusIcon(status),
            size: 20,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            statusWord(l10n, status),
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final EvidenceItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colour = item.attention ? scheme.error : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(classIcon(item.evidenceClass), size: 20, color: colour),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The class as a word: never colour alone (NFR-08).
                Text(
                  classWord(l10n, item.evidenceClass),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colour,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(item.text, style: theme.textTheme.bodyMedium),
                if (item.value case final value?)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    // Inert: plain Text in an FSI…PDI isolate, never a link.
                    child: Text(
                      bidiIsolateHost(value),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.text, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ExcludeSemantics(
          child: Icon(
            icon,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}

class _SyntheticLabel extends StatelessWidget {
  const _SyntheticLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const Key('evidence-synthetic-label'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              Icons.science_outlined,
              color: scheme.onTertiaryContainer,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onTertiaryContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
