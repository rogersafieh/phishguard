// Feature 006, T672: the DEVELOPMENT-ONLY bilingual UI harness for the hidden
// scam-pattern engine, over SYNTHETIC rules.
//
// What it is: a way to see every engine outcome (unavailable, completed with
// findings, completed with none, incomplete) rendered in Hebrew (RTL, primary)
// and English (LTR), with the citation shown as plain, non-clickable text.
//
// What it is NOT: the T630 to T633 product screens, which stay gated by
// G-006-3 and G-006-5. It lives outside `lib/`, is started only with
// `flutter run -t dev/scam_intel_harness/main.dart`, and nothing in the app
// imports it (invariants_test.dart and scam_intel_harness_test.dart check).
// It makes no network request and stores nothing.

import 'package:flutter/material.dart';
import 'package:phishguard/domain/scam_intel/pack.dart';
import 'package:phishguard/domain/scam_intel/types.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';
import 'package:phishguard/features/evidence/evidence_section_card.dart';
import 'package:phishguard/l10n/app_localizations.dart';

import 'evidence_adapter.dart';
import 'harness_strings.dart';
import 'synthetic_pack.dart';

/// The harness application.
class ScamIntelHarnessApp extends StatefulWidget {
  /// Creates the harness; Hebrew first unless [initialLanguage] says `en`.
  const ScamIntelHarnessApp({
    super.key,
    this.initialLanguage = 'he',
    this.clock,
  });

  /// `he` or `en`.
  final String initialLanguage;

  /// The device clock, or null for the real one (tests pass a fixed date).
  final DateTime Function()? clock;

  @override
  State<ScamIntelHarnessApp> createState() => _ScamIntelHarnessAppState();
}

class _ScamIntelHarnessAppState extends State<ScamIntelHarnessApp> {
  late String _language = widget.initialLanguage;

  @override
  Widget build(BuildContext context) {
    final strings = HarnessStrings.of(_language);
    return MaterialApp(
      title: strings.appTitle,
      locale: Locale(strings.code),
      supportedLocales: const [Locale('he'), Locale('en')],
      // The app's delegates include the Material ones, and give the FR-27
      // section card its strings.
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
      ),
      home: HarnessScreen(
        strings: strings,
        onLanguage: (code) => setState(() => _language = code),
        clock: widget.clock,
      ),
    );
  }
}

/// The single harness screen.
class HarnessScreen extends StatefulWidget {
  /// Creates the screen.
  const HarnessScreen({
    required this.strings,
    required this.onLanguage,
    this.clock,
    super.key,
  });

  /// The interface strings.
  final HarnessStrings strings;

  /// Called with `he` or `en`.
  final ValueChanged<String> onLanguage;

  /// The device clock, or null for the real one.
  final DateTime Function()? clock;

  @override
  State<HarnessScreen> createState() => _HarnessScreenState();
}

class _HarnessScreenState extends State<HarnessScreen> {
  final _input = TextEditingController();
  final GlobalKey _resultKey = GlobalKey();
  HarnessOptions _options = const HarnessOptions();
  ScamCheckOutcome? _outcome;
  bool _emptyError = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _check() {
    final text = _input.text;
    setState(() {
      if (text.trim().isEmpty) {
        _emptyError = true;
        _outcome = null;
        return;
      }
      _emptyError = false;
      // An explicit user action is the only trigger (FR-26-01).
      _outcome = harnessEngine(_options, deviceClock: widget.clock).check(text);
    });
    // On a phone the result starts below the button, out of sight: bring its
    // top into view, or nothing would seem to happen.
    if (_outcome != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _resultKey.currentContext;
        if (ctx == null || !ctx.mounted) return;
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  /// Which link host parser a check with the current options uses.
  String get _parserLine {
    final t = widget.strings;
    if (!_options.hostParser) return t.hostParserOff;
    return harnessHostParser.$2 == HarnessHostParser.native
        ? t.hostParserNative
        : t.hostParserStandIn;
  }

  void _setOptions(HarnessOptions o) => setState(() {
    _options = o;
    _outcome = null;
  });

  String _sampleLabel(HarnessSample s) {
    final t = widget.strings;
    return switch (s) {
      HarnessSample.tierA => t.sampleTierA,
      HarnessSample.tierBHebrew => t.sampleTierBHebrew,
      HarnessSample.tierBArabic => t.sampleTierBArabic,
      HarnessSample.clauseMatch => t.sampleClauseMatch,
      HarnessSample.clauseBlocked => t.sampleClauseBlocked,
      HarnessSample.noMatch => t.sampleNoMatch,
      HarnessSample.tooLong => t.sampleTooLong,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.strings;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.appTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              container: true,
              child: Container(
                key: const Key('harness-banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.science_outlined,
                      semanticLabel: t.optionsLabel,
                      color: theme.colorScheme.onTertiaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t.banner,
                        style: TextStyle(
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(t.languageLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            SegmentedButton<String>(
              key: const Key('harness-language'),
              segments: const [
                // Each language is named in itself.
                ButtonSegment(
                  value: 'he',
                  label: Text('\u05E2\u05D1\u05E8\u05D9\u05EA'),
                ),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: {t.code},
              onSelectionChanged: (s) => widget.onLanguage(s.single),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('harness-input'),
              controller: _input,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: t.inputLabel,
                hintText: t.inputHint,
                errorText: _emptyError ? t.emptyInput : null,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text(t.samplesLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // Outlined buttons, not chips: a chip's label does not wrap,
                // so at 200% text a long one ran off a phone screen.
                for (final s in HarnessSample.values)
                  OutlinedButton(
                    key: ValueKey('sample-${s.name}'),
                    // Rounded corners, not a pill: a wrapped label would
                    // run into a pill's curved ends.
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(_sampleLabel(s)),
                    onPressed: () => setState(() {
                      _input.text = s.text;
                      _outcome = null;
                      _emptyError = false;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              key: const Key('harness-options'),
              title: Text(t.optionsLabel),
              children: [
                SwitchListTile(
                  key: const Key('opt-host-parser'),
                  title: Text(t.optHostParser),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_parserLine, key: const Key('host-parser-in-use')),
                      Text(t.optHostParserNote),
                    ],
                  ),
                  value: _options.hostParser,
                  onChanged: (v) => _setOptions(
                    HarnessOptions(
                      hostParser: v,
                      expiredClock: _options.expiredClock,
                      corruptPack: _options.corruptPack,
                    ),
                  ),
                ),
                SwitchListTile(
                  key: const Key('opt-expired-clock'),
                  title: Text(t.optExpiredClock),
                  value: _options.expiredClock,
                  onChanged: (v) => _setOptions(
                    HarnessOptions(
                      hostParser: _options.hostParser,
                      expiredClock: v,
                      corruptPack: _options.corruptPack,
                    ),
                  ),
                ),
                SwitchListTile(
                  key: const Key('opt-corrupt-pack'),
                  title: Text(t.optCorruptPack),
                  value: _options.corruptPack,
                  onChanged: (v) => _setOptions(
                    HarnessOptions(
                      hostParser: _options.hostParser,
                      expiredClock: _options.expiredClock,
                      corruptPack: v,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('harness-check'),
              onPressed: _check,
              // A long label (or 200% text) wraps: keep it centred, with
              // room above and below, instead of pressed against the edges.
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
              ),
              child: Text(t.checkButton, textAlign: TextAlign.center),
            ),
            if (_outcome case final outcome?) ...[
              const SizedBox(height: 16),
              HarnessResultView(
                key: _resultKey,
                outcome: outcome,
                strings: t,
                hostParserLine: _parserLine,
              ),
              // FR-27 (T718): the same outcome as a section of "What the
              // checks found", through the app's card. Synthetic, so the card
              // is headed by the synthetic label.
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  t.evidencePreviewHeading,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              EvidenceSectionCard(
                section: HarnessResultView(
                  outcome: outcome,
                  strings: t,
                ).evidenceSection(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Renders one engine outcome. Every branch is explicit; there is no
/// fall-through to a "no match" wording.
class HarnessResultView extends StatelessWidget {
  /// Creates the view.
  const HarnessResultView({
    required this.outcome,
    required this.strings,
    this.hostParserLine,
    super.key,
  });

  /// The outcome to render.
  final ScamCheckOutcome outcome;

  /// The interface strings.
  final HarnessStrings strings;

  /// Which link host parser the check used, shown with the report.
  final String? hostParserLine;

  @override
  Widget build(BuildContext context) {
    final t = strings;
    return switch (outcome) {
      ScamCheckUnavailable(:final reason) => _StatusCard(
        key: const Key('result-unavailable'),
        icon: Icons.block,
        title: t.unavailableTitle,
        lines: [_reason(reason), t.unavailableNote],
      ),
      final ScamCheckCompleted c => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c.noDocumentedPatternFound)
            _StatusCard(
              key: const Key('result-none'),
              icon: Icons.search_off,
              title: t.noneTitle,
              lines: [t.noneBody],
            )
          else
            ..._findings(context, c.findings),
          ..._report(context, c),
        ],
      ),
      final ScamCheckIncomplete i => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusCard(
            key: const Key('result-incomplete'),
            icon: Icons.warning_amber_outlined,
            title: t.incompleteTitle,
            lines: [t.incompleteBody],
          ),
          ..._findings(context, i.findings),
          ..._report(context, i),
        ],
      ),
    };
  }

  /// This outcome as an FR-27 section (development preview, synthetic).
  CheckSection evidenceSection() => syntheticEvidenceSection(
    strings: strings,
    outcome: outcome,
    reasonText: _reason,
    limitationText: _limitation,
    matchedText: (m) => '${_kind(m.kind)}: ${_matchedValue(m)}',
    dateText: isoDate,
  );

  String _reason(UnavailableReason r) => switch (r) {
    UnavailableReason.emptyPack => strings.reasonEmptyPack,
    UnavailableReason.invalidPack => strings.reasonInvalidPack,
    UnavailableReason.unsupportedSchema => strings.reasonUnsupportedSchema,
    UnavailableReason.syntheticPackInProduction =>
      strings.reasonSyntheticInProduction,
    UnavailableReason.allRulesExpired => strings.reasonAllRulesExpired,
    UnavailableReason.clockUnavailable => strings.reasonClockUnavailable,
  };

  String _limitation(CoverageLimitation l) => switch (l) {
    RulesNotApplied(:final count) => strings.limRulesNotApplied(count),
    ClockBehindPackBuild() => strings.limClockBehindPackBuild,
    ClockBehindTrustedTime() => strings.limClockBehindTrustedTime,
    ArabicCoverageLimited() => strings.limArabicCoverageLimited,
    LanguageNotCovered(:final language) => strings.limLanguageNotCovered(
      _languageName(language),
    ),
    HostParserUnavailable() => strings.limHostParserUnavailable,
    InputTruncated() => strings.limInputTruncated,
    LinkCandidatesTruncated() => strings.limLinkCandidatesTruncated,
    PhoneCandidatesTruncated() => strings.limPhoneCandidatesTruncated,
    TokensClamped() => strings.limTokensClamped,
    NoExaminableText() => strings.limNoExaminableText,
  };

  String _languageName(DetectionLanguage l) => switch (l) {
    DetectionLanguage.hebrew => strings.langHebrew,
    DetectionLanguage.arabic => strings.langArabic,
    DetectionLanguage.english => strings.langEnglish,
  };

  /// A matched feature in words. Structural features are a fixed set, so
  /// they are worded; a lexicon is shown by its display name, never its id;
  /// an artefact (host, phone, phrase) is the published value itself.
  String _matchedValue(MatchedFeature m) {
    if (m.kind == MatchedKind.lexicon) {
      return strings.lexiconNames[m.label] ?? strings.lexiconUnnamed;
    }
    if (m.kind != MatchedKind.structural) return m.label;
    for (final f in StructuralFeature.values) {
      if (f.code == m.label) {
        return switch (f) {
          StructuralFeature.hasLink => strings.featLink,
          StructuralFeature.hasPhone => strings.featPhone,
          StructuralFeature.hasAmount => strings.featAmount,
          StructuralFeature.hasHebrew => strings.featHebrew,
          StructuralFeature.hasArabic => strings.featArabic,
          StructuralFeature.hasLatin => strings.featLatin,
        };
      }
    }
    return m.label;
  }

  String _kind(MatchedKind k) => switch (k) {
    MatchedKind.hostname => strings.kindHostname,
    MatchedKind.phone => strings.kindPhone,
    MatchedKind.phrase => strings.kindPhrase,
    MatchedKind.lexicon => strings.kindLexicon,
    MatchedKind.structural => strings.kindStructural,
  };

  List<Widget> _findings(BuildContext context, List<Finding> findings) {
    final theme = Theme.of(context);
    final out = <Widget>[];
    for (final tier in Tier.values) {
      final inTier = [
        for (final f in findings)
          if (f.tier == tier) f,
      ];
      if (inTier.isEmpty) continue;
      final a = tier == Tier.campaignEvidence;
      out.add(
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              key: ValueKey('tier-${tier.letter}'),
              children: [
                // The tier is carried by the word and the icon, never by
                // colour alone (FR-26-17).
                Icon(
                  a ? Icons.campaign_outlined : Icons.rule,
                  semanticLabel: a ? strings.tierA : strings.tierB,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${a ? strings.tierA : strings.tierB} \u00B7 '
                    '${a ? strings.tierATitle : strings.tierBTitle}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      for (final f in inTier) {
        out.add(_FindingCard(finding: f, view: this));
      }
    }
    return out;
  }

  List<Widget> _report(BuildContext context, ScamCheckReport r) {
    final theme = Theme.of(context);
    final languages = r.languagesExamined.isEmpty
        ? strings.langNone
        : [
            for (final l in DetectionLanguage.values)
              if (r.languagesExamined.contains(l)) _languageName(l),
          ].join(', ');
    return [
      if (r.limitations.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(strings.limitationsLabel, style: theme.textTheme.titleSmall),
        for (final l in r.limitations)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('\u2022 ${_limitation(l)}'),
          ),
      ],
      const SizedBox(height: 12),
      Text(
        strings.languagesFound(languages),
        key: const Key('result-languages'),
      ),
      const SizedBox(height: 4),
      Text(
        strings.packInfo(
          r.pack.packVersion,
          isoDate(r.pack.buildDate),
          r.pack.applicableRuleCount,
          r.pack.ruleCount,
        ),
        key: const Key('result-pack'),
        style: theme.textTheme.bodySmall,
      ),
      Text(
        [
          strings.evaluatedOn(isoDate(r.time.evaluatedOn)),
          if (!r.time.deviceClockAccepted) strings.clockFloorNote,
        ].join(' '),
        key: const Key('result-time'),
        style: theme.textTheme.bodySmall,
      ),
      if (hostParserLine case final line?)
        Text(
          line,
          key: const Key('result-host-parser'),
          style: theme.textTheme.bodySmall,
        ),
    ];
  }
}

class _FindingCard extends StatelessWidget {
  const _FindingCard({required this.finding, required this.view});

  final Finding finding;
  final HarnessResultView view;

  @override
  Widget build(BuildContext context) {
    final t = view.strings;
    final f = finding;
    final theme = Theme.of(context);
    final publisher = f.citations.isEmpty ? '' : f.citations.first.publisher;
    return Card(
      key: ValueKey('finding-${f.ruleId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              f.tier == Tier.campaignEvidence
                  ? t.tierAExplain(publisher)
                  : t.tierBExplain(publisher),
            ),
            if (f.campaign case final campaign?)
              _KeyValue(
                label: t.campaignLabel,
                value: t.campaignNames[campaign] ?? t.campaignUnnamed,
              ),
            const SizedBox(height: 8),
            Text(t.matchedLabel, style: theme.textTheme.labelLarge),
            for (final m in f.matched)
              Text('\u2022 ${view._kind(m.kind)}: ${view._matchedValue(m)}'),
            if (f.distinguishing case final d?)
              _KeyValue(label: t.distinguishingLabel, value: d),
            const Divider(),
            for (final c in f.citations) ...[
              _KeyValue(label: t.sourceLabel, value: c.publisher),
              _KeyValue(label: t.titleLabel, value: c.title),
              _KeyValue(label: t.publishedLabel, value: isoDate(c.publishedOn)),
              // Plain text: the citation is never a tappable link (D-006-3).
              _KeyValue(
                key: ValueKey('citation-url-${f.ruleId}'),
                label: t.addressLabel,
                value: c.url,
              ),
            ],
            _KeyValue(label: t.reviewDueLabel, value: isoDate(f.reviewDue)),
          ],
        ),
      ),
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text('$label: $value'),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.lines,
    super.key,
  });

  final IconData icon;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Row(
                children: [
                  Icon(icon, semanticLabel: title),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
            ),
            for (final l in lines)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(l)),
          ],
        ),
      ),
    );
  }
}

/// A UTC date as `YYYY-MM-DD` (unambiguous in both interface languages).
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
