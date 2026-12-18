// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:kickfile/core/review_prompt_policy.dart';
import 'package:kickfile/storage/settings.dart';

void main() {
  var now = DateTime(2026, 12, 18, 10);
  final policy = ReviewPromptPolicy(clock: () => now);

  setUp(() => now = DateTime(2026, 12, 18, 10));

  ReviewState afterTransfers(int n) => ReviewState(transfersCompletedCount: n);

  test('nothing before the first completed transfer, eligible from the first', () {
    expect(policy.shouldAsk(const ReviewState(), askedThisSession: false), isFalse);
    final one = policy.recordTransfer(const ReviewState());
    expect(one.transfersCompletedCount, 1);
    expect(policy.shouldAsk(one, askedThisSession: false), isTrue);
  });

  test('at most once per session', () {
    expect(policy.shouldAsk(afterTransfers(3), askedThisSession: true), isFalse);
  });

  test('at most once per calendar day, again the next day', () {
    var s = policy.recordAsk(afterTransfers(1));
    expect(s.reviewAskCount, 1);
    expect(s.lastReviewAskEpochDay, policy.today());
    now = DateTime(2026, 12, 18, 23, 59);
    expect(policy.shouldAsk(s, askedThisSession: false), isFalse);
    now = DateTime(2026, 12, 19, 0, 1); // two minutes later, but a new day
    expect(policy.shouldAsk(s, askedThisSession: false), isTrue);
    s = policy.recordAsk(s);
    expect(s.reviewAskCount, 2);
    expect(policy.shouldAsk(s, askedThisSession: false), isFalse);
  });

  test('the day is the local calendar day across a DST change', () {
    now = DateTime(2026, 3, 29, 0, 30);
    final a = policy.today();
    now = DateTime(2026, 3, 29, 23, 30);
    expect(policy.today(), a);
    now = DateTime(2026, 3, 30, 0, 30);
    expect(policy.today(), a + 1);
  });

  test('stops after 5 asks per install', () {
    var s = afterTransfers(10);
    for (var day = 0; day < 5; day++) {
      now = DateTime(2026, 12, 18 + day, 12);
      expect(policy.shouldAsk(s, askedThisSession: false), isTrue, reason: 'ask ${day + 1}');
      s = policy.recordAsk(s);
    }
    now = DateTime(2027, 6, 1);
    expect(s.reviewAskCount, 5);
    expect(policy.shouldAsk(s, askedThisSession: false), isFalse);
  });

  test('never again after the manual Rate on Google Play', () {
    final s = policy.recordManualRate(afterTransfers(2));
    expect(s.rateTappedManually, isTrue);
    now = DateTime(2030);
    expect(policy.shouldAsk(s, askedThisSession: false), isFalse);
  });

  test('state survives settings.json, and bad values fall back to defaults', () {
    const s = ReviewState(transfersCompletedCount: 4, lastReviewAskEpochDay: 20805, reviewAskCount: 2, rateTappedManually: true);
    final settings = const Settings(deviceName: 'x').copyWith(review: s);
    final back = Settings.fromJson(settings.toJson(), const Settings(deviceName: 'y'));
    expect(back.review, s);
    expect(Settings.fromJson({'deviceName': 'z'}, const Settings(deviceName: 'y')).review, const ReviewState());
    expect(
      ReviewState.fromJson({'transfersCompletedCount': 'a', 'reviewAskCount': -1, 'rateTappedManually': 'yes'}),
      const ReviewState(),
    );
  });
}
