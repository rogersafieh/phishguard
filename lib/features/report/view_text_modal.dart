/// The "view the text I analysed" modal (T056, FR-007).
///
/// The default report screen is screenshot-safe: it never re-displays the
/// pasted text. This modal is the single explicit affordance that reveals it,
/// and it reads from the LIVE session [PastedMessage] — not from the report,
/// which deliberately does not carry the source text (Constitution VI,
/// `data-model.md` §1.4 "explicitly absent fields").
///
/// Read-only: editing here would let the user change text that has already
/// been analysed, so the report would no longer describe what is on screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/domain/analysis/pasted_message.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Opens the view-text modal as a bottom sheet.
Future<void> showViewTextModal(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const ViewTextModal(),
  );
}

/// Shows the exact text that was analysed, read-only.
class ViewTextModal extends ConsumerWidget {
  /// Creates the [ViewTextModal].
  const ViewTextModal({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final text = ref.watch(inputControllerProvider).text;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Padding(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                l10n.reportViewTextTitle,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            AppNotice(
              message: l10n.reportViewTextNotice,
              icon: Icons.lock_outline,
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                child: SelectionArea(
                  child: Text(
                    text.isEmpty ? l10n.reportViewTextUnavailable : text,
                    style: theme.textTheme.bodyLarge,
                    textDirection: contentDirection(
                      text,
                      Directionality.of(context),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppSecondaryButton(
              label: l10n.reportViewTextClose,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
