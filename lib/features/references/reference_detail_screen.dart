// Feature 009, T915/T919: S08b, one reference number (FR-30-09 to -18).
//
// Guarantees, each asserted by a widget test:
//  - the five states are kept apart, each a word plus an icon, and a synthetic
//    result is never worded as verified (FR-30-09; contract invariant 2);
//  - both rules are shown (FR-30-10);
//  - the official address comes from the registry, never from the message;
//    the handoff passes the destination's id only, after a confirmation
//    naming it, and nothing is appended (FR-30-15, -16);
//  - the message's link hosts are inert, isolated text (FR-30-17);
//  - copy, handoff and check each run only from their own tap, one number at
//    a time (FR-30-13, -18);
//  - the outcome lives in this screen's state and dies with it (FR-30-19).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/core/utils/url_extract.dart';
import 'package:phishguard/domain/references/destinations.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/domain/references/verification.dart';
import 'package:phishguard/features/references/reference_state_row.dart';
import 'package:phishguard/features/references/references_providers.dart';
import 'package:phishguard/features/references/references_strings.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// S08b.
class ReferenceDetailScreen extends ConsumerStatefulWidget {
  /// Creates the screen; [args] is null when the route was reached without
  /// them (it then shows only a way back).
  const ReferenceDetailScreen({required this.args, super.key});

  /// The number and the text it was found in.
  final ReferenceDetailArgs? args;

  @override
  ConsumerState<ReferenceDetailScreen> createState() =>
      _ReferenceDetailScreenState();
}

String _two(int n) => n.toString().padLeft(2, '0');

String _isoDate(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}';

String _isoMinute(DateTime t) =>
    '${_isoDate(t)} ${_two(t.hour)}:${_two(t.minute)}';

class _ReferenceDetailScreenState extends ConsumerState<ReferenceDetailScreen> {
  VerificationOutcome _outcome = const NotChecked();
  bool _checking = false;
  bool _handoffFailed = false;

  Future<void> _copy(String value) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: value));
    messenger.showSnackBar(
      SnackBar(
        key: const Key('reference-copied'),
        content: Text(l10n.refCopied),
      ),
    );
  }

  Future<void> _handoff(OfficialDestination destination, String org) async {
    final l10n = AppLocalizations.of(context)!;
    final go = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.refHandoffDialogTitle(org)),
        content: Text(
          l10n.refHandoffDialogBody(bidiIsolateHost(destination.host)),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('reference-handoff-cancel'),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.refHandoffCancel),
          ),
          FilledButton(
            key: const Key('reference-handoff-confirm'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.refHandoffOpen),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final launcher = ref.read(officialSiteLauncherProvider);
    final opened = await launcher.open(destination);
    if (!mounted) return;
    setState(() => _handoffFailed = !opened);
  }

  Future<void> _check(ReferenceVerifier verifier, ReferenceFinding f) async {
    setState(() => _checking = true);
    final outcome = await verifier.verify(f.candidate);
    if (!mounted) return;
    setState(() {
      _outcome = outcome;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final args = widget.args;
    if (args == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.refDetailTitle)),
        body: Padding(
          padding: kPagePadding,
          child: Text(l10n.refNoneFound, key: const Key('references-none')),
        ),
      );
    }

    final f = args.finding;
    final c = f.candidate;
    final profile = profileFor(
      c.organisation,
      registry: ref.watch(referenceRegistryProvider),
    );
    final destination = profile.destination;
    final verifier = ref.watch(referenceVerifiersProvider)[c.organisation] ??
        const NoIntegrationVerifier();
    final org = organisationName(l10n, c.organisation);
    final synthetic = isSyntheticOutcome(_outcome, verifier);
    final messageHosts = <String>{
      for (final uri in extractUrls(args.sourceText)) hostOf(uri),
    }.toList();
    final allSameDomain = messageHosts.every(destination.sameDomainAs);
    final outcome = _outcome;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.refDetailTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.refItemHeading(kindName(l10n, c.kind), org),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                bidiIsolateHost(c.value),
                key: const Key('reference-detail-value'),
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              AppSection(
                heading: l10n.refDetailFoundTitle,
                children: <Widget>[
                  ReferenceStateRow(
                    key: const Key('reference-state-extracted'),
                    icon: Icons.text_snippet_outlined,
                    text: l10n.refStateExtracted,
                    detail: cueText(l10n, c.cue),
                  ),
                  ReferenceStateRow(
                    key: const Key('reference-state-format'),
                    icon: formatIcon(f.format),
                    text: formatText(l10n, f.format),
                  ),
                  ReferenceStateRow(
                    key: const Key('reference-state-verification'),
                    icon: outcomeIcon(outcome, synthetic: synthetic),
                    text: outcomeText(
                      l10n,
                      outcome,
                      c.organisation,
                      synthetic: synthetic,
                    ),
                    detail: switch (outcome) {
                      RecordFound(:final record) => l10n.refRecordLine(
                          recordStatusText(l10n, record.status),
                          bidiIsolateHost(record.verifierId),
                          bidiIsolateHost(_isoMinute(record.checkedAt)),
                        ),
                      _ => null,
                    },
                  ),
                ],
              ),
              const ReferenceRulesNotice(),
              AppSection(
                heading: l10n.refHandoffTitle,
                children: <Widget>[
                  Text(l10n.refOfficialLabel(org)),
                  Text(
                    bidiIsolateHost(destination.host),
                    key: const Key('reference-official-host'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(l10n.refOfficialNote, style: theme.textTheme.bodySmall),
                  if (!destination.identification.openedByProject)
                    Text(
                      l10n.refOfficialDevNote(
                        bidiIsolateHost(
                          _isoDate(destination.identification.identifiedOn),
                        ),
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  if (messageHosts.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(l10n.refMessageHostsLabel),
                    // Inert text: no recogniser, no tap handler (FR-30-17).
                    Text(
                      messageHosts.map(bidiIsolateHost).join(', '),
                      key: const Key('reference-message-hosts'),
                      style: theme.textTheme.bodyLarge,
                    ),
                    Text(
                      allSameDomain
                          ? l10n.refMessageHostsSame
                          : l10n.refMessageHostsDifferent,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  AppSecondaryButton(
                    key: const Key('reference-copy'),
                    label: l10n.refCopyAction,
                    icon: Icons.copy_outlined,
                    onPressed: () => _copy(c.value),
                  ),
                  const SizedBox(height: 8),
                  AppPrimaryButton(
                    key: const Key('reference-open-official'),
                    label: l10n.refOpenOfficialAction,
                    icon: Icons.open_in_browser,
                    onPressed: () => _handoff(destination, org),
                  ),
                  if (_handoffFailed) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      l10n.refHandoffFailed(bidiIsolateHost(destination.url)),
                      key: const Key('reference-handoff-failed'),
                    ),
                  ],
                ],
              ),
              AppSection(
                heading: l10n.refVerifyTitle(org),
                children: <Widget>[
                  if (verifier.offersCheck) ...<Widget>[
                    if (verifier.isSynthetic)
                      AppNotice(
                        key: const Key('reference-synthetic-banner'),
                        message: l10n.refSyntheticBanner,
                        icon: Icons.science_outlined,
                      ),
                    AppSecondaryButton(
                      key: const Key('reference-check'),
                      label: _checking ? l10n.refChecking : l10n.refCheckAction,
                      icon: Icons.manage_search,
                      onPressed: _checking ? null : () => _check(verifier, f),
                    ),
                  ] else
                    ReferenceStateRow(
                      key: const Key('reference-verification-unavailable'),
                      icon: Icons.cloud_off_outlined,
                      text: l10n.refStateNoIntegration(org),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
