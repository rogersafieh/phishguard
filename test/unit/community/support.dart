// Shared helpers for the Feature 008 domain tests. Synthetic data only.

import 'dart:math';

import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sanitiser.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';

/// English placeholder labels, as the app's English strings would give.
String enPlaceholder(SensitiveCategory c) => '[${c.name} removed]';

/// A fixed instant (not truncated) for deterministic tests.
final DateTime t0 = DateTime.utc(2026, 12, 7, 14, 37, 12);

/// A synthetic report composed the way the flow composes one.
CommunityReport report(
  String rawText, {
  String reporter = 'reporter-1',
  Set<String> keep = const <String>{},
  DateTime? at,
  int seed = 1,
  bool synthetic = false,
  ReportChannel channel = ReportChannel.sms,
}) {
  final clean = const Sanitiser().sanitise(
    rawText,
    placeholder: enPlaceholder,
    keep: keep,
  );
  return CommunityReport.compose(
    random: Random(seed),
    now: at ?? t0,
    text: clean.text,
    channel: channel,
    claimedSender: null,
    receivedWindow: ReceivedWindow.today,
    removals: clean.removals,
    keptItems: [
      for (final m in clean.keepable)
        if (clean.kept.contains(m.value))
          KeptItem(category: m.category, value: m.value),
    ],
    userEdited: false,
    reporter: reporter,
    clientVersion: 'test',
    synthetic: synthetic,
  );
}
