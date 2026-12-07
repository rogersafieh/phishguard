/// FR-29: the control that changes the interface language.
///
/// Accessibility (NFR-08, NFR-09, Constitution V):
/// - the button's label names the setting in BOTH languages, so a person who
///   cannot read the current language can still find it;
/// - each option shows the language's own name, tagged with its locale so a
///   screen reader pronounces it in that language;
/// - the options are a radio group, so TalkBack announces which is selected;
/// - every target is at least 48 x 48 logical pixels;
/// - the change is announced in the NEW language.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// App-bar action that opens the language picker.
class LanguageButton extends StatelessWidget {
  /// Creates the [LanguageButton].
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      key: const Key('language-button'),
      icon: const Icon(Icons.translate),
      tooltip: l10n.languageButtonLabel,
      constraints: const BoxConstraints(
        minWidth: kMinTapTarget,
        minHeight: kMinTapTarget,
      ),
      onPressed: () => showLanguagePicker(context),
    );
  }
}

/// Opens the language picker as a modal bottom sheet.
Future<void> showLanguagePicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => const LanguagePickerSheet(),
  );
}

/// The language picker's content.
class LanguagePickerSheet extends ConsumerWidget {
  /// Creates the [LanguagePickerSheet].
  const LanguagePickerSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final current = ref.watch(appLanguageProvider);

    Future<void> choose(AppLanguage? language) async {
      if (language == null) {
        return;
      }
      final view = View.of(context);
      final navigator = Navigator.of(context);
      await ref.read(appLanguageProvider.notifier).select(language);
      // Announce in the language just chosen, in its own direction.
      final announced = lookupAppLocalizations(language.locale);
      await SemanticsService.sendAnnouncement(
        view,
        announced.languageChangedAnnouncement,
        language.textDirection,
      );
      if (navigator.mounted) {
        navigator.pop();
      }
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                l10n.languageSheetTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.languageSheetBody, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            RadioGroup<AppLanguage>(
              groupValue: current,
              onChanged: choose,
              child: Column(
                children: <Widget>[
                  _LanguageOption(
                    language: AppLanguage.he,
                    selected: current == AppLanguage.he,
                    name: l10n.languageNameHebrew,
                    description: l10n.languageHebrewDescription,
                  ),
                  _LanguageOption(
                    language: AppLanguage.en,
                    selected: current == AppLanguage.en,
                    name: l10n.languageNameEnglish,
                    description: l10n.languageEnglishDescription,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.language,
    required this.selected,
    required this.name,
    required this.description,
  });

  final AppLanguage language;
  final bool selected;
  final String name;
  final String description;

  @override
  Widget build(BuildContext context) {
    return RadioListTile<AppLanguage>(
      key: Key('language-option-${language.code}'),
      value: language,
      // Exposes the chosen option as selected as well as checked, so the
      // tile does not report a selectable state that is never set.
      selected: selected,
      // The endonym is tagged with its own locale, so a screen reader speaks
      // it in that language whichever language the rest of the sheet is in.
      // Its direction is left to the bidi algorithm, so it aligns with the
      // sheet instead of with its own script.
      title: Text(name, locale: language.locale),
      subtitle: Text(description),
      contentPadding: EdgeInsets.zero,
    );
  }
}
