// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickfile/app/play_review.dart';
import 'package:kickfile/core/review_prompt_policy.dart';
import 'package:kickfile/storage/json_store.dart';
import 'package:kickfile/storage/settings.dart';

class FakeReview extends PlayReview {
  FakeReview({this.available = true, this.ready = true}) : super(isAndroid: true);
  final bool available;
  final bool ready;
  int prepares = 0;
  int requests = 0; // dialogs launched

  /// Runs while Play prepares, e.g. the user leaves kickFile before Play answers.
  void Function()? whilePreparing;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> prepareReview() async {
    prepares++;
    whilePreparing?.call();
    return ready;
  }

  @override
  Future<bool> launchReview() async {
    requests++;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('kickfile/review');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('PlayReview channel wrapper', () {
    test('no-op off Android: the channel is never called', () async {
      var calls = 0;
      messenger.setMockMethodCallHandler(channel, (_) async => calls++ >= 0);
      final r = PlayReview(isAndroid: false);
      expect(await r.isAvailable(), isFalse);
      expect(await r.prepareReview(), isFalse);
      expect(await r.launchReview(), isFalse);
      expect(calls, 0);
    });

    test('no-op when the channel is missing (no handler registered)', () async {
      final r = PlayReview(isAndroid: true);
      expect(await r.isAvailable(), isFalse);
      expect(await r.prepareReview(), isFalse); // no throw
    });

    test('GitHub/F-Droid build: the foss handler answers false, so no request', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c.method);
        return false;
      });
      final r = PlayReview(isAndroid: true);
      expect(await r.isAvailable(), isFalse);
      await r.prepareReview();
      await r.launchReview();
      expect(calls, ['isAvailable']);
    });

    test('Play build: prepares, then launches; errors stay silent', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c.method);
        if (c.method == 'launchReview') throw PlatformException(code: 'x');
        return true;
      });
      final r = PlayReview(isAndroid: true);
      expect(await r.isAvailable(), isTrue);
      expect(await r.prepareReview(), isTrue);
      expect(await r.launchReview(), isFalse);
      expect(calls, ['isAvailable', 'prepareReview', 'launchReview']);
    });
  });

  test('openPlayListing tries market:// then falls back to https', () async {
    final tried = <String>[];
    expect(await openPlayListing(launch: (u) async {
      tried.add(u.toString());
      if (u.scheme == 'market') throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
      return true;
    }), isTrue);
    expect(tried, [
      'market://details?id=io.github.ukpratik.kickfile',
      'https://play.google.com/store/apps/details?id=io.github.ukpratik.kickfile',
    ]);
    tried.clear();
    await openPlayListing(launch: (u) async {
      tried.add(u.scheme);
      return true;
    });
    expect(tried, ['market']);
  });

  group('ReviewPrompter', () {
    late Directory dir;
    late SettingsStore settings;
    var now = DateTime(2026, 12, 18, 12);
    var canShow = true;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('kf_review_');
      settings = await SettingsStore.load(JsonFile(File('${dir.path}/settings.json')), const Settings(deviceName: 'Phone'));
      now = DateTime(2026, 12, 18, 12);
      canShow = true;
    });
    tearDown(() => dir.deleteSync(recursive: true));

    ReviewPrompter prompter(FakeReview r) => ReviewPrompter(
      settings: settings,
      review: r,
      policy: ReviewPromptPolicy(clock: () => now),
      canShowNow: () => canShow,
      settle: Duration.zero,
    );

    test('asks after the first success, once per session, and saves the state', () async {
      final r = FakeReview();
      final p = prompter(r);
      await p.onTransferSucceeded();
      expect(r.requests, 1);
      await p.onTransferSucceeded();
      expect(r.requests, 1);
      final st = settings.value.review;
      expect(st.transfersCompletedCount, 2);
      expect(st.reviewAskCount, 1);
      expect(st.lastReviewAskEpochDay, isNotNull);
      final reloaded = await SettingsStore.load(JsonFile(File('${dir.path}/settings.json')), const Settings(deviceName: 'x'));
      expect(reloaded.value.review, st);
    });

    test('a new session the same day does not ask; the next day does', () async {
      await prompter(FakeReview()).onTransferSucceeded();
      final second = FakeReview();
      await prompter(second).onTransferSucceeded();
      expect(second.requests, 0);
      now = DateTime(2026, 12, 19, 9);
      await prompter(second).onTransferSucceeded();
      expect(second.requests, 1);
    });

    test('not while busy or in the background; it tries again on a later success', () async {
      final r = FakeReview();
      final p = prompter(r);
      canShow = false;
      await p.onTransferSucceeded();
      expect(r.requests, 0);
      expect(settings.value.review.reviewAskCount, 0);
      canShow = true;
      await p.onTransferSucceeded();
      expect(r.requests, 1);
    });

    test('left kickFile or started a transfer while Play prepared: no dialog, nothing recorded, asks later', () async {
      final r = FakeReview()..whilePreparing = () => canShow = false;
      final p = prompter(r);
      await p.onTransferSucceeded();
      expect(r.prepares, 1);
      expect(r.requests, 0);
      expect(settings.value.review.reviewAskCount, 0);
      expect(settings.value.review.lastReviewAskEpochDay, isNull);
      expect(p.askedThisSession, isFalse);
      r.whilePreparing = null;
      canShow = true;
      await p.onTransferSucceeded();
      expect(r.requests, 1);
      expect(settings.value.review.reviewAskCount, 1);
    });

    test('Play not ready: no dialog, nothing recorded, no retry this session', () async {
      final r = FakeReview(ready: false);
      final p = prompter(r);
      await p.onTransferSucceeded();
      await p.onTransferSucceeded();
      expect(r.prepares, 1);
      expect(r.requests, 0);
      expect(settings.value.review.reviewAskCount, 0);
    });

    test('non-Play build: no request and nothing stored', () async {
      final r = FakeReview(available: false);
      await prompter(r).onTransferSucceeded();
      expect(r.requests, 0);
      expect(settings.value.review, const ReviewState());
    });

    test('manual Rate on Google Play opens the listing and stops prompts', () async {
      final r = FakeReview();
      final p = prompter(r);
      Uri? opened;
      await p.rateManually(launch: (u) async {
        opened = u;
        return true;
      });
      expect(opened?.scheme, 'market');
      expect(settings.value.review.rateTappedManually, isTrue);
      await p.onTransferSucceeded();
      expect(r.requests, 0);
    });
  });
}
