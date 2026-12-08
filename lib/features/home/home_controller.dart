/// S01 Home actions (T050).
///
/// Feature 010 removed the saved-report count this file also held: there is no
/// history store, and a result lives in memory only while it is on screen
/// (Constitution VI), so the count was always zero.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';

/// Starts a new check: clears any text left over from a previous session and
/// opens the input screen.
///
/// Resetting here means a new check always begins from an empty field, so one
/// session's suspicious text can never be submitted as part of the next.
void startNewCheck(WidgetRef ref, BuildContext context) {
  ref.read(inputControllerProvider.notifier).reset();
  unawaited(context.push('/input'));
}

/// Starts a screenshot check (FR-03, PRD Amendment 008): clears the previous
/// session's text and picture, then opens the screenshot screen. Opening it
/// reads nothing and sends nothing.
void startScreenshotCheck(WidgetRef ref, BuildContext context) {
  ref.read(inputControllerProvider.notifier).reset();
  ref.read(screenshotSessionProvider.notifier).clear();
  unawaited(context.push('/screenshot'));
}

/// Opens the AI-free link check (FR-24).
///
/// Takes no [WidgetRef]: the link-check screen holds its paste text in widget
/// state, which is created empty, so there is nothing to reset here. The
/// *result* of a previous check is reset when the user leaves that flow.
void startLinkCheck(BuildContext context) {
  unawaited(context.push('/link'));
}
