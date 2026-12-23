/// S09, help and emergency contacts (FR-32, PRD Amendment 009).
///
/// The steps after a scam, the official numbers, and one trusted person the
/// user chose to keep. A number opens the dialler; the app never places a call
/// and sends nothing anywhere.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/help/help_content.dart';
import 'package:phishguard/domain/help/trusted_contact.dart';
import 'package:phishguard/features/help/help_providers.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The help screen.
class HelpScreen extends ConsumerWidget {
  /// Creates the [HelpScreen].
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.helpIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              AppSection(
                heading: l10n.helpStepsHeading,
                children: <Widget>[
                  for (var i = 0; i < kHelpSteps.length; i++)
                    _NumberedStep(
                      number: i + 1,
                      text: kHelpSteps[i].of(language),
                    ),
                ],
              ),
              AppSection(
                heading: l10n.helpContactsHeading,
                children: <Widget>[
                  for (final contact in kOfficialContacts)
                    _OfficialContactTile(contact: contact),
                  AppNotice(message: l10n.helpDialNote),
                  AppNotice(
                    message: l10n.helpBankNote,
                    icon: Icons.account_balance_outlined,
                  ),
                ],
              ),
              const _TrustedContactSection(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the dialler with [number], or says how to dial it by hand.
Future<void> _dial(BuildContext context, WidgetRef ref, String number) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final opened = await ref.read(dialerProvider).dial(number);
  if (!opened) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.helpDialFailed(bidiIsolateHost(number)))),
    );
  }
}

class _NumberedStep extends StatelessWidget {
  const _NumberedStep({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(
            child: CircleAvatar(
              radius: 13,
              backgroundColor: theme.colorScheme.primary,
              child: Text(
                '$number',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _OfficialContactTile extends ConsumerWidget {
  const _OfficialContactTile({required this.contact});

  final OfficialContact contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '${contact.name.of(language)} · ${contact.number}',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            contact.whenToCall.of(language),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          AppSecondaryButton(
            key: Key('help-dial-${contact.id}'),
            label: l10n.helpDialAction(contact.number),
            icon: Icons.call_outlined,
            onPressed: () => unawaited(_dial(context, ref, contact.number)),
          ),
        ],
      ),
    );
  }
}

class _TrustedContactSection extends ConsumerWidget {
  const _TrustedContactSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final contact = ref.watch(trustedContactProvider);

    return AppSection(
      heading: l10n.helpTrustedHeading,
      trailingNotice: l10n.helpTrustedStoredNote,
      children: contact == null
          ? <Widget>[
              Text(l10n.helpTrustedEmpty, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 12),
              AppSecondaryButton(
                key: const Key('help-trusted-add'),
                label: l10n.helpTrustedAdd,
                icon: Icons.person_add_alt_outlined,
                onPressed: () => unawaited(_editTrusted(context, ref, null)),
              ),
            ]
          : <Widget>[
              Text(
                contact.name,
                key: const Key('help-trusted-name'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                bidiIsolateHost(contact.phone),
                key: const Key('help-trusted-phone'),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              AppPrimaryButton(
                key: const Key('help-trusted-call'),
                label: l10n.helpCallPerson(contact.name),
                icon: Icons.call,
                onPressed: () => unawaited(_dial(context, ref, contact.phone)),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppSecondaryButton(
                      key: const Key('help-trusted-edit'),
                      label: l10n.helpTrustedEdit,
                      icon: Icons.edit_outlined,
                      onPressed: () =>
                          unawaited(_editTrusted(context, ref, contact)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppSecondaryButton(
                      key: const Key('help-trusted-delete'),
                      label: l10n.helpTrustedDelete,
                      icon: Icons.delete_outline,
                      onPressed: () => unawaited(_deleteTrusted(context, ref)),
                    ),
                  ),
                ],
              ),
            ],
    );
  }
}

Future<void> _editTrusted(
  BuildContext context,
  WidgetRef ref,
  TrustedContact? current,
) async {
  final saved = await showDialog<TrustedContact>(
    context: context,
    builder: (context) => _TrustedContactDialog(current: current),
  );
  if (saved != null) {
    await ref.read(trustedContactProvider.notifier).save(saved);
  }
}

Future<void> _deleteTrusted(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(l10n.helpTrustedDeleteTitle),
      content: Text(l10n.helpTrustedDeleteBody),
      actions: <Widget>[
        TextButton(
          key: const Key('help-trusted-delete-cancel'),
          onPressed: () => Navigator.of(dialog).pop(false),
          child: Text(l10n.helpTrustedCancel),
        ),
        TextButton(
          key: const Key('help-trusted-delete-confirm'),
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(l10n.helpTrustedDelete),
        ),
      ],
    ),
  );
  if (confirmed ?? false) {
    await ref.read(trustedContactProvider.notifier).delete();
  }
}

class _TrustedContactDialog extends StatefulWidget {
  const _TrustedContactDialog({required this.current});

  final TrustedContact? current;

  @override
  State<_TrustedContactDialog> createState() => _TrustedContactDialogState();
}

class _TrustedContactDialogState extends State<_TrustedContactDialog> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.current?.name ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.current?.phone ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context)
        .pop(TrustedContact.tryCreate(_name.text, _phone.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.helpTrustedDialogTitle),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                key: const Key('help-trusted-name-field'),
                controller: _name,
                maxLength: kTrustedNameMaxLength,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.helpTrustedNameLabel,
                ),
                validator: (value) => isValidName((value ?? '').trim())
                    ? null
                    : l10n.helpTrustedNameError,
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('help-trusted-phone-field'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.helpTrustedPhoneLabel,
                ),
                validator: (value) => normalizePhone(value ?? '') == null
                    ? l10n.helpTrustedPhoneError
                    : null,
                onFieldSubmitted: (_) => _save(),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('help-trusted-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.helpTrustedCancel),
        ),
        TextButton(
          key: const Key('help-trusted-save'),
          onPressed: _save,
          child: Text(l10n.helpTrustedSave),
        ),
      ],
    );
  }
}
