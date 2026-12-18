// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/log.dart';
import '../core/review_prompt_policy.dart';
import '../storage/settings.dart';

const kPlayPackage = 'io.github.ukpratik.kickfile';

/// Google Play's in-app review, over the `kickfile/review` channel.
///
/// Only the Play build (`-PkickfilePlay=true`) compiles the real Kotlin handler
/// (android/app/src/play). The GitHub/F-Droid build has a no-op handler that says "not
/// available", and desktop has no handler at all: every call here is then a silent no-op.
class PlayReview {
  PlayReview({MethodChannel? channel, bool? isAndroid})
    : _ch = channel ?? const MethodChannel('kickfile/review'),
      _android = isAndroid ?? Platform.isAndroid;

  final MethodChannel _ch;
  final bool _android;
  Future<bool>? _available;

  /// True only in the Google Play build on Android. Cached.
  Future<bool> isAvailable() => _available ??= _ask();

  Future<bool> _ask() async {
    if (!_android) return false;
    try {
      return await _ch.invokeMethod<bool>('isAvailable') ?? false;
    } catch (_) {
      return false; // MissingPluginException or PlatformException
    }
  }

  /// Step 1: asks Play for a review flow (an IPC to the Play Store; it can take a while).
  /// True when Play is ready to show its dialog.
  Future<bool> prepareReview() => _call('prepareReview');

  /// Step 2: shows Play's rating dialog, prepared by [prepareReview]. The native side also refuses
  /// unless kickFile is in front. Play may show nothing; we never learn either way.
  Future<bool> launchReview() => _call('launchReview');

  Future<bool> _call(String method) async {
    if (!await isAvailable()) return false;
    try {
      return await _ch.invokeMethod<bool>(method) ?? false;
    } catch (e) {
      log.info('review', '$method failed ${e.runtimeType}');
      return false;
    }
  }
}

/// Opens kickFile's Play listing: the Play Store app first, the website if it isn't there.
Future<bool> openPlayListing({Future<bool> Function(Uri uri)? launch}) async {
  final go = launch ?? (u) => launchUrl(u, mode: LaunchMode.externalApplication);
  try {
    if (await go(Uri.parse('market://details?id=$kPlayPackage'))) return true;
  } catch (_) {}
  try {
    return await go(Uri.parse('https://play.google.com/store/apps/details?id=$kPlayPackage'));
  } catch (_) {
    return false;
  }
}

/// Decides when to ask for a rating after a successful transfer (see [ReviewPromptPolicy]).
/// Everything fails silently: a rating prompt must never get in the way of a transfer.
class ReviewPrompter {
  ReviewPrompter({
    required this.settings,
    PlayReview? review,
    ReviewPromptPolicy? policy,
    bool Function()? canShowNow,
    this.settle = const Duration(milliseconds: 1500),
  }) : review = review ?? PlayReview(),
       policy = policy ?? ReviewPromptPolicy(),
       _canShowNow = canShowNow ?? _resumed;

  final SettingsStore settings;
  final PlayReview review;
  final ReviewPromptPolicy policy;

  /// Wait after success so the "Sent"/"Received" card is on screen first (a natural pause).
  final Duration settle;
  final bool Function() _canShowNow;
  bool _askedThisSession = false;

  static bool _resumed() => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @visibleForTesting
  bool get askedThisSession => _askedThisSession;

  /// A send or receive (a whole batch) finished with every item done.
  Future<void> onTransferSucceeded() async {
    try {
      if (!await review.isAvailable()) return;
      await _save(policy.recordTransfer(settings.value.review));
      if (!policy.shouldAsk(settings.value.review, askedThisSession: _askedThisSession)) return;
      await Future<void>.delayed(settle);
      // Not while another transfer runs, a system dialog is up, or the app is in the background.
      if (!_canShowNow()) return;
      if (!policy.shouldAsk(settings.value.review, askedThisSession: _askedThisSession)) return;
      _askedThisSession = true; // one try per session, even when Play isn't ready
      if (!await review.prepareReview()) return;
      // Play answered asynchronously: the user may have left kickFile or started a transfer meanwhile.
      // Then don't show it (it would land over another app or a transfer) and try on a later success.
      if (!_canShowNow()) {
        _askedThisSession = false;
        return;
      }
      await _save(policy.recordAsk(settings.value.review));
      await review.launchReview();
    } catch (e) {
      log.info('review', 'skipped ${e.runtimeType}');
    }
  }

  /// "Rate on Google Play" in Settings: open the listing and never prompt again.
  Future<void> rateManually({Future<bool> Function(Uri uri)? launch}) async {
    try {
      await _save(policy.recordManualRate(settings.value.review));
    } catch (_) {}
    await openPlayListing(launch: launch);
  }

  Future<void> _save(ReviewState r) => settings.update((s) => s.copyWith(review: r));
}
