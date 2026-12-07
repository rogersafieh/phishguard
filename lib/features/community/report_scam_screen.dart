// Feature 008, T823: "Report a scam" (S07a to S07d), development builds only
// (FR-28-01). Route: /community/report.
//
// Steps: write → review → confirm → submitted.
// - Nothing is pre-filled from a check, and nothing is submitted before the
//   unticked confirmation is ticked and "Submit" pressed (FR-28-02, -07).
// - The original text stays in this screen's memory only while the flow is
//   open, for the keep switches and "start again"; it is cleared on
//   submission and never enters the report (FR-28-08).
// - The only destination is the in-memory development queue (FR-28-05).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/community/abuse.dart';
import 'package:phishguard/domain/community/dev_queue.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sanitiser.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';
import 'package:phishguard/features/community/community_providers.dart';
import 'package:phishguard/features/community/community_strings.dart';
import 'package:phishguard/features/community/trust_tier_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The minimum content a report needs (FR-28-14).
final int kMinReportContent = const AbusePolicy().minContent;

enum _Step { write, review, confirm, submitted }

/// The "Report a scam" flow.
class ReportScamScreen extends ConsumerStatefulWidget {
  /// Creates the flow.
  const ReportScamScreen({super.key});

  @override
  ConsumerState<ReportScamScreen> createState() => _ReportScamScreenState();
}

class _ReportScamScreenState extends ConsumerState<ReportScamScreen> {
  static const Sanitiser _sanitiser = Sanitiser();

  _Step _step = _Step.write;

  // Write.
  final TextEditingController _raw = TextEditingController();
  final TextEditingController _sender = TextEditingController();
  ReportChannel _channel = ReportChannel.sms;
  ReceivedWindow _window = ReceivedWindow.today;
  bool _triedToContinue = false;

  // Review.
  final TextEditingController _review = TextEditingController();
  SanitisedText? _auto;
  Set<String> _keep = <String>{};
  bool _edited = false;
  Map<SensitiveCategory, int> _extraRemovals = <SensitiveCategory, int>{};

  // Confirm.
  bool _consent = false;

  // Submitted.
  SubmissionResult? _result;
  bool _withdrawn = false;

  @override
  void dispose() {
    _raw.dispose();
    _sender.dispose();
    _review.dispose();
    super.dispose();
  }

  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  String _placeholder(SensitiveCategory c) => placeholderFor(_l10n, c);

  // ---------------------------------------------------------------- actions

  void _toReview() {
    setState(() => _triedToContinue = true);
    if (_writeProblem() != null) {
      return;
    }
    setState(() {
      _keep = <String>{};
      _edited = false;
      _extraRemovals = <SensitiveCategory, int>{};
      _resanitise();
      _step = _Step.review;
    });
  }

  /// Recomputes the automatic version and, unless the user edited the text,
  /// shows it.
  void _resanitise() {
    final auto = _sanitiser.sanitise(
      _raw.text,
      placeholder: _placeholder,
      keep: _keep,
    );
    _auto = auto;
    if (!_edited) {
      _review.text = auto.text;
    }
  }

  void _toggleKeep(String value, {required bool keep}) {
    setState(() {
      _keep = {..._keep};
      keep ? _keep.add(value) : _keep.remove(value);
      _resanitise();
    });
  }

  void _resetToAutomatic() {
    setState(() {
      _edited = false;
      _extraRemovals = <SensitiveCategory, int>{};
      _resanitise();
    });
  }

  void _removeUnresolved() {
    final kept = _auto?.kept ?? const <String>{};
    final again = _sanitiser.sanitise(
      _review.text,
      placeholder: _placeholder,
      keep: kept,
    );
    setState(() {
      for (final e in again.removals.entries) {
        _extraRemovals.update(
          e.key,
          (n) => n + e.value,
          ifAbsent: () => e.value,
        );
      }
      _review.text = again.text;
      _edited = true;
    });
  }

  void _toConfirm() {
    if (_reviewProblems().isNotEmpty) {
      return;
    }
    setState(() {
      // Consent is never remembered: every visit starts unticked (FR-28-07).
      _consent = false;
      _step = _Step.confirm;
    });
  }

  void _submit() {
    if (!_consent) {
      return;
    }
    final report = _compose();
    final result = ref.read(devQueueProvider.notifier).submit(report);
    setState(() {
      _result = result;
      _step = _Step.submitted;
      if (result is SubmissionAccepted) {
        // The original is no longer needed once the report is queued.
        _raw.clear();
      }
    });
  }

  void _withdraw() {
    final result = _result;
    if (result is! SubmissionAccepted) {
      return;
    }
    final done = ref.read(devQueueProvider.notifier).withdraw(
          result.entry.report.reportId,
          ref.read(reporterPseudonymProvider),
        );
    if (done) {
      setState(() => _withdrawn = true);
    }
  }

  void _back() {
    setState(() {
      switch (_step) {
        case _Step.review:
          _step = _Step.write;
        case _Step.confirm:
          _consent = false;
          _step = _Step.review;
        case _Step.submitted:
          if (_result is SubmissionRefused) {
            _step = _Step.review;
          }
        case _Step.write:
          break;
      }
    });
  }

  // ------------------------------------------------------------ derivations

  String? _writeProblem() {
    final text = _raw.text.trim();
    if (text.isEmpty) {
      return _l10n.communityTextEmpty;
    }
    if (_raw.text.length > kMaxReportLength) {
      return _l10n.communityTextTooLong(kMaxReportLength);
    }
    return null;
  }

  Set<String> get _keptValues => _auto?.kept ?? const <String>{};

  List<SensitiveMatch> _unresolved() =>
      _sanitiser.residualIssues(_review.text, _keptValues);

  /// What blocks continuing from the review, as display strings.
  List<String> _reviewProblems() => <String>[
        if (_unresolved().isNotEmpty) 'unresolved',
        if (contentLength(_review.text) < kMinReportContent) 'content',
      ];

  String? get _sanitisedSender {
    final value = _sender.text.trim();
    if (value.isEmpty) {
      return null;
    }
    return sanitiseClaimedSender(value, _sanitiser, _placeholder);
  }

  Map<SensitiveCategory, int> get _removals {
    final merged = <SensitiveCategory, int>{...?_auto?.removals};
    for (final e in _extraRemovals.entries) {
      merged.update(e.key, (n) => n + e.value, ifAbsent: () => e.value);
    }
    return merged;
  }

  List<KeptItem> get _keptItems => [
        for (final m in _auto?.keepable ?? const <SensitiveMatch>[])
          if (_keptValues.contains(m.value) && _review.text.contains(m.value))
            KeptItem(category: m.category, value: m.value),
      ];

  CommunityReport _compose() => CommunityReport.compose(
        random: ref.read(communityRandomProvider),
        now: ref.read(communityClockProvider)(),
        text: _review.text,
        channel: _channel,
        claimedSender: _sanitisedSender,
        receivedWindow: _window,
        removals: _removals,
        keptItems: _keptItems,
        userEdited: _edited,
        reporter: ref.read(reporterPseudonymProvider),
        clientVersion: kCommunityClientVersion,
      );

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final canPop = _step == _Step.write ||
        (_step == _Step.submitted && _result is SubmissionAccepted);
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _back();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.communityReportTitle)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: kPagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppNotice(
                  message: l10n.communityDevBanner,
                  icon: Icons.science_outlined,
                ),
                ...switch (_step) {
                  _Step.write => _writeStep(l10n),
                  _Step.review => _reviewStep(l10n),
                  _Step.confirm => _confirmStep(l10n),
                  _Step.submitted => _submittedStep(l10n),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepHeading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          header: true,
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        ),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      );

  List<Widget> _writeStep(AppLocalizations l10n) {
    final problem = _triedToContinue ? _writeProblem() : null;
    return <Widget>[
      _stepHeading(l10n.communityStepWrite),
      Text(l10n.communityIntro, style: Theme.of(context).textTheme.bodyLarge),
      const SizedBox(height: 16),
      TextField(
        key: const Key('report-text'),
        controller: _raw,
        onChanged: (_) => setState(() {}),
        textDirection:
            contentDirection(_raw.text, Directionality.of(context)),
        minLines: 5,
        maxLines: 10,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(
          labelText: l10n.communityTextLabel,
          hintText: l10n.communityTextHint,
          alignLabelWithHint: true,
          border: const OutlineInputBorder(),
          errorText: problem,
        ),
      ),
      _label(l10n.communityChannelLabel),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          for (final channel in ReportChannel.values)
            ChoiceChip(
              key: Key('report-channel-${channel.name}'),
              label: Text(channelName(l10n, channel)),
              selected: _channel == channel,
              onSelected: (_) => setState(() => _channel = channel),
            ),
        ],
      ),
      _label(l10n.communitySenderLabel),
      TextField(
        key: const Key('report-claimed-sender'),
        controller: _sender,
        maxLength: kMaxClaimedSenderLength,
        decoration: InputDecoration(
          hintText: l10n.communitySenderHint,
          border: const OutlineInputBorder(),
        ),
      ),
      _label(l10n.communityWindowLabel),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          for (final window in ReceivedWindow.values)
            ChoiceChip(
              key: Key('report-window-${window.name}'),
              label: Text(windowName(l10n, window)),
              selected: _window == window,
              onSelected: (_) => setState(() => _window = window),
            ),
        ],
      ),
      const SizedBox(height: 24),
      AppPrimaryButton(
        key: const Key('report-to-review'),
        label: l10n.communityToReview,
        icon: Icons.cleaning_services_outlined,
        onPressed: _toReview,
      ),
    ];
  }

  List<Widget> _reviewStep(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final auto = _auto!;
    final removals = _removals;
    final unresolved = _unresolved();
    final tooLittle = contentLength(_review.text) < kMinReportContent;
    final hosts = [
      for (final i in extractIndicators(_review.text, _keptItems, DateTime(0)))
        if (i.kind == IndicatorKind.host) i.value,
    ];
    return <Widget>[
      _stepHeading(l10n.communityStepReview),
      AppNotice(
        message: l10n.communityTierNotice,
        icon: Icons.forum_outlined,
      ),
      AppSection(
        heading: l10n.communityRemovedTitle,
        children: <Widget>[
          if (removals.isEmpty)
            Text(l10n.communityRemovedNone)
          else
            for (final e in removals.entries)
              Padding(
                key: Key('report-removal-${e.key.name}'),
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  l10n.communityRemovalRow(categoryName(l10n, e.key), e.value),
                ),
              ),
        ],
      ),
      if (auto.keepable.isNotEmpty)
        AppSection(
          heading: l10n.communityKeepTitle,
          trailingNotice: _edited ? l10n.communityKeepFrozen : null,
          children: <Widget>[
            Text(l10n.communityKeepBody),
            const SizedBox(height: 8),
            for (final (index, match) in auto.keepable.indexed)
              _keepRow(l10n, index, match),
          ],
        ),
      AppNotice(
        message: l10n.communityLimitNotice,
        icon: Icons.warning_amber_outlined,
        emphasis: true,
      ),
      _label(l10n.communityReviewTextLabel),
      TextField(
        key: const Key('report-review-text'),
        controller: _review,
        onChanged: (value) =>
            setState(() => _edited = value != auto.text || _edited),
        textDirection:
            contentDirection(_review.text, Directionality.of(context)),
        minLines: 4,
        maxLines: 12,
        keyboardType: TextInputType.multiline,
        decoration: const InputDecoration(border: OutlineInputBorder()),
      ),
      if (_edited)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('report-reset-automatic'),
            onPressed: _resetToAutomatic,
            icon: const Icon(Icons.restart_alt),
            label: Text(l10n.communityResetAutomatic),
          ),
        ),
      if (unresolved.isNotEmpty) ...<Widget>[
        const SizedBox(height: 8),
        AppNotice(
          key: const Key('report-unresolved'),
          message: l10n.communityUnresolved(
            {for (final m in unresolved) categoryName(l10n, m.category)}
                .join(', '),
          ),
          icon: Icons.error_outline,
          emphasis: true,
        ),
        AppSecondaryButton(
          key: const Key('report-remove-unresolved'),
          label: l10n.communityRemoveUnresolved,
          icon: Icons.cleaning_services_outlined,
          onPressed: _removeUnresolved,
        ),
      ],
      if (tooLittle) ...<Widget>[
        const SizedBox(height: 8),
        AppNotice(
          message: l10n.communityTooLittle(kMinReportContent),
          icon: Icons.error_outline,
          emphasis: true,
        ),
      ],
      const SizedBox(height: 16),
      AppSection(
        heading: l10n.communityContainsTitle,
        children: _fields(l10n, hosts),
      ),
      AppSection(
        heading: l10n.communityNeverTitle,
        children: <Widget>[
          Text(l10n.communityNeverBody, style: theme.textTheme.bodyMedium),
        ],
      ),
      AppPrimaryButton(
        key: const Key('report-to-confirm'),
        label: l10n.communityToConfirm,
        icon: Icons.arrow_forward,
        onPressed: unresolved.isEmpty && !tooLittle ? _toConfirm : null,
      ),
      const SizedBox(height: 8),
      AppSecondaryButton(label: l10n.communityBack, onPressed: _back),
    ];
  }

  Widget _keepRow(AppLocalizations l10n, int index, SensitiveMatch match) {
    final value = Text(
      '${categoryName(l10n, match.category)}: ${bidiIsolateHost(match.value)}',
    );
    if (!match.keepable) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: value,
        subtitle: Text(l10n.communityKeepNotKeepable),
      );
    }
    return SwitchListTile(
      key: Key('report-keep-$index'),
      contentPadding: EdgeInsets.zero,
      title: value,
      subtitle: Text(l10n.communityKeepSwitch),
      value: _keep.contains(match.value),
      onChanged: _edited
          ? null
          : (keep) => _toggleKeep(match.value, keep: keep),
    );
  }

  List<Widget> _fields(AppLocalizations l10n, List<String> hosts) {
    final sender = _sanitisedSender;
    final kept = _keptItems;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('$label: $value'),
        );
    return <Widget>[
      row(l10n.communityFieldChannel, channelName(l10n, _channel)),
      row(l10n.communityFieldSender, sender ?? l10n.communityFieldNone),
      row(l10n.communityFieldWindow, windowName(l10n, _window)),
      row(
        l10n.communityFieldDomains,
        hosts.isEmpty
            ? l10n.communityFieldNone
            : hosts.map(bidiIsolateHost).join(', '),
      ),
      row(
        l10n.communityFieldKept,
        kept.isEmpty
            ? l10n.communityFieldNone
            : kept.map((k) => bidiIsolateHost(k.value)).join(', '),
      ),
    ];
  }

  List<Widget> _confirmStep(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final hosts = [
      for (final i in extractIndicators(_review.text, _keptItems, DateTime(0)))
        if (i.kind == IndicatorKind.host) i.value,
    ];
    final removals = _removals;
    return <Widget>[
      _stepHeading(l10n.communityStepConfirm),
      AppSection(
        heading: l10n.communityConfirmDestinationTitle,
        children: <Widget>[Text(l10n.communityConfirmDestination)],
      ),
      AppSection(
        heading: l10n.communityConfirmExact,
        children: <Widget>[
          const TrustTierBadge(status: ModerationStatus.pending),
          const SizedBox(height: 12),
          Text(
            // Presentation only: the report itself is `_review.text`.
            isolateForDisplay(_review.text),
            key: const Key('report-confirm-text'),
            textDirection:
                contentDirection(_review.text, Directionality.of(context)),
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          ..._fields(l10n, hosts),
          if (removals.isNotEmpty)
            Text(
              '${l10n.communityRemovedTitle}: ${[
                for (final e in removals.entries)
                  l10n.communityRemovalRow(categoryName(l10n, e.key), e.value),
              ].join(', ')}',
            ),
        ],
      ),
      AppNotice(message: l10n.communityTierNotice, icon: Icons.forum_outlined),
      CheckboxListTile(
        key: const Key('report-consent-box'),
        value: _consent,
        onChanged: (value) => setState(() => _consent = value ?? false),
        title: Text(l10n.communityConsentBox),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
      ),
      const SizedBox(height: 8),
      AppPrimaryButton(
        key: const Key('report-submit'),
        label: l10n.communitySubmit,
        icon: Icons.send_outlined,
        onPressed: _consent ? _submit : null,
      ),
      const SizedBox(height: 8),
      AppSecondaryButton(
        key: const Key('report-cancel'),
        label: l10n.communityCancel,
        onPressed: _back,
      ),
    ];
  }

  List<Widget> _submittedStep(AppLocalizations l10n) {
    final result = _result;
    if (result is SubmissionRefused) {
      return <Widget>[
        _stepHeading(l10n.communityRefusedTitle),
        AppNotice(
          key: const Key('report-refused'),
          message: refusalText(l10n, result.reason),
          icon: Icons.error_outline,
          emphasis: true,
        ),
        AppSecondaryButton(label: l10n.communityBack, onPressed: _back),
        const SizedBox(height: 8),
        AppSecondaryButton(
          key: const Key('report-home'),
          label: l10n.communityHome,
          onPressed: () => context.go('/home'),
        ),
      ];
    }
    final entry = (result! as SubmissionAccepted).entry;
    return <Widget>[
      if (_withdrawn) ...<Widget>[
        _stepHeading(l10n.communityWithdrawn),
        const SizedBox(key: Key('report-withdrawn')),
      ] else ...<Widget>[
        _stepHeading(l10n.communitySubmittedTitle),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: KeyedSubtree(
            key: const Key('report-submitted-tier'),
            child: TrustTierBadge(status: entry.record.status),
          ),
        ),
        const SizedBox(height: 12),
        Text(l10n.communitySubmittedBody),
        const SizedBox(height: 12),
        if (entry.duplicates.isNotEmpty)
          AppNotice(message: l10n.communityDuplicateNote),
        if (entry.flags.contains(AbuseFlag.highImpactHost))
          AppNotice(
            message: l10n.communityHeldNote,
            icon: Icons.pause_circle_outline,
          ),
        AppSecondaryButton(
          key: const Key('report-withdraw'),
          label: l10n.communityWithdraw,
          icon: Icons.delete_outline,
          onPressed: _withdraw,
        ),
        const SizedBox(height: 8),
      ],
      AppSecondaryButton(
        key: const Key('report-open-moderation'),
        label: l10n.communityOpenModeration,
        icon: Icons.fact_check_outlined,
        onPressed: () => context.push('/community/moderation'),
      ),
      const SizedBox(height: 8),
      AppPrimaryButton(
        key: const Key('report-home'),
        label: l10n.communityHome,
        icon: Icons.home_outlined,
        onPressed: () => context.go('/home'),
      ),
    ];
  }
}
