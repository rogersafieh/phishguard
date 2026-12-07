// Feature 006, T672: the development harness's own interface strings, Hebrew
// first and English. DEVELOPMENT ONLY: this is not the T616 wording module,
// and none of these strings ships in the app. They follow FR-26-04 all the
// same (no assertion of safe, malicious, verified, confirmed or fraudulent in
// the harness's own voice; no risk level), and the wording test enumerates
// every string through [HarnessStrings.enumerate].
//
// Hebrew text is stored as escapes (the project keeps bidirectional text out of
// Dart source); the English table beside it gives the meaning of each entry.

// The escaped Hebrew makes long lines unavoidable.
// ignore_for_file: lines_longer_than_80_chars

/// The interface strings of one language.
final class HarnessStrings {
  const HarnessStrings._({
    required this.code,
    required this.appTitle,
    required this.banner,
    required this.languageLabel,
    required this.inputLabel,
    required this.inputHint,
    required this.samplesLabel,
    required this.sampleTierA,
    required this.sampleTierBHebrew,
    required this.sampleTierBArabic,
    required this.sampleClauseMatch,
    required this.sampleClauseBlocked,
    required this.sampleNoMatch,
    required this.sampleTooLong,
    required this.checkButton,
    required this.emptyInput,
    required this.optionsLabel,
    required this.optHostParser,
    required this.optHostParserNote,
    required this.hostParserNative,
    required this.hostParserStandIn,
    required this.hostParserOff,
    required this.optExpiredClock,
    required this.optCorruptPack,
    required this.unavailableTitle,
    required this.unavailableNote,
    required this.reasonEmptyPack,
    required this.reasonInvalidPack,
    required this.reasonUnsupportedSchema,
    required this.reasonSyntheticInProduction,
    required this.reasonAllRulesExpired,
    required this.reasonClockUnavailable,
    required this.tierA,
    required this.tierB,
    required this.tierATitle,
    required this.tierAExplain,
    required this.tierBTitle,
    required this.tierBExplain,
    required this.campaignLabel,
    required this.matchedLabel,
    required this.kindHostname,
    required this.kindPhone,
    required this.kindPhrase,
    required this.kindLexicon,
    required this.kindStructural,
    required this.featLink,
    required this.featPhone,
    required this.featAmount,
    required this.featHebrew,
    required this.featArabic,
    required this.featLatin,
    required this.lexiconNames,
    required this.lexiconUnnamed,
    required this.campaignNames,
    required this.campaignUnnamed,
    required this.distinguishingLabel,
    required this.sourceLabel,
    required this.titleLabel,
    required this.publishedLabel,
    required this.addressLabel,
    required this.reviewDueLabel,
    required this.noneTitle,
    required this.noneBody,
    required this.incompleteTitle,
    required this.incompleteBody,
    required this.limitationsLabel,
    required this.limRulesNotApplied,
    required this.limClockBehindPackBuild,
    required this.limClockBehindTrustedTime,
    required this.limArabicCoverageLimited,
    required this.limLanguageNotCovered,
    required this.limHostParserUnavailable,
    required this.limInputTruncated,
    required this.limLinkCandidatesTruncated,
    required this.limPhoneCandidatesTruncated,
    required this.limTokensClamped,
    required this.limNoExaminableText,
    required this.languagesFound,
    required this.langHebrew,
    required this.langArabic,
    required this.langEnglish,
    required this.langNone,
    required this.packInfo,
    required this.evaluatedOn,
    required this.clockFloorNote,
    required this.evidencePreviewHeading,
    required this.evidenceSectionTitle,
    required this.evidenceScope,
    required this.evidenceRanOnDevice,
  });

  /// The language code (`he` or `en`).
  final String code;

  final String appTitle;
  final String banner;
  final String languageLabel;
  final String inputLabel;
  final String inputHint;
  final String samplesLabel;
  final String sampleTierA;
  final String sampleTierBHebrew;
  final String sampleTierBArabic;
  final String sampleClauseMatch;
  final String sampleClauseBlocked;
  final String sampleNoMatch;
  final String sampleTooLong;
  final String checkButton;
  final String emptyInput;
  final String optionsLabel;
  final String optHostParser;
  final String optHostParserNote;
  final String hostParserNative;
  final String hostParserStandIn;
  final String hostParserOff;
  final String optExpiredClock;
  final String optCorruptPack;
  final String unavailableTitle;
  final String unavailableNote;
  final String reasonEmptyPack;
  final String reasonInvalidPack;
  final String reasonUnsupportedSchema;
  final String reasonSyntheticInProduction;
  final String reasonAllRulesExpired;
  final String reasonClockUnavailable;
  final String tierA;
  final String tierB;
  final String tierATitle;
  final String Function(String publisher) tierAExplain;
  final String tierBTitle;
  final String Function(String publisher) tierBExplain;
  final String campaignLabel;
  final String matchedLabel;
  final String kindHostname;
  final String kindPhone;
  final String kindPhrase;
  final String kindLexicon;
  final String kindStructural;
  final String featLink;
  final String featPhone;
  final String featAmount;
  final String featHebrew;
  final String featArabic;
  final String featLatin;

  /// Display names of the synthetic pack's lexicons, by lexicon id. An id is
  /// an internal identifier and is never shown.
  final Map<String, String> lexiconNames;

  /// For a lexicon without a display name (never its id).
  final String lexiconUnnamed;

  /// Display names of the synthetic pack's campaigns, by campaign id.
  final Map<String, String> campaignNames;

  /// For a campaign without a display name (never its id).
  final String campaignUnnamed;
  final String distinguishingLabel;
  final String sourceLabel;
  final String titleLabel;
  final String publishedLabel;
  final String addressLabel;
  final String reviewDueLabel;
  final String noneTitle;
  final String noneBody;
  final String incompleteTitle;
  final String incompleteBody;
  final String limitationsLabel;
  final String Function(int count) limRulesNotApplied;
  final String limClockBehindPackBuild;
  final String limClockBehindTrustedTime;
  final String limArabicCoverageLimited;
  final String Function(String language) limLanguageNotCovered;
  final String limHostParserUnavailable;
  final String limInputTruncated;
  final String limLinkCandidatesTruncated;
  final String limPhoneCandidatesTruncated;
  final String limTokensClamped;
  final String limNoExaminableText;
  final String Function(String list) languagesFound;
  final String langHebrew;
  final String langArabic;
  final String langEnglish;
  final String langNone;
  final String Function(String version, String date, int applied, int total)
  packInfo;
  final String Function(String date) evaluatedOn;
  final String clockFloorNote;

  // FR-27 development preview of the evidence summary section.
  final String evidencePreviewHeading;
  final String evidenceSectionTitle;
  final String evidenceScope;
  final String evidenceRanOnDevice;

  /// Keys whose text may contain a prohibited word because it is an accurate
  /// NEGATION (FR-26-04, first permitted family).
  static const negationKeys = {'noneBody'};

  /// Keys whose text may contain a prohibited word because it ATTRIBUTES a
  /// description to a named source (FR-26-04, second permitted family). The
  /// harness has none today; the family is listed so the test enforces it.
  static const attributedKeys = <String>{};

  /// Every string, templates rendered with placeholder arguments, by key.
  Map<String, String> enumerate() => {
    'appTitle': appTitle,
    'banner': banner,
    'languageLabel': languageLabel,
    'inputLabel': inputLabel,
    'inputHint': inputHint,
    'samplesLabel': samplesLabel,
    'sampleTierA': sampleTierA,
    'sampleTierBHebrew': sampleTierBHebrew,
    'sampleTierBArabic': sampleTierBArabic,
    'sampleClauseMatch': sampleClauseMatch,
    'sampleClauseBlocked': sampleClauseBlocked,
    'sampleNoMatch': sampleNoMatch,
    'sampleTooLong': sampleTooLong,
    'checkButton': checkButton,
    'emptyInput': emptyInput,
    'optionsLabel': optionsLabel,
    'optHostParser': optHostParser,
    'optHostParserNote': optHostParserNote,
    'hostParserNative': hostParserNative,
    'hostParserStandIn': hostParserStandIn,
    'hostParserOff': hostParserOff,
    'optExpiredClock': optExpiredClock,
    'optCorruptPack': optCorruptPack,
    'unavailableTitle': unavailableTitle,
    'unavailableNote': unavailableNote,
    'reasonEmptyPack': reasonEmptyPack,
    'reasonInvalidPack': reasonInvalidPack,
    'reasonUnsupportedSchema': reasonUnsupportedSchema,
    'reasonSyntheticInProduction': reasonSyntheticInProduction,
    'reasonAllRulesExpired': reasonAllRulesExpired,
    'reasonClockUnavailable': reasonClockUnavailable,
    'tierA': tierA,
    'tierB': tierB,
    'tierATitle': tierATitle,
    'tierAExplain': tierAExplain('P'),
    'tierBTitle': tierBTitle,
    'tierBExplain': tierBExplain('P'),
    'campaignLabel': campaignLabel,
    'matchedLabel': matchedLabel,
    'kindHostname': kindHostname,
    'kindPhone': kindPhone,
    'kindPhrase': kindPhrase,
    'kindLexicon': kindLexicon,
    'kindStructural': kindStructural,
    'featLink': featLink,
    'featPhone': featPhone,
    'featAmount': featAmount,
    'featHebrew': featHebrew,
    'featArabic': featArabic,
    'featLatin': featLatin,
    for (final e in lexiconNames.entries) 'lexicon:${e.key}': e.value,
    'lexiconUnnamed': lexiconUnnamed,
    for (final e in campaignNames.entries) 'campaign:${e.key}': e.value,
    'campaignUnnamed': campaignUnnamed,
    'distinguishingLabel': distinguishingLabel,
    'sourceLabel': sourceLabel,
    'titleLabel': titleLabel,
    'publishedLabel': publishedLabel,
    'addressLabel': addressLabel,
    'reviewDueLabel': reviewDueLabel,
    'noneTitle': noneTitle,
    'noneBody': noneBody,
    'incompleteTitle': incompleteTitle,
    'incompleteBody': incompleteBody,
    'limitationsLabel': limitationsLabel,
    'limRulesNotApplied': limRulesNotApplied(3),
    'limClockBehindPackBuild': limClockBehindPackBuild,
    'limClockBehindTrustedTime': limClockBehindTrustedTime,
    'limArabicCoverageLimited': limArabicCoverageLimited,
    'limLanguageNotCovered': limLanguageNotCovered('L'),
    'limHostParserUnavailable': limHostParserUnavailable,
    'limInputTruncated': limInputTruncated,
    'limLinkCandidatesTruncated': limLinkCandidatesTruncated,
    'limPhoneCandidatesTruncated': limPhoneCandidatesTruncated,
    'limTokensClamped': limTokensClamped,
    'limNoExaminableText': limNoExaminableText,
    'languagesFound': languagesFound('L'),
    'langHebrew': langHebrew,
    'langArabic': langArabic,
    'langEnglish': langEnglish,
    'langNone': langNone,
    'packInfo': packInfo('v', 'd', 1, 2),
    'evaluatedOn': evaluatedOn('d'),
    'clockFloorNote': clockFloorNote,
    'evidencePreviewHeading': evidencePreviewHeading,
    'evidenceSectionTitle': evidenceSectionTitle,
    'evidenceScope': evidenceScope,
    'evidenceRanOnDevice': evidenceRanOnDevice,
  };

  /// English.
  static final HarnessStrings en = HarnessStrings._(
    code: 'en',
    appTitle: 'Scam patterns: development harness',
    banner:
        'Development harness. Synthetic rules only; they describe no '
        'published campaign. Not part of the app.',
    languageLabel: 'Interface language',
    inputLabel: 'Message text (synthetic samples only)',
    inputHint: 'Paste or type a synthetic message',
    samplesLabel: 'Synthetic samples',
    sampleTierA: 'Published host (tier A)',
    sampleTierBHebrew: 'Hebrew pattern (tier B)',
    sampleTierBArabic: 'Arabic pattern (tier B)',
    sampleClauseMatch: 'Request in one sentence, warning in another',
    sampleClauseBlocked: 'Warning in the same sentence',
    sampleNoMatch: 'No documented pattern',
    sampleTooLong: 'Over-long text (cut)',
    checkButton: 'Check against the synthetic patterns (on this device)',
    emptyInput: 'Enter a message first.',
    optionsLabel: 'Development options',
    optHostParser: 'Link host parser',
    optHostParserNote:
        'Off: link hosts cannot be examined, and the result says so.',
    hostParserNative: "Link host parser in use: the app's own (ada, native).",
    hostParserStandIn: "Link host parser in use: a development stand-in (the app's own runs on Android only).",
    hostParserOff: 'Link host parser: off.',
    optExpiredClock: "Simulate a date after every rule's review date",
    optCorruptPack: 'Simulate a damaged rule pack (hash mismatch)',
    unavailableTitle: 'The check could not be made',
    unavailableNote: 'This is not a result about the message.',
    reasonEmptyPack: 'The rule pack holds no rules.',
    reasonInvalidPack:
        'The rule pack failed its integrity or validation checks.',
    reasonUnsupportedSchema: "The rule pack's format is not supported.",
    reasonSyntheticInProduction:
        'A synthetic pack cannot be used outside development.',
    reasonAllRulesExpired:
        'Every rule is past its review date, so none was applied.',
    reasonClockUnavailable: 'The device date could not be read.',
    tierA: 'Tier A',
    tierB: 'Tier B',
    tierATitle: 'Appears in a publication about a documented campaign',
    tierAExplain: (p) =>
        'This item appears in a publication by $p. That is not a finding '
        'about who sent this message.',
    tierBTitle: 'Matches a documented pattern',
    tierBExplain: (p) =>
        'The message matches a combination of features described in a '
        'publication by $p. A match is not proof.',
    campaignLabel: 'Campaign',
    matchedLabel: 'What matched',
    kindHostname: 'Link host',
    kindPhone: 'Phone number',
    kindPhrase: 'Exact phrase',
    kindLexicon: 'Described wording',
    kindStructural: 'Message structure',
    featLink: 'contains a link',
    featPhone: 'contains a phone number',
    featAmount: 'contains an amount of money',
    featHebrew: 'contains Hebrew text',
    featArabic: 'contains Arabic text',
    featLatin: 'contains Latin letters',
    lexiconNames: const {
      'syn_pay_demand': 'a demand for payment (synthetic list)',
      'syn_pay_demand_ar': 'a demand for payment (synthetic list)',
      'syn_voice': 'naming a bank (synthetic list)',
      'syn_request': 'a request to send a code (synthetic list)',
      'syn_never': 'a "we will never ask" notice (synthetic list)',
    },
    lexiconUnnamed: 'wording the cited publication describes',
    campaignNames: const {
      'synthetic-parcel-campaign':
          'a synthetic parcel-delivery campaign (development only)',
    },
    campaignUnnamed: 'a campaign named in the cited publication',
    distinguishingLabel:
        'What separates the pattern from ordinary messages (per the rule)',
    sourceLabel: 'Source',
    titleLabel: 'Title',
    publishedLabel: 'Published',
    addressLabel: 'Address (not a link)',
    reviewDueLabel: 'Rule review due',
    noneTitle: 'No documented pattern was found',
    noneBody:
        'This does not mean the message is safe. Only the patterns in this '
        'pack were checked.',
    incompleteTitle: 'Part of the message could not be examined',
    incompleteBody:
        'Any finding shown stands, but nothing can be concluded from the '
        'absence of a finding.',
    limitationsLabel: 'What this check could not cover',
    limRulesNotApplied: (n) =>
        '$n rules were not applied because their review is overdue.',
    limClockBehindPackBuild:
        "The device date is earlier than the pack's build date; the build "
        'date was used.',
    limClockBehindTrustedTime:
        'The device date is earlier than a date already seen; the later '
        'date was used.',
    limArabicCoverageLimited:
        'The message contains Arabic, but no applicable rule covers Arabic.',
    limLanguageNotCovered: (l) =>
        'The message contains $l, but no applicable rule covers it.',
    limHostParserUnavailable:
        'Link hosts could not be examined on this device.',
    limInputTruncated:
        'The message was longer than the limit; the rest was not examined.',
    limLinkCandidatesTruncated: 'There were more links than are examined.',
    limPhoneCandidatesTruncated:
        'There were more phone numbers than are examined.',
    limTokensClamped: 'Some very long words were cut before examination.',
    limNoExaminableText:
        'The message has no letters, so only published items could be '
        'compared.',
    languagesFound: (l) =>
        'Message languages found: $l. The rules cover Hebrew, Arabic and '
        'English message content; the interface language is separate.',
    langHebrew: 'Hebrew',
    langArabic: 'Arabic',
    langEnglish: 'English',
    langNone: 'none',
    packInfo: (v, d, a, t) =>
        'Synthetic pack $v, built $d; $a of $t rules applied.',
    evaluatedOn: (d) => 'Rules judged against $d.',
    clockFloorNote: '(A lower bound later than the device date was used.)',
    evidencePreviewHeading: 'How this check would appear in "What the checks found" (development preview)',
    evidenceSectionTitle: 'Scam-pattern check (synthetic rules)',
    evidenceScope: 'Compares the text with documented scam patterns from a synthetic rule list. It does not open links and sends nothing.',
    evidenceRanOnDevice: 'On this device, with no network request',
  );

  /// Hebrew (primary).
  static final HarnessStrings he = HarnessStrings._(
    code: 'he',
    appTitle: '\u05D3\u05E4\u05D5\u05E1\u05D9 \u05D4\u05D5\u05E0\u05D0\u05D4: \u05E1\u05D1\u05D9\u05D1\u05EA \u05E4\u05D9\u05EA\u05D5\u05D7',
    banner: '\u05E1\u05D1\u05D9\u05D1\u05EA \u05E4\u05D9\u05EA\u05D5\u05D7. \u05DB\u05DC\u05DC\u05D9\u05DD \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05D9\u05DD \u05D1\u05DC\u05D1\u05D3, \u05E9\u05D0\u05D9\u05E0\u05DD \u05DE\u05EA\u05D0\u05E8\u05D9\u05DD \u05E7\u05DE\u05E4\u05D9\u05D9\u05DF \u05E9\u05E4\u05D5\u05E8\u05E1\u05DD. \u05DC\u05D0 \u05D7\u05DC\u05E7 \u05DE\u05D4\u05D0\u05E4\u05DC\u05D9\u05E7\u05E6\u05D9\u05D4.',
    languageLabel: '\u05E9\u05E4\u05EA \u05D4\u05DE\u05DE\u05E9\u05E7',
    inputLabel: '\u05D8\u05E7\u05E1\u05D8 \u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 (\u05D3\u05D5\u05D2\u05DE\u05D0\u05D5\u05EA \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05D5\u05EA \u05D1\u05DC\u05D1\u05D3)',
    inputHint: '\u05D4\u05D3\u05D1\u05D9\u05E7\u05D5 \u05D0\u05D5 \u05D4\u05E7\u05DC\u05D9\u05D3\u05D5 \u05D4\u05D5\u05D3\u05E2\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA',
    samplesLabel: '\u05D3\u05D5\u05D2\u05DE\u05D0\u05D5\u05EA \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05D5\u05EA',
    sampleTierA: '\u05DB\u05EA\u05D5\u05D1\u05EA \u05E9\u05E4\u05D5\u05E8\u05E1\u05DE\u05D4 (\u05E8\u05DE\u05D4 A)',
    sampleTierBHebrew: '\u05D3\u05E4\u05D5\u05E1 \u05D1\u05E2\u05D1\u05E8\u05D9\u05EA (\u05E8\u05DE\u05D4 B)',
    sampleTierBArabic: '\u05D3\u05E4\u05D5\u05E1 \u05D1\u05E2\u05E8\u05D1\u05D9\u05EA (\u05E8\u05DE\u05D4 B)',
    sampleClauseMatch: '\u05D1\u05E7\u05E9\u05D4 \u05D1\u05DE\u05E9\u05E4\u05D8 \u05D0\u05D7\u05D3, \u05D0\u05D6\u05D4\u05E8\u05D4 \u05D1\u05DE\u05E9\u05E4\u05D8 \u05D0\u05D7\u05E8',
    sampleClauseBlocked: '\u05D0\u05D6\u05D4\u05E8\u05D4 \u05D1\u05D0\u05D5\u05EA\u05D5 \u05DE\u05E9\u05E4\u05D8',
    sampleNoMatch: '\u05DC\u05DC\u05D0 \u05D3\u05E4\u05D5\u05E1 \u05DE\u05EA\u05D5\u05E2\u05D3',
    sampleTooLong: '\u05D8\u05E7\u05E1\u05D8 \u05D0\u05E8\u05D5\u05DA \u05DE\u05D3\u05D9 (\u05E0\u05D7\u05EA\u05DA)',
    checkButton: '\u05D1\u05D3\u05D9\u05E7\u05D4 \u05DE\u05D5\u05DC \u05D4\u05D3\u05E4\u05D5\u05E1\u05D9\u05DD \u05D4\u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05D9\u05DD (\u05D1\u05DE\u05DB\u05E9\u05D9\u05E8)',
    emptyInput: '\u05D9\u05E9 \u05DC\u05D4\u05D6\u05D9\u05DF \u05D4\u05D5\u05D3\u05E2\u05D4 \u05EA\u05D7\u05D9\u05DC\u05D4.',
    optionsLabel: '\u05D0\u05E4\u05E9\u05E8\u05D5\u05D9\u05D5\u05EA \u05E4\u05D9\u05EA\u05D5\u05D7',
    optHostParser: '\u05DE\u05E4\u05E2\u05E0\u05D7 \u05DB\u05EA\u05D5\u05D1\u05D5\u05EA \u05DC\u05E7\u05D9\u05E9\u05D5\u05E8\u05D9\u05DD',
    optHostParserNote: '\u05DB\u05D1\u05D5\u05D9: \u05DC\u05D0 \u05E0\u05D9\u05EA\u05DF \u05DC\u05D1\u05D3\u05D5\u05E7 \u05E9\u05DE\u05D5\u05EA \u05DE\u05D0\u05E8\u05D7\u05D9\u05DD \u05D1\u05E7\u05D9\u05E9\u05D5\u05E8\u05D9\u05DD, \u05D5\u05D4\u05EA\u05D5\u05E6\u05D0\u05D4 \u05DE\u05E6\u05D9\u05D9\u05E0\u05EA \u05D6\u05D0\u05EA.',
    hostParserNative: '\u05DE\u05E4\u05E2\u05E0\u05D7 \u05D4\u05DB\u05EA\u05D5\u05D1\u05D5\u05EA \u05D1\u05E9\u05D9\u05DE\u05D5\u05E9: \u05E9\u05DC \u05D4\u05D0\u05E4\u05DC\u05D9\u05E7\u05E6\u05D9\u05D4 (ada, \u05DE\u05E7\u05D5\u05DE\u05D9).',
    hostParserStandIn: '\u05DE\u05E4\u05E2\u05E0\u05D7 \u05D4\u05DB\u05EA\u05D5\u05D1\u05D5\u05EA \u05D1\u05E9\u05D9\u05DE\u05D5\u05E9: \u05EA\u05D7\u05DC\u05D9\u05E3 \u05DC\u05E4\u05D9\u05EA\u05D5\u05D7 (\u05D4\u05DE\u05E4\u05E2\u05E0\u05D7 \u05E9\u05DC \u05D4\u05D0\u05E4\u05DC\u05D9\u05E7\u05E6\u05D9\u05D4 \u05E4\u05D5\u05E2\u05DC \u05E8\u05E7 \u05D1\u05D0\u05E0\u05D3\u05E8\u05D5\u05D0\u05D9\u05D3).',
    hostParserOff: '\u05DE\u05E4\u05E2\u05E0\u05D7 \u05D4\u05DB\u05EA\u05D5\u05D1\u05D5\u05EA: \u05DB\u05D1\u05D5\u05D9.',
    optExpiredClock: '\u05D4\u05D3\u05DE\u05D9\u05D9\u05EA \u05EA\u05D0\u05E8\u05D9\u05DA \u05D0\u05D7\u05E8\u05D9 \u05DE\u05D5\u05E2\u05D3 \u05D4\u05D1\u05D3\u05D9\u05E7\u05D4 \u05E9\u05DC \u05DB\u05DC \u05D4\u05DB\u05DC\u05DC\u05D9\u05DD',
    optCorruptPack: '\u05D4\u05D3\u05DE\u05D9\u05D9\u05EA \u05D7\u05D1\u05D9\u05DC\u05EA \u05DB\u05DC\u05DC\u05D9\u05DD \u05E4\u05D2\u05D5\u05DE\u05D4 (\u05D8\u05D1\u05D9\u05E2\u05EA \u05D0\u05E6\u05D1\u05E2 \u05DC\u05D0 \u05EA\u05D5\u05D0\u05DE\u05EA)',
    unavailableTitle: '\u05DC\u05D0 \u05E0\u05D9\u05EA\u05DF \u05D4\u05D9\u05D4 \u05DC\u05D1\u05E6\u05E2 \u05D0\u05EA \u05D4\u05D1\u05D3\u05D9\u05E7\u05D4',
    unavailableNote: '\u05D6\u05D5 \u05D0\u05D9\u05E0\u05D4 \u05EA\u05D5\u05E6\u05D0\u05D4 \u05DC\u05D2\u05D1\u05D9 \u05D4\u05D4\u05D5\u05D3\u05E2\u05D4.',
    reasonEmptyPack: '\u05D1\u05D7\u05D1\u05D9\u05DC\u05EA \u05D4\u05DB\u05DC\u05DC\u05D9\u05DD \u05D0\u05D9\u05DF \u05DB\u05DC\u05DC\u05D9\u05DD.',
    reasonInvalidPack: '\u05D7\u05D1\u05D9\u05DC\u05EA \u05D4\u05DB\u05DC\u05DC\u05D9\u05DD \u05DC\u05D0 \u05E2\u05D1\u05E8\u05D4 \u05D0\u05EA \u05D1\u05D3\u05D9\u05E7\u05D5\u05EA \u05D4\u05E9\u05DC\u05DE\u05D5\u05EA \u05D0\u05D5 \u05D4\u05EA\u05E7\u05D9\u05E0\u05D5\u05EA.',
    reasonUnsupportedSchema: '\u05EA\u05D1\u05E0\u05D9\u05EA \u05D7\u05D1\u05D9\u05DC\u05EA \u05D4\u05DB\u05DC\u05DC\u05D9\u05DD \u05D0\u05D9\u05E0\u05D4 \u05E0\u05EA\u05DE\u05DB\u05EA.',
    reasonSyntheticInProduction: '\u05DC\u05D0 \u05E0\u05D9\u05EA\u05DF \u05DC\u05D4\u05E9\u05EA\u05DE\u05E9 \u05D1\u05D7\u05D1\u05D9\u05DC\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA \u05DE\u05D7\u05D5\u05E5 \u05DC\u05E4\u05D9\u05EA\u05D5\u05D7.',
    reasonAllRulesExpired: '\u05DE\u05D5\u05E2\u05D3 \u05D4\u05D1\u05D3\u05D9\u05E7\u05D4 \u05E9\u05DC \u05DB\u05DC \u05D4\u05DB\u05DC\u05DC\u05D9\u05DD \u05D7\u05DC\u05E3, \u05D5\u05DC\u05DB\u05DF \u05D0\u05E3 \u05DB\u05DC\u05DC \u05DC\u05D0 \u05D4\u05D5\u05E4\u05E2\u05DC.',
    reasonClockUnavailable: '\u05DC\u05D0 \u05E0\u05D9\u05EA\u05DF \u05D4\u05D9\u05D4 \u05DC\u05E7\u05E8\u05D5\u05D0 \u05D0\u05EA \u05EA\u05D0\u05E8\u05D9\u05DA \u05D4\u05DE\u05DB\u05E9\u05D9\u05E8.',
    tierA: '\u05E8\u05DE\u05D4 A',
    tierB: '\u05E8\u05DE\u05D4 B',
    tierATitle: '\u05DE\u05D5\u05E4\u05D9\u05E2 \u05D1\u05E4\u05E8\u05E1\u05D5\u05DD \u05E2\u05DC \u05E7\u05DE\u05E4\u05D9\u05D9\u05DF \u05DE\u05EA\u05D5\u05E2\u05D3',
    tierAExplain: (p) =>
        '\u05D4\u05E4\u05E8\u05D9\u05D8 \u05DE\u05D5\u05E4\u05D9\u05E2 \u05D1\u05E4\u05E8\u05E1\u05D5\u05DD \u05E9\u05DC $p. \u05D0\u05D9\u05DF \u05D1\u05DB\u05DA \u05E7\u05D1\u05D9\u05E2\u05D4 \u05DC\u05D2\u05D1\u05D9 \u05E9\u05D5\u05DC\u05D7 \u05D4\u05D4\u05D5\u05D3\u05E2\u05D4.',
    tierBTitle: '\u05EA\u05D5\u05D0\u05DD \u05D3\u05E4\u05D5\u05E1 \u05DE\u05EA\u05D5\u05E2\u05D3',
    tierBExplain: (p) =>
        '\u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 \u05EA\u05D5\u05D0\u05DE\u05EA \u05E9\u05D9\u05DC\u05D5\u05D1 \u05DE\u05D0\u05E4\u05D9\u05D9\u05E0\u05D9\u05DD \u05E9\u05EA\u05D5\u05D0\u05E8 \u05D1\u05E4\u05E8\u05E1\u05D5\u05DD \u05E9\u05DC $p. \u05D4\u05EA\u05D0\u05DE\u05D4 \u05D0\u05D9\u05E0\u05D4 \u05D4\u05D5\u05DB\u05D7\u05D4.',
    campaignLabel: '\u05E7\u05DE\u05E4\u05D9\u05D9\u05DF',
    matchedLabel:
        '\u05DE\u05D4 \u05E0\u05DE\u05E6\u05D0 \u05EA\u05D5\u05D0\u05DD',
    kindHostname: '\u05E9\u05DD \u05DE\u05D0\u05E8\u05D7 \u05D1\u05E7\u05D9\u05E9\u05D5\u05E8',
    kindPhone: '\u05DE\u05E1\u05E4\u05E8 \u05D8\u05DC\u05E4\u05D5\u05DF',
    kindPhrase: '\u05D1\u05D9\u05D8\u05D5\u05D9 \u05DE\u05D3\u05D5\u05D9\u05E7',
    kindLexicon:
        '\u05E0\u05D9\u05E1\u05D5\u05D7 \u05DE\u05EA\u05D5\u05D0\u05E8',
    kindStructural:
        '\u05DE\u05D1\u05E0\u05D4 \u05D4\u05D4\u05D5\u05D3\u05E2\u05D4',
    featLink: '\u05D9\u05E9 \u05E7\u05D9\u05E9\u05D5\u05E8',
    featPhone:
        '\u05D9\u05E9 \u05DE\u05E1\u05E4\u05E8 \u05D8\u05DC\u05E4\u05D5\u05DF',
    featAmount: '\u05D9\u05E9 \u05E1\u05DB\u05D5\u05DD \u05DB\u05E1\u05E3',
    featHebrew: '\u05D9\u05E9 \u05D8\u05E7\u05E1\u05D8 \u05D1\u05E2\u05D1\u05E8\u05D9\u05EA',
    featArabic: '\u05D9\u05E9 \u05D8\u05E7\u05E1\u05D8 \u05D1\u05E2\u05E8\u05D1\u05D9\u05EA',
    featLatin: '\u05D9\u05E9 \u05D0\u05D5\u05EA\u05D9\u05D5\u05EA \u05DC\u05D8\u05D9\u05E0\u05D9\u05D5\u05EA',
    lexiconNames: const {
      'syn_pay_demand': '\u05D3\u05E8\u05D9\u05E9\u05EA \u05EA\u05E9\u05DC\u05D5\u05DD (\u05E8\u05E9\u05D9\u05DE\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA)',
      'syn_pay_demand_ar': '\u05D3\u05E8\u05D9\u05E9\u05EA \u05EA\u05E9\u05DC\u05D5\u05DD (\u05E8\u05E9\u05D9\u05DE\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA)',
      'syn_voice': '\u05D0\u05D6\u05DB\u05D5\u05E8 \u05E9\u05DC \u05D1\u05E0\u05E7 (\u05E8\u05E9\u05D9\u05DE\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA)',
      'syn_request': '\u05D1\u05E7\u05E9\u05D4 \u05DC\u05E9\u05DC\u05D5\u05D7 \u05E7\u05D5\u05D3 (\u05E8\u05E9\u05D9\u05DE\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA)',
      'syn_never': '\u05D4\u05D5\u05D3\u05E2\u05EA "\u05DC\u05E2\u05D5\u05DC\u05DD \u05DC\u05D0 \u05E0\u05D1\u05E7\u05E9" (\u05E8\u05E9\u05D9\u05DE\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA)',
    },
    lexiconUnnamed: '\u05E0\u05D9\u05E1\u05D5\u05D7 \u05E9\u05DE\u05EA\u05D5\u05D0\u05E8 \u05D1\u05E4\u05E8\u05E1\u05D5\u05DD \u05D4\u05DE\u05E6\u05D5\u05D8\u05D8',
    campaignNames: const {
      'synthetic-parcel-campaign': '\u05E7\u05DE\u05E4\u05D9\u05D9\u05DF \u05DE\u05E9\u05DC\u05D5\u05D7 \u05D7\u05D1\u05D9\u05DC\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9 (\u05DC\u05E4\u05D9\u05EA\u05D5\u05D7 \u05D1\u05DC\u05D1\u05D3)',
    },
    campaignUnnamed: '\u05E7\u05DE\u05E4\u05D9\u05D9\u05DF \u05E9\u05E0\u05D6\u05DB\u05E8 \u05D1\u05E4\u05E8\u05E1\u05D5\u05DD \u05D4\u05DE\u05E6\u05D5\u05D8\u05D8',
    distinguishingLabel: '\u05DE\u05D4 \u05DE\u05D1\u05D3\u05D9\u05DC \u05D0\u05EA \u05D4\u05D3\u05E4\u05D5\u05E1 \u05DE\u05D4\u05D5\u05D3\u05E2\u05D5\u05EA \u05E8\u05D2\u05D9\u05DC\u05D5\u05EA (\u05DC\u05E4\u05D9 \u05D4\u05DB\u05DC\u05DC)',
    sourceLabel: '\u05DE\u05E7\u05D5\u05E8',
    titleLabel: '\u05DB\u05D5\u05EA\u05E8\u05EA',
    publishedLabel: '\u05E4\u05D5\u05E8\u05E1\u05DD',
    addressLabel: '\u05DB\u05EA\u05D5\u05D1\u05EA (\u05DC\u05D0 \u05E7\u05D9\u05E9\u05D5\u05E8)',
    reviewDueLabel: '\u05DE\u05D5\u05E2\u05D3 \u05D1\u05D3\u05D9\u05E7\u05D4 \u05D7\u05D5\u05D6\u05E8\u05EA \u05E9\u05DC \u05D4\u05DB\u05DC\u05DC',
    noneTitle: '\u05DC\u05D0 \u05E0\u05DE\u05E6\u05D0 \u05D3\u05E4\u05D5\u05E1 \u05DE\u05EA\u05D5\u05E2\u05D3',
    noneBody: '\u05D0\u05D9\u05DF \u05E4\u05D9\u05E8\u05D5\u05E9 \u05D4\u05D3\u05D1\u05E8 \u05E9\u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 \u05D1\u05D8\u05D5\u05D7\u05D4. \u05E0\u05D1\u05D3\u05E7\u05D5 \u05E8\u05E7 \u05D4\u05D3\u05E4\u05D5\u05E1\u05D9\u05DD \u05E9\u05D1\u05D7\u05D1\u05D9\u05DC\u05D4 \u05D6\u05D5.',
    incompleteTitle: '\u05D7\u05DC\u05E7 \u05DE\u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 \u05DC\u05D0 \u05E0\u05D1\u05D3\u05E7',
    incompleteBody: '\u05DE\u05DE\u05E6\u05D0 \u05E9\u05DE\u05D5\u05E6\u05D2 \u05E2\u05D5\u05DE\u05D3 \u05D1\u05E2\u05D9\u05E0\u05D5, \u05D0\u05D1\u05DC \u05D0\u05D9\u05DF \u05DC\u05D4\u05E1\u05D9\u05E7 \u05D3\u05D1\u05E8 \u05DE\u05D4\u05D9\u05E2\u05D3\u05E8 \u05DE\u05DE\u05E6\u05D0.',
    limitationsLabel: '\u05DE\u05D4 \u05D4\u05D1\u05D3\u05D9\u05E7\u05D4 \u05D4\u05D6\u05D5 \u05DC\u05D0 \u05DB\u05D9\u05E1\u05EA\u05D4',
    limRulesNotApplied: (n) =>
        '$n \u05DB\u05DC\u05DC\u05D9\u05DD \u05DC\u05D0 \u05D4\u05D5\u05E4\u05E2\u05DC\u05D5 \u05DB\u05D9 \u05DE\u05D5\u05E2\u05D3 \u05D4\u05D1\u05D3\u05D9\u05E7\u05D4 \u05E9\u05DC\u05D4\u05DD \u05D7\u05DC\u05E3.',
    limClockBehindPackBuild: '\u05EA\u05D0\u05E8\u05D9\u05DA \u05D4\u05DE\u05DB\u05E9\u05D9\u05E8 \u05DE\u05D5\u05E7\u05D3\u05DD \u05DE\u05DE\u05D5\u05E2\u05D3 \u05D1\u05E0\u05D9\u05D9\u05EA \u05D4\u05D7\u05D1\u05D9\u05DC\u05D4; \u05E0\u05E2\u05E9\u05D4 \u05E9\u05D9\u05DE\u05D5\u05E9 \u05D1\u05DE\u05D5\u05E2\u05D3 \u05D4\u05D1\u05E0\u05D9\u05D9\u05D4.',
    limClockBehindTrustedTime: '\u05EA\u05D0\u05E8\u05D9\u05DA \u05D4\u05DE\u05DB\u05E9\u05D9\u05E8 \u05DE\u05D5\u05E7\u05D3\u05DD \u05DE\u05EA\u05D0\u05E8\u05D9\u05DA \u05E9\u05DB\u05D1\u05E8 \u05E0\u05E8\u05D0\u05D4; \u05E0\u05E2\u05E9\u05D4 \u05E9\u05D9\u05DE\u05D5\u05E9 \u05D1\u05EA\u05D0\u05E8\u05D9\u05DA \u05D4\u05DE\u05D0\u05D5\u05D7\u05E8.',
    limArabicCoverageLimited: '\u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 \u05DE\u05DB\u05D9\u05DC\u05D4 \u05E2\u05E8\u05D1\u05D9\u05EA, \u05D0\u05DA \u05D0\u05E3 \u05DB\u05DC\u05DC \u05E8\u05DC\u05D5\u05D5\u05E0\u05D8\u05D9 \u05D0\u05D9\u05E0\u05D5 \u05DE\u05DB\u05E1\u05D4 \u05E2\u05E8\u05D1\u05D9\u05EA.',
    limLanguageNotCovered: (l) =>
        '\u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 \u05DE\u05DB\u05D9\u05DC\u05D4 $l, \u05D0\u05DA \u05D0\u05E3 \u05DB\u05DC\u05DC \u05E8\u05DC\u05D5\u05D5\u05E0\u05D8\u05D9 \u05D0\u05D9\u05E0\u05D5 \u05DE\u05DB\u05E1\u05D4 \u05E9\u05E4\u05D4 \u05D6\u05D5.',
    limHostParserUnavailable: '\u05DC\u05D0 \u05E0\u05D9\u05EA\u05DF \u05D4\u05D9\u05D4 \u05DC\u05D1\u05D3\u05D5\u05E7 \u05D0\u05EA \u05E9\u05DE\u05D5\u05EA \u05D4\u05DE\u05D0\u05E8\u05D7\u05D9\u05DD \u05D1\u05E7\u05D9\u05E9\u05D5\u05E8\u05D9\u05DD \u05D1\u05DE\u05DB\u05E9\u05D9\u05E8 \u05D6\u05D4.',
    limInputTruncated: '\u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 \u05D0\u05E8\u05D5\u05DB\u05D4 \u05DE\u05D4\u05DE\u05D2\u05D1\u05DC\u05D4; \u05D4\u05D4\u05DE\u05E9\u05DA \u05DC\u05D0 \u05E0\u05D1\u05D3\u05E7.',
    limLinkCandidatesTruncated: '\u05D4\u05D9\u05D5 \u05D9\u05D5\u05EA\u05E8 \u05E7\u05D9\u05E9\u05D5\u05E8\u05D9\u05DD \u05DE\u05DE\u05D4 \u05E9\u05E0\u05D1\u05D3\u05E7.',
    limPhoneCandidatesTruncated: '\u05D4\u05D9\u05D5 \u05D9\u05D5\u05EA\u05E8 \u05DE\u05E1\u05E4\u05E8\u05D9 \u05D8\u05DC\u05E4\u05D5\u05DF \u05DE\u05DE\u05D4 \u05E9\u05E0\u05D1\u05D3\u05E7.',
    limTokensClamped: '\u05DE\u05D9\u05DC\u05D9\u05DD \u05D0\u05E8\u05D5\u05DB\u05D5\u05EA \u05DE\u05D0\u05D5\u05D3 \u05E0\u05D7\u05EA\u05DB\u05D5 \u05DC\u05E4\u05E0\u05D9 \u05D4\u05D1\u05D3\u05D9\u05E7\u05D4.',
    limNoExaminableText: '\u05D1\u05D4\u05D5\u05D3\u05E2\u05D4 \u05D0\u05D9\u05DF \u05D0\u05D5\u05EA\u05D9\u05D5\u05EA, \u05D5\u05DC\u05DB\u05DF \u05D4\u05D5\u05E9\u05D5\u05D5 \u05E8\u05E7 \u05E4\u05E8\u05D9\u05D8\u05D9\u05DD \u05E9\u05E4\u05D5\u05E8\u05E1\u05DE\u05D5.',
    languagesFound: (l) =>
        '\u05E9\u05E4\u05D5\u05EA \u05E9\u05E0\u05DE\u05E6\u05D0\u05D5 \u05D1\u05D4\u05D5\u05D3\u05E2\u05D4: $l. \u05D4\u05DB\u05DC\u05DC\u05D9\u05DD \u05DE\u05DB\u05E1\u05D9\u05DD \u05EA\u05D5\u05DB\u05DF \u05D4\u05D5\u05D3\u05E2\u05D5\u05EA \u05D1\u05E2\u05D1\u05E8\u05D9\u05EA, \u05D1\u05E2\u05E8\u05D1\u05D9\u05EA \u05D5\u05D1\u05D0\u05E0\u05D2\u05DC\u05D9\u05EA; \u05E9\u05E4\u05EA \u05D4\u05DE\u05DE\u05E9\u05E7 \u05E0\u05E4\u05E8\u05D3\u05EA.',
    langHebrew: '\u05E2\u05D1\u05E8\u05D9\u05EA',
    langArabic: '\u05E2\u05E8\u05D1\u05D9\u05EA',
    langEnglish: '\u05D0\u05E0\u05D2\u05DC\u05D9\u05EA',
    langNone: '\u05D0\u05D9\u05DF',
    packInfo: (v, d, a, t) =>
        '\u05D7\u05D1\u05D9\u05DC\u05D4 \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA $v, \u05E0\u05D1\u05E0\u05EA\u05D4 \u05D1-$d; \u05D4\u05D5\u05E4\u05E2\u05DC\u05D5 $a \u05DE\u05EA\u05D5\u05DA $t \u05DB\u05DC\u05DC\u05D9\u05DD.',
    evaluatedOn: (d) =>
        '\u05D4\u05DB\u05DC\u05DC\u05D9\u05DD \u05E0\u05D1\u05D3\u05E7\u05D5 \u05DE\u05D5\u05DC \u05D4\u05EA\u05D0\u05E8\u05D9\u05DA $d.',
    clockFloorNote: '(\u05E0\u05E2\u05E9\u05D4 \u05E9\u05D9\u05DE\u05D5\u05E9 \u05D1\u05D2\u05D1\u05D5\u05DC \u05EA\u05D7\u05EA\u05D5\u05DF \u05DE\u05D0\u05D5\u05D7\u05E8 \u05DE\u05EA\u05D0\u05E8\u05D9\u05DA \u05D4\u05DE\u05DB\u05E9\u05D9\u05E8.)',
    evidencePreviewHeading: '\u05DB\u05DA \u05D4\u05D1\u05D3\u05D9\u05E7\u05D4 \u05D4\u05D6\u05D5 \u05EA\u05D5\u05E4\u05D9\u05E2 \u05D1\u05F4\u05DE\u05D4 \u05DE\u05E6\u05D0\u05D5 \u05D4\u05D1\u05D3\u05D9\u05E7\u05D5\u05EA\u05F4 (\u05EA\u05E6\u05D5\u05D2\u05D4 \u05DC\u05E4\u05D9\u05EA\u05D5\u05D7)',
    evidenceSectionTitle: '\u05D1\u05D3\u05D9\u05E7\u05EA \u05D3\u05E4\u05D5\u05E1\u05D9 \u05D4\u05D5\u05E0\u05D0\u05D4 (\u05DB\u05DC\u05DC\u05D9\u05DD \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05D9\u05DD)',
    evidenceScope: '\u05DE\u05E9\u05D5\u05D5\u05D4 \u05D0\u05EA \u05D4\u05D8\u05E7\u05E1\u05D8 \u05DC\u05D3\u05E4\u05D5\u05E1\u05D9 \u05D4\u05D5\u05E0\u05D0\u05D4 \u05DE\u05EA\u05D5\u05E2\u05D3\u05D9\u05DD \u05DE\u05EA\u05D5\u05DA \u05E8\u05E9\u05D9\u05DE\u05EA \u05DB\u05DC\u05DC\u05D9\u05DD \u05E1\u05D9\u05E0\u05EA\u05D8\u05D9\u05EA. \u05D0\u05D9\u05E0\u05D4 \u05E4\u05D5\u05EA\u05D7\u05EA \u05E7\u05D9\u05E9\u05D5\u05E8\u05D9\u05DD \u05D5\u05D0\u05D9\u05E0\u05D4 \u05E9\u05D5\u05DC\u05D7\u05EA \u05D3\u05D1\u05E8.',
    evidenceRanOnDevice: '\u05D1\u05DE\u05DB\u05E9\u05D9\u05E8 \u05D4\u05D6\u05D4, \u05DC\u05DC\u05D0 \u05E4\u05E0\u05D9\u05D9\u05D4 \u05DC\u05E8\u05E9\u05EA',
  );

  /// The strings for [code], Hebrew by default.
  static HarnessStrings of(String code) => code == 'en' ? en : he;
}
