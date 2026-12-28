/// S13, display and text size (FR-36, PRD Amendment 010, Feature 018).
///
/// Two choices, each applied to the whole app at once: light, dark or follow
/// the device, and a text size. Only the two choices are kept, as short codes
/// on this phone.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/display/display_settings.dart';
import 'package:phishguard/features/display/display_settings_controller.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The display settings screen.
class DisplaySettingsScreen extends ConsumerWidget {
  /// Creates the [DisplaySettingsScreen].
  const DisplaySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final settings = ref.watch(displaySettingsProvider);
    final controller = ref.read(displaySettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.displayTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.displayIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 8),
              AppSection(
                heading: l10n.displayModeHeading,
                children: <Widget>[
                  RadioGroup<DisplayMode>(
                    groupValue: settings.mode,
                    onChanged: (mode) {
                      if (mode != null) {
                        unawaited(controller.setMode(mode));
                      }
                    },
                    child: Column(
                      children: <Widget>[
                        _Option<DisplayMode>(
                          optionKey: 'display-mode-system',
                          value: DisplayMode.system,
                          selected: settings.mode == DisplayMode.system,
                          title: l10n.displayModeSystem,
                          subtitle: l10n.displayModeSystemDescription,
                        ),
                        _Option<DisplayMode>(
                          optionKey: 'display-mode-light',
                          value: DisplayMode.light,
                          selected: settings.mode == DisplayMode.light,
                          title: l10n.displayModeLight,
                        ),
                        _Option<DisplayMode>(
                          optionKey: 'display-mode-dark',
                          value: DisplayMode.dark,
                          selected: settings.mode == DisplayMode.dark,
                          title: l10n.displayModeDark,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              AppSection(
                heading: l10n.displayTextHeading,
                children: <Widget>[
                  RadioGroup<TextSizeChoice>(
                    groupValue: settings.textSize,
                    onChanged: (size) {
                      if (size != null) {
                        unawaited(controller.setTextSize(size));
                      }
                    },
                    child: Column(
                      children: <Widget>[
                        _Option<TextSizeChoice>(
                          optionKey: 'display-text-standard',
                          value: TextSizeChoice.standard,
                          selected:
                              settings.textSize == TextSizeChoice.standard,
                          title: l10n.displayTextStandard,
                        ),
                        _Option<TextSizeChoice>(
                          optionKey: 'display-text-large',
                          value: TextSizeChoice.large,
                          selected: settings.textSize == TextSizeChoice.large,
                          title: l10n.displayTextLarge,
                        ),
                        _Option<TextSizeChoice>(
                          optionKey: 'display-text-larger',
                          value: TextSizeChoice.larger,
                          selected: settings.textSize == TextSizeChoice.larger,
                          title: l10n.displayTextLarger,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppNotice(
                    key: const Key('display-cap-notice'),
                    message: l10n.displayTextCapNotice,
                  ),
                ],
              ),
              AppSection(
                heading: l10n.displayPreviewHeading,
                children: <Widget>[_Preview()],
              ),
              AppSecondaryButton(
                key: const Key('display-reset'),
                label: l10n.displayResetAction,
                icon: Icons.restart_alt,
                onPressed: settings.isDefault
                    ? null
                    : () => unawaited(controller.reset()),
              ),
              const SizedBox(height: 12),
              AppNotice(
                key: const Key('display-stored-notice'),
                message: l10n.displayStoredNotice,
                icon: Icons.lock_outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Option<T> extends StatelessWidget {
  const _Option({
    required this.optionKey,
    required this.value,
    required this.selected,
    required this.title,
    this.subtitle,
  });

  final String optionKey;
  final T value;
  final bool selected;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return RadioListTile<T>(
      key: Key(optionKey),
      value: value,
      selected: selected,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      contentPadding: EdgeInsets.zero,
    );
  }
}

/// A sample of how the app's text and a button look with the current choices.
class _Preview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Card(
      key: const Key('display-preview'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.displayPreviewTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(l10n.displayPreviewBody, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {},
              child: Text(l10n.displayPreviewButton),
            ),
          ],
        ),
      ),
    );
  }
}
