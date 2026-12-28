/// S11, phone number check (FR-34, PRD Amendment 010, Feature 016).
///
/// The user types or pastes a number; the screen says what its FORMAT shows
/// and what it cannot. Everything happens on the phone: the number is not sent,
/// not stored and not logged. Nothing here says a number is a scam or safe
/// (Constitution IV).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/phone/phone_analysis.dart';
import 'package:phishguard/domain/phone/phone_content.dart';
import 'package:phishguard/features/home/home_controller.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The phone number check screen.
class PhoneCheckScreen extends ConsumerStatefulWidget {
  /// Creates the [PhoneCheckScreen].
  const PhoneCheckScreen({super.key});

  @override
  ConsumerState<PhoneCheckScreen> createState() => _PhoneCheckScreenState();
}

class _PhoneCheckScreenState extends ConsumerState<PhoneCheckScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  PhoneAnalysis? _result;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _check() {
    FocusScope.of(context).unfocus();
    setState(() => _result = analysePhoneNumber(_controller.text));
  }

  void _checkAnother() {
    setState(() {
      _result = null;
      _controller.clear();
    });
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final result = _result;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.phoneTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.phoneIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              // A number reads left to right in every language.
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  key: const Key('phone-field'),
                  controller: _controller,
                  focusNode: _focus,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  maxLength: kMaxPhoneInputLength,
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: (_) => _check(),
                  decoration: InputDecoration(
                    labelText: l10n.phoneFieldLabel,
                    hintText: l10n.phoneFieldHint,
                    border: const OutlineInputBorder(),
                    counterText: '',
                    prefixIcon: const Icon(Icons.phone_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AppPrimaryButton(
                key: const Key('phone-check'),
                label: l10n.phoneCheckAction,
                icon: Icons.fact_check_outlined,
                onPressed: _check,
              ),
              const SizedBox(height: 12),
              AppNotice(
                key: const Key('phone-on-device'),
                message: l10n.phoneOnDeviceNotice,
                icon: Icons.lock_outline,
              ),
              if (result != null) ...<Widget>[
                const SizedBox(height: 4),
                if (!result.isRecognised)
                  AppNotice(
                    key: const Key('phone-problem'),
                    message: kPhoneProblemText[result.problem]!.of(language),
                    icon: Icons.error_outline,
                    emphasis: true,
                  )
                else
                  ..._recognised(context, result, language),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _recognised(
    BuildContext context,
    PhoneAnalysis result,
    String language,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final country = result.countryCode == null
        ? null
        : kCountryNames[result.countryCode]?.of(language);
    return <Widget>[
      Card(
        key: const Key('phone-result'),
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Semantics(
                container: true,
                liveRegion: true,
                label: l10n.phoneNumberSemantics(result.display),
                child: ExcludeSemantics(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      result.display,
                      key: const Key('phone-display'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Semantics(
                header: true,
                child: Text(
                  kPhoneKindTitle[result.kind]!.of(language),
                  key: const Key('phone-kind'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (country != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  l10n.phoneCountryLine(country),
                  key: const Key('phone-country'),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
      ),
      AppSection(
        heading: l10n.phoneResultHeading,
        children: <Widget>[
          AppBulletList(
            items: <String>[
              for (final f in result.observations)
                kPhoneFindingText[f.code]!.of(language),
            ],
          ),
        ],
      ),
      AppSection(
        heading: l10n.phoneLimitsHeading,
        children: <Widget>[
          AppBulletList(
            icon: Icons.help_outline,
            items: <String>[
              for (final f in result.limitations)
                kPhoneFindingText[f.code]!.of(language),
            ],
          ),
        ],
      ),
      AppSecondaryButton(
        key: const Key('phone-another'),
        label: l10n.phoneCheckAnotherAction,
        icon: Icons.refresh,
        onPressed: _checkAnother,
      ),
      const SizedBox(height: 8),
      AppSecondaryButton(
        key: const Key('phone-next-message'),
        label: l10n.phoneNextMessageAction,
        icon: Icons.shield_outlined,
        onPressed: () => startNewCheck(ref, context),
      ),
      const SizedBox(height: 8),
      AppSecondaryButton(
        key: const Key('phone-next-help'),
        label: l10n.phoneNextHelpAction,
        icon: Icons.support_outlined,
        onPressed: () => context.push('/help'),
      ),
    ];
  }
}
