/// Persistent offline banner for the compose half of the flow (T059, FR-015).
///
/// Drawn ABOVE the routed screen by the shell in `app.dart`, never over it, so
/// it can never hide the field or the primary action. Composition keeps
/// working offline; only the "confirm upload" action is blocked, and that
/// block lives in the consent step so the explanation appears where the user
/// tapped.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/data/connectivity/online_status.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Shows a banner whenever connectivity reports the device is offline.
class OfflineIndicator extends ConsumerWidget {
  /// Creates the [OfflineIndicator].
  const OfflineIndicator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isOfflineProvider)) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: scheme.errorContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ExcludeSemantics(
                child: Icon(
                  Icons.wifi_off,
                  size: 20,
                  color: scheme.onErrorContainer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.offlineBannerTitle,
                      style: textTheme.titleSmall?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      l10n.offlineBannerBody,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
