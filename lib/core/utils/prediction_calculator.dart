import 'date_utils.dart';

enum PredictionStatus { upcoming, missed, completed }

/// Strategy for weekday alignment if the calculated target is not preferred.
enum WeekdayAlignmentMode {
  /// Aligns to the closest preferred day.
  closest,

  /// Aligns forward to the next preferred day.
  upcoming,
}

typedef SaturdayAlignmentMode = WeekdayAlignmentMode;

/// Pure and unit-testable algorithm for calculating upcoming confession dates.
///
/// Rules:
/// 1. Takes the latest effective confession date as the reference.
/// 2. Projects forward by adding the configured number of weeks.
/// 3. Aligns the first projection to the preferred weekday.
/// 4. Repeats the configured interval from that weekday forward for 6 months.
class PredictionCalculator {
  PredictionCalculator._();

  /// Default cycle interval in days (3 weeks).
  static const int cycleDays = 21;
  static const int defaultCycleWeeks = 3;

  /// Default projection horizon in months.
  static const int defaultHorizonMonths = 6;

  /// Aligns a date to [preferredWeekday] using the selected alignment mode.
  static DateTime alignToWeekday(
    DateTime date, {
    required int preferredWeekday,
    WeekdayAlignmentMode mode = WeekdayAlignmentMode.closest,
  }) {
    if (preferredWeekday < DateTime.monday ||
        preferredWeekday > DateTime.sunday) {
      throw ArgumentError.value(
        preferredWeekday,
        'preferredWeekday',
        'Le jour préféré doit être compris entre 1 et 7.',
      );
    }
    final normalized = RenovoDateUtils.normalizeDate(date);
    final daysToTarget = (preferredWeekday - normalized.weekday + 7) % 7;

    if (daysToTarget == 0) {
      return normalized;
    }

    if (mode == WeekdayAlignmentMode.upcoming) {
      return normalized.add(Duration(days: daysToTarget));
    }

    final daysBack = 7 - daysToTarget;
    if (daysToTarget <= daysBack) {
      return normalized.add(Duration(days: daysToTarget));
    } else {
      return normalized.subtract(Duration(days: daysBack));
    }
  }

  /// Backwards-compatible Saturday helper.
  static DateTime alignToSaturday(
    DateTime date, {
    WeekdayAlignmentMode mode = WeekdayAlignmentMode.closest,
  }) => alignToWeekday(date, preferredWeekday: DateTime.saturday, mode: mode);

  /// Calculates predicted confession dates for the next [monthsAhead] months
  /// based on [latestConfessionDate].
  ///
  /// Returns an empty list if [latestConfessionDate] is null.
  /// Every generated date lands on [preferredWeekday].
  static List<DateTime> calculatePredictions({
    required DateTime? latestConfessionDate,
    int monthsAhead = defaultHorizonMonths,
    int cycleWeeks = defaultCycleWeeks,
    int preferredWeekday = DateTime.saturday,
    WeekdayAlignmentMode alignmentMode = WeekdayAlignmentMode.closest,
    DateTime? now,
  }) {
    if (cycleWeeks < 1 || cycleWeeks > 12) {
      throw ArgumentError.value(
        cycleWeeks,
        'cycleWeeks',
        'Cycle must be between 1 and 12 weeks.',
      );
    }
    if (preferredWeekday < DateTime.monday ||
        preferredWeekday > DateTime.sunday) {
      throw ArgumentError.value(
        preferredWeekday,
        'preferredWeekday',
        'Le jour préféré doit être compris entre 1 et 7.',
      );
    }
    if (latestConfessionDate == null) {
      return const [];
    }

    final cycleDuration = Duration(days: cycleWeeks * 7);
    final normalizedLatest = RenovoDateUtils.normalizeDate(
      latestConfessionDate,
    );
    // Horizon limit: 6 months from reference (e.g., 183 days)
    var horizonEnd = DateTime(
      normalizedLatest.year,
      normalizedLatest.month + monthsAhead,
      normalizedLatest.day,
    );
    if (now != null) {
      final currentHorizonEnd = DateTime(
        now.year,
        now.month + monthsAhead,
        now.day,
      );
      if (currentHorizonEnd.isAfter(horizonEnd)) {
        horizonEnd = currentHorizonEnd;
      }
    }

    final predictions = <DateTime>[];

    // 1. Calculate the first target using the configured interval.
    final firstRawTarget = normalizedLatest.add(cycleDuration);

    // 2. Align to the preferred weekday.
    var currentTarget = alignToWeekday(
      firstRawTarget,
      preferredWeekday: preferredWeekday,
      mode: alignmentMode,
    );

    // If alignment lands on or before the latest confession date, advance by
    // the configured interval.
    while (!currentTarget.isAfter(normalizedLatest)) {
      currentTarget = currentTarget.add(cycleDuration);
    }

    // 3. Repeat the interval from this preferred weekday for the horizon.
    while (!currentTarget.isAfter(horizonEnd)) {
      predictions.add(currentTarget);
      currentTarget = currentTarget.add(cycleDuration);
    }

    return predictions;
  }

  static PredictionStatus statusForDate({
    required DateTime date,
    required Iterable<DateTime> completedDates,
    required DateTime now,
  }) {
    final normalizedDate = RenovoDateUtils.normalizeDate(date);
    if (completedDates.any(
      (completedDate) =>
          RenovoDateUtils.normalizeDate(completedDate) == normalizedDate,
    )) {
      return PredictionStatus.completed;
    }

    final missedAt = normalizedDate.add(const Duration(hours: 72));
    return now.isAfter(missedAt)
        ? PredictionStatus.missed
        : PredictionStatus.upcoming;
  }
}
