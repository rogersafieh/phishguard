/// Shared presentation primitives for the paste → report flow.
///
/// Centralised so the accessibility guarantees asserted by T104–T106 hold
/// everywhere rather than screen by screen: every action is at least
/// [kMinTapTarget] logical pixels tall, carries a text label, and uses
/// `onSurface`-derived colours that keep body-text contrast above 4.5:1 in the
/// app's Material 3 scheme (NFR-08, NFR-09).
library;

import 'package:flutter/material.dart';
import 'package:phishguard/core/ui/content_direction.dart';

/// Minimum tap-target edge in logical pixels (Android guideline, NFR-09).
const double kMinTapTarget = 48;

/// Standard page padding; also the 16 px side gutter at phone width.
const EdgeInsets kPagePadding = EdgeInsets.all(16);

/// A titled card grouping one section of a screen.
class AppSection extends StatelessWidget {
  /// Creates an [AppSection] titled [heading] around [children].
  const AppSection({
    required this.heading,
    required this.children,
    this.trailingNotice,
    super.key,
  });

  /// Section heading, announced as a header to screen readers.
  final String heading;

  /// Section body.
  final List<Widget> children;

  /// Optional small-print note rendered under [children].
  final String? trailingNotice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notice = trailingNotice;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                heading,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...children,
            if (notice != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(notice, style: _smallPrint(theme)),
            ],
          ],
        ),
      ),
    );
  }
}

/// A list of plain text items, each prefixed with a non-semantic bullet.
///
/// The bullet is decorative: it is excluded from the semantics tree so a
/// screen reader reads only the text (NFR-08).
class AppBulletList extends StatelessWidget {
  /// Creates an [AppBulletList] over [items].
  const AppBulletList({
    required this.items,
    this.icon,
    this.itemsAreContent = false,
    super.key,
  });

  /// The text of each row.
  final List<String> items;

  /// Whether [items] are content (the model's own words) rather than
  /// interface text. Content rows take the direction of their first strong
  /// character, like message text (FR-29-05): a Hebrew answer stays right to
  /// left in the English interface. Interface text follows the interface.
  final bool itemsAreContent;

  /// Optional leading icon shown instead of the default bullet.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(
                    icon ?? Icons.circle,
                    size: icon == null ? 8 : 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item,
                    style: theme.textTheme.bodyMedium,
                    textDirection: itemsAreContent
                        ? contentDirection(item, Directionality.of(context))
                        : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A full-width primary action with a guaranteed minimum tap target.
class AppPrimaryButton extends StatelessWidget {
  /// Creates an [AppPrimaryButton] labelled [label].
  ///
  /// A null [onPressed] renders the disabled state, which is how the input
  /// and consent screens refuse to transmit invalid or unconsented text.
  const AppPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  /// Visible and screen-reader label.
  final String label;

  /// Tap handler; `null` disables the action.
  final VoidCallback? onPressed;

  /// Optional leading icon.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(kMinTapTarget),
      textStyle: Theme.of(context).textTheme.titleMedium,
    );
    final child = Text(label, textAlign: TextAlign.center);
    final iconData = icon;
    return iconData == null
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : FilledButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(iconData),
            label: child,
          );
  }
}

/// A full-width secondary action with the same minimum tap target.
class AppSecondaryButton extends StatelessWidget {
  /// Creates an [AppSecondaryButton] labelled [label].
  const AppSecondaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  /// Visible and screen-reader label.
  final String label;

  /// Tap handler; `null` disables the action.
  final VoidCallback? onPressed;

  /// Optional leading icon.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(kMinTapTarget),
      textStyle: Theme.of(context).textTheme.titleMedium,
    );
    final child = Text(label, textAlign: TextAlign.center);
    final iconData = icon;
    return iconData == null
        ? OutlinedButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(iconData),
            label: child,
          );
  }
}

/// An informational panel used for notices the user must not miss.
class AppNotice extends StatelessWidget {
  /// Creates an [AppNotice] showing [message].
  const AppNotice({
    required this.message,
    this.icon = Icons.info_outline,
    this.emphasis = false,
    super.key,
  });

  /// The notice text.
  final String message;

  /// Leading icon; decorative, excluded from semantics.
  final IconData icon;

  /// Whether to use the higher-contrast warning container.
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background =
        emphasis ? scheme.errorContainer : scheme.surfaceContainerHighest;
    final foreground =
        emphasis ? scheme.onErrorContainer : scheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(child: Icon(icon, size: 20, color: foreground)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle? _smallPrint(ThemeData theme) => theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
