// Feature 009, T912: S08a, find reference numbers (FR-30-01, -10).
//
// The user pastes a message or types a number; the numbers are found on the
// device when they ask. The text lives in this screen's state only: nothing
// is sent, stored or logged (FR-30-19).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/features/references/reference_state_row.dart';
import 'package:phishguard/features/references/references_providers.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// S08a.
class FindReferencesScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const FindReferencesScreen({super.key});

  @override
  ConsumerState<FindReferencesScreen> createState() =>
      _FindReferencesScreenState();
}

class _FindReferencesScreenState extends ConsumerState<FindReferencesScreen> {
  final TextEditingController _input = TextEditingController();
  List<ReferenceFinding>? _findings;
  String _searched = '';

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _find() {
    FocusScope.of(context).unfocus();
    setState(() {
      _searched = _input.text;
      _findings = findReferences(
        _searched,
        registry: ref.read(referenceRegistryProvider),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final findings = _findings;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.refFindTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppNotice(
                message: l10n.refSectionDevLabel,
                icon: Icons.construction_outlined,
              ),
              Text(l10n.refFindIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 12),
              ListenableBuilder(
                listenable: _input,
                builder: (context, _) => TextField(
                  key: const Key('references-input'),
                  controller: _input,
                  minLines: 3,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                  textDirection: contentDirection(
                    _input.text,
                    Directionality.of(context),
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.refFindInputLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ListenableBuilder(
                listenable: _input,
                builder: (context, _) => AppPrimaryButton(
                  key: const Key('references-find'),
                  label: l10n.refFindAction,
                  icon: Icons.search,
                  onPressed: _input.text.trim().isEmpty ? null : _find,
                ),
              ),
              if (findings != null) ...<Widget>[
                const SizedBox(height: 16),
                ReferenceFindingsList(
                  findings: findings,
                  sourceText: _searched,
                ),
                const ReferenceRulesNotice(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
