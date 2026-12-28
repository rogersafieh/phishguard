/// S12, report draft (FR-35, PRD Amendment 010, Feature 017).
///
/// A guided form that builds an organised text the user can copy or share with
/// the bank, the police or the Cyber Directorate. The draft lives in this
/// screen's state only: it is not stored, not logged and not sent by the app.
/// Sharing goes through the system share sheet and the user picks the
/// recipient.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/guide/scam_types.dart';
import 'package:phishguard/domain/report_draft/incident_content.dart';
import 'package:phishguard/domain/report_draft/incident_report.dart';
import 'package:phishguard/features/report/share_warning.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Today, as the screen sees it. Tests override it with a fixed day.
final Provider<DateTime Function()> reportDraftClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// The report draft screen.
class ReportDraftScreen extends ConsumerStatefulWidget {
  /// Creates the [ReportDraftScreen].
  const ReportDraftScreen({super.key});

  @override
  ConsumerState<ReportDraftScreen> createState() => _ReportDraftScreenState();
}

class _ReportDraftScreenState extends ConsumerState<ReportDraftScreen> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _sender = TextEditingController();
  final TextEditingController _link = TextEditingController();
  final TextEditingController _description = TextEditingController();

  late DateTime _date;
  String _typeId = kScamTypes.first.id;
  IncidentChannel _channel = IncidentChannel.sms;
  final Set<IncidentAction> _actions = <IncidentAction>{};

  /// The built draft, or `null` while the form is showing.
  String? _draft;

  @override
  void initState() {
    super.initState();
    final now = ref.read(reportDraftClockProvider)();
    _date = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _amount.dispose();
    _sender.dispose();
    _link.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ref.read(reportDraftClockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  bool _showAmountError = false;

  void _create() {
    if (cleanAmount(_amount.text) == null) {
      setState(() => _showAmountError = true);
      return;
    }
    final language = Localizations.localeOf(context).languageCode;
    final input = IncidentInput(
      date: _date,
      typeId: _typeId,
      channel: _channel,
      actions: Set<IncidentAction>.of(_actions),
      amount: _amount.text,
      sender: _sender.text,
      link: _link.text,
      description: _description.text,
    );
    setState(() => _draft = buildIncidentDraft(input, languageCode: language));
  }

  Future<void> _copy(String draft) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: draft));
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportDraftCopied)));
  }

  Future<void> _share(String draft) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final opened = await ref
        .read(shareOutProvider)
        .shareText(draft, title: l10n.reportDraftShareTitle);
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.reportDraftShareFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final draft = _draft;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportDraftTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: draft == null ? _form(context) : _preview(context, draft),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return Column(
      key: const Key('report-draft-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l10n.reportDraftIntro, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 12),
        AppNotice(
          key: const Key('report-draft-not-stored'),
          message: l10n.reportDraftNotStoredNotice,
          icon: Icons.lock_outline,
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          key: const Key('report-draft-type'),
          initialValue: _typeId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.reportDraftTypeLabel,
            border: const OutlineInputBorder(),
          ),
          items: <DropdownMenuItem<String>>[
            for (final type in kScamTypes)
              DropdownMenuItem<String>(
                value: type.id,
                child: Text(type.title.of(language)),
              ),
            DropdownMenuItem<String>(
              value: kOtherIncidentType,
              child: Text(kOtherIncidentName.of(language)),
            ),
          ],
          onChanged: (value) =>
              setState(() => _typeId = value ?? kOtherIncidentType),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            l10n.reportDraftChannelLabel,
            style: theme.textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final channel in IncidentChannel.values)
              ChoiceChip(
                key: Key('report-draft-channel-${channel.name}'),
                label: Text(kIncidentChannelName[channel]!.of(language)),
                selected: _channel == channel,
                onSelected: (_) => setState(() => _channel = channel),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const Key('report-draft-date'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(kMinTapTarget),
          ),
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(l10n.reportDraftDateButton(formatDraftDate(_date))),
          onPressed: _pickDate,
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            l10n.reportDraftHappenedLabel,
            style: theme.textTheme.titleSmall,
          ),
        ),
        for (final action in IncidentAction.values)
          CheckboxListTile(
            key: Key('report-draft-action-${action.name}'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(kIncidentActionText[action]!.of(language)),
            value: _actions.contains(action),
            onChanged: (checked) => setState(() {
              if (checked ?? false) {
                _actions.add(action);
              } else {
                _actions.remove(action);
              }
            }),
          ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('report-draft-amount'),
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          onChanged: (value) {
            if (_showAmountError && cleanAmount(value) != null) {
              setState(() => _showAmountError = false);
            }
          },
          decoration: InputDecoration(
            labelText: l10n.reportDraftAmountLabel,
            errorText: _showAmountError ? l10n.reportDraftAmountError : null,
            errorMaxLines: 4,
            border: const OutlineInputBorder(),
            suffixText: '₪',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('report-draft-sender'),
          controller: _sender,
          keyboardType: TextInputType.text,
          maxLength: kMaxSenderLength,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: l10n.reportDraftSenderLabel,
            border: const OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('report-draft-link'),
          controller: _link,
          keyboardType: TextInputType.url,
          maxLength: kMaxLinkLength,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: l10n.reportDraftLinkLabel,
            border: const OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('report-draft-description'),
          controller: _description,
          keyboardType: TextInputType.multiline,
          minLines: 3,
          maxLines: 6,
          maxLength: kMaxDescriptionLength,
          decoration: InputDecoration(
            labelText: l10n.reportDraftDescriptionLabel,
            border: const OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 16),
        AppPrimaryButton(
          key: const Key('report-draft-create'),
          label: l10n.reportDraftCreateAction,
          icon: Icons.description_outlined,
          onPressed: _create,
        ),
      ],
    );
  }

  Widget _preview(BuildContext context, String draft) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      key: const Key('report-draft-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSection(
          heading: l10n.reportDraftPreviewHeading,
          children: <Widget>[
            SelectableText(
              draft,
              key: const Key('report-draft-text'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        AppNotice(message: l10n.reportDraftReviewNotice),
        if (_link.text.trim().isNotEmpty)
          AppNotice(
            message: l10n.reportDraftLinkNotice,
            icon: Icons.link_off_outlined,
          ),
        AppPrimaryButton(
          key: const Key('report-draft-copy'),
          label: l10n.reportDraftCopyAction,
          icon: Icons.copy_outlined,
          onPressed: () => unawaited(_copy(draft)),
        ),
        const SizedBox(height: 8),
        AppSecondaryButton(
          key: const Key('report-draft-share'),
          label: l10n.reportDraftShareAction,
          icon: Icons.share_outlined,
          onPressed: () => unawaited(_share(draft)),
        ),
        const SizedBox(height: 8),
        AppSecondaryButton(
          key: const Key('report-draft-edit'),
          label: l10n.reportDraftEditAction,
          icon: Icons.edit_outlined,
          onPressed: () => setState(() => _draft = null),
        ),
        const SizedBox(height: 8),
        AppSecondaryButton(
          key: const Key('report-draft-where'),
          label: l10n.reportDraftWhereAction,
          icon: Icons.support_outlined,
          onPressed: () => context.push('/help'),
        ),
      ],
    );
  }
}
