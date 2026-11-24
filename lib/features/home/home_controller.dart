/// S01 Home state (T050).
///
/// The saved-report count is structurally zero in this slice: there is no
/// history store, and a report is held only in memory while the report screen
/// is on top (Constitution VI). It is modelled as a count rather than
/// hard-coded in the view so the history slice can replace the notifier
/// without touching the screen.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/features/input/input_controller.dart';

/// Exposes the home screen's saved-report count.
class HomeController extends Notifier<int> {
  @override
  int build() => 0;
}

/// Provides the (always zero in this slice) saved-report count.
final homeControllerProvider =
    NotifierProvider<HomeController, int>(HomeController.new);

/// Starts a new check: clears any text left over from a previous session and
/// opens the input screen.
///
/// Resetting here means a new check always begins from an empty field, so one
/// session's suspicious text can never be submitted as part of the next.
void startNewCheck(WidgetRef ref, BuildContext context) {
  ref.read(inputControllerProvider.notifier).reset();
  unawaited(context.push('/input'));
}

/// Opens the AI-free link check (FR-24).
///
/// Takes no [WidgetRef]: the link-check screen holds its paste text in widget
/// state, which is created empty, so there is nothing to reset here. The
/// *result* of a previous check is reset when the user leaves that flow.
void startLinkCheck(BuildContext context) {
  unawaited(context.push('/link'));
}
