// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';

/// What this install knows about the Google Play rating prompt. Kept in settings.json.
///
/// Google's In-App Review API never says whether the user rated or whether a dialog was
/// even shown, so this only counts our own asks.
@immutable
class ReviewState {
  const ReviewState({
    this.transfersCompletedCount = 0,
    this.lastReviewAskEpochDay,
    this.reviewAskCount = 0,
    this.rateTappedManually = false,
  });

  /// Successful sends and receives; a batch counts as one.
  final int transfersCompletedCount;

  /// Local calendar day (days since 1970-01-01) of the last ask; null = never asked.
  final int? lastReviewAskEpochDay;
  final int reviewAskCount;

  /// The user opened the Play listing from Settings: never ask again.
  final bool rateTappedManually;

  ReviewState copyWith({int? transfersCompletedCount, int? lastReviewAskEpochDay, int? reviewAskCount, bool? rateTappedManually}) =>
      ReviewState(
        transfersCompletedCount: transfersCompletedCount ?? this.transfersCompletedCount,
        lastReviewAskEpochDay: lastReviewAskEpochDay ?? this.lastReviewAskEpochDay,
        reviewAskCount: reviewAskCount ?? this.reviewAskCount,
        rateTappedManually: rateTappedManually ?? this.rateTappedManually,
      );

  Map<String, Object?> toJson() => {
    'transfersCompletedCount': transfersCompletedCount,
    'lastReviewAskEpochDay': lastReviewAskEpochDay,
    'reviewAskCount': reviewAskCount,
    'rateTappedManually': rateTappedManually,
  };

  static ReviewState fromJson(Object? j) {
    if (j is! Map) return const ReviewState();
    int? asInt(Object? v) => v is int && v >= 0 ? v : null;
    return ReviewState(
      transfersCompletedCount: asInt(j['transfersCompletedCount']) ?? 0,
      lastReviewAskEpochDay: asInt(j['lastReviewAskEpochDay']),
      reviewAskCount: asInt(j['reviewAskCount']) ?? 0,
      rateTappedManually: j['rateTappedManually'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewState &&
      other.transfersCompletedCount == transfersCompletedCount &&
      other.lastReviewAskEpochDay == lastReviewAskEpochDay &&
      other.reviewAskCount == reviewAskCount &&
      other.rateTappedManually == rateTappedManually;

  @override
  int get hashCode => Object.hash(transfersCompletedCount, lastReviewAskEpochDay, reviewAskCount, rateTappedManually);
}

/// When kickFile may ask Google Play to show its rating dialog. Pure Dart; the clock is injectable.
///
/// - only after at least [minTransfers] successful transfers;
/// - at most once per local calendar day, and at most once per app session;
/// - never more than [maxAsks] times per install;
/// - never again once the user opened the Play listing themselves.
class ReviewPromptPolicy {
  ReviewPromptPolicy({DateTime Function()? clock, this.minTransfers = 1, this.maxAsks = 5}) : clock = clock ?? DateTime.now;

  final DateTime Function() clock;
  final int minTransfers;
  final int maxAsks;

  /// Today's local calendar day as days since 1970-01-01 (DST-safe: computed in UTC).
  int today() {
    final now = clock();
    return DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  }

  ReviewState recordTransfer(ReviewState s) => s.copyWith(transfersCompletedCount: s.transfersCompletedCount + 1);

  bool shouldAsk(ReviewState s, {required bool askedThisSession}) {
    if (s.rateTappedManually) return false;
    if (askedThisSession) return false;
    if (s.transfersCompletedCount < minTransfers) return false;
    if (s.reviewAskCount >= maxAsks) return false;
    final last = s.lastReviewAskEpochDay;
    return last == null || today() != last;
  }

  ReviewState recordAsk(ReviewState s) => s.copyWith(lastReviewAskEpochDay: today(), reviewAskCount: s.reviewAskCount + 1);

  ReviewState recordManualRate(ReviewState s) => s.copyWith(rateTappedManually: true);
}
