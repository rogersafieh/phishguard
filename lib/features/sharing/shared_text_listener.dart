/// Routes text shared into the app to the editable input screen (FR-23).
///
/// Mounted once, above the routed screens. It is the only consumer of
/// [SharedTextChannel], and it deliberately holds no UI of its own.
///
/// What it guarantees, in order, for every intake:
///
///  1. **Exactly once.** An id already handled is ignored, so the cold-launch
///     pull and the warm-launch push cannot both act on one share (FR-23.5).
///  2. **A blank share changes nothing.** No navigation, and the user's draft
///     survives (FR-23.7).
///  3. **An in-flight analysis is cancelled, not reported.** The attempt was
///     authorised for the *previous* text; letting it land would show a verdict
///     for a message the user has already moved on from (AC-05, FR-11).
///  4. **A terminal attempt is cleared**, so the report screen cannot be
///     re-entered showing the old text's verdict.
///  5. **The text lands in the field, never in a request.** The only call site
///     that transmits is still the confirm button on the consent step
///     (Constitution II, FR-04).
///  6. **The stack is reset** with `go`, not `push`: a consent step or report
///     left underneath would hold the previous text, and Android's back button
///     would walk the user into it (AC-04).
///
/// Taken together, 3–6 are why a consent decision can never authorise a
/// different text: there is no pending decision to mis-apply (one is minted
/// from the live field value at the moment of the tap), and no consent screen
/// survives an intake to be tapped.
///
/// Feature 011: a shared **screenshot** follows rules 1, 3, 4 and 6 too. The
/// previous session's text and picture are dropped, the picture lands on the
/// screenshot screen, and nothing happens to it until the user asks for its
/// text to be read, on the phone. It never reaches a request; only text the
/// user later approves on the consent step can.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/data/sharing/shared_text_channel.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';
import 'package:phishguard/features/sharing/shared_text_origin.dart';

/// Listens for shared text and routes it, wrapping [child].
class SharedTextListener extends ConsumerStatefulWidget {
  /// Creates a [SharedTextListener] driving [router].
  ///
  /// The router is injected rather than looked up: this widget sits ABOVE the
  /// routed subtree, so `GoRouter.of(context)` has no `InheritedGoRouter` to
  /// find here.
  const SharedTextListener({
    required this.router,
    required this.child,
    super.key,
  });

  /// The router to navigate.
  final GoRouter router;

  /// The app content.
  final Widget child;

  @override
  ConsumerState<SharedTextListener> createState() => _SharedTextListenerState();
}

class _SharedTextListenerState extends ConsumerState<SharedTextListener> {
  StreamSubscription<SharedIntake>? _subscription;

  /// Highest id already acted on. Ids are positive, so 0 accepts the first.
  int _lastHandledId = 0;

  @override
  void initState() {
    super.initState();
    final channel = ref.read(sharedTextChannelProvider);
    _subscription = channel.incoming.listen(_handle);

    // The cold-launch share is parked on the platform side before Dart has a
    // handler. Drain it after the first frame, so the router is mounted before
    // anything navigates.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_drain(channel));
    });
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  Future<void> _drain(SharedTextChannel channel) async {
    final intake = await channel.takePending();
    if (intake == null || !mounted) {
      return;
    }
    _handle(intake);
  }

  void _handle(SharedIntake intake) {
    if (intake.id <= _lastHandledId) {
      return; // Already handled: a push and a pull carrying the same share.
    }
    _lastHandledId = intake.id;

    switch (intake) {
      case SharedTextIntake():
        _handleText(intake);
      case SharedImageIntake():
        _handleImage(intake);
    }
  }

  void _handleImage(SharedImageIntake intake) {
    ref.read(analysisServiceProvider.notifier)
      ..cancel() // no-op unless pending
      ..reset(); // clears a terminal attempt
    ref.read(inputControllerProvider.notifier).reset(); // also drops a picture
    ref.read(sharedTextOriginProvider.notifier).clear();
    ref
        .read(screenshotSessionProvider.notifier)
        .receive(picture: intake.picture, refusal: intake.refusal);
    widget.router.go('/screenshot');
  }

  void _handleText(SharedTextIntake intake) {
    if (intake.text.trim().isEmpty) {
      return; // Nothing to check; leave the draft and the route alone.
    }

    // Abort anything the previous text had authorised, before the new text
    // becomes the session text.
    ref.read(analysisServiceProvider.notifier)
      ..cancel() // no-op unless pending
      ..reset(); // clears a terminal attempt

    // A picture from an earlier screenshot check no longer matches the text.
    ref.read(screenshotSessionProvider.notifier).clear();
    ref
      ..read(inputControllerProvider.notifier).onTextChanged(intake.text)
      ..read(sharedTextOriginProvider.notifier).origin = intake.source;

    // `go`, not `push`: reset the stack so nothing holding the old text stays
    // behind it.
    widget.router.go('/input');
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
