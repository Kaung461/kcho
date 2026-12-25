/// Pure "today's plan" + pacing logic for the 「本」 feature's Book card /
/// Book screen. No Flutter/Hive/Firestore dependency — independently
/// testable by passing in whatever `now` and progress/word-presence data
/// a test wants.
library;

import 'speedmaster_import.dart';
import 'speedmaster_progress_service.dart';

/// Fixed pace: 1 Unit per Tue/Thu/Fri starting from this date (a Tuesday).
/// A hardcoded personal study-plan constant, not a user setting.
final DateTime kSpeedmasterStartDate = DateTime(2026, 12, 29);

int get kSpeedmasterTotalUnits =>
    kSpeedmasterUnitCounts.values.fold(0, (sum, count) => sum + count);

enum SpeedmasterDayKind { newUnit, review, weeklyTest, rest }

/// Today's 「本」 schedule — what the Home "本" card / Book screen header
/// should show. [part]/[unit] are set for [SpeedmasterDayKind.newUnit] and
/// [SpeedmasterDayKind.review]; [weeklyTestUnits] for
/// [SpeedmasterDayKind.weeklyTest].
class SpeedmasterTodayPlan {
  const SpeedmasterTodayPlan({
    required this.kind,
    required this.message,
    this.part,
    this.unit,
    this.weeklyTestUnits = const [],
  });

  final SpeedmasterDayKind kind;
  final String message;
  final int? part;
  final int? unit;
  final List<(int, int)> weeklyTestUnits;
}

/// How far actual Unit completions are from the fixed Tue/Thu/Fri pace.
class SpeedmasterPaceStatus {
  const SpeedmasterPaceStatus({required this.expectedCompleted, required this.actualCompleted});

  final int expectedCompleted;
  final int actualCompleted;

  bool get onSchedule => actualCompleted >= expectedCompleted;
  int get behindBy => onSchedule ? 0 : expectedCompleted - actualCompleted;
  String get message => onSchedule ? '予定どおり' : '予定より $behindBy Unit 遅れ';
}

/// All (part, unit) pairs in learning order: Part1 Unit1..49, then Part2
/// Unit1..20.
List<(int, int)> speedmasterUnitsInOrder() => [
      for (final part in kSpeedmasterUnitCounts.keys.toList()..sort())
        for (var unit = 1; unit <= kSpeedmasterUnitCounts[part]!; unit++) (part, unit),
    ];

/// The lowest-numbered Unit (Part1 before Part2) that has words pasted in
/// but isn't completed yet — null if every Unit with words is already
/// completed (or no Unit has words at all).
(int, int)? speedmasterNextIncompleteUnit({
  required Set<(int, int)> unitsWithWords,
  required Set<(int, int)> completedUnits,
}) {
  for (final key in speedmasterUnitsInOrder()) {
    if (unitsWithWords.contains(key) && !completedUnits.contains(key)) return key;
  }
  return null;
}

bool _isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

SpeedmasterTodayPlan _newUnitPlan(Set<(int, int)> unitsWithWords, Set<(int, int)> completedUnits) {
  final next = speedmasterNextIncompleteUnit(unitsWithWords: unitsWithWords, completedUnits: completedUnits);
  if (next == null) {
    return const SpeedmasterTodayPlan(kind: SpeedmasterDayKind.newUnit, message: '次のUnitを貼り付けてください');
  }
  return SpeedmasterTodayPlan(
    kind: SpeedmasterDayKind.newUnit,
    part: next.$1,
    unit: next.$2,
    message: 'Part${next.$1} Unit${next.$2}（新）',
  );
}

/// Today's plan, per the fixed weekly rhythm:
/// - Tue/Thu/Fri: next incomplete Unit that has words (new).
/// - Wed: the Unit whose `lastStudiedAt` was exactly yesterday (review,
///   pass/fail doesn't matter) — falls back to the same "next incomplete
///   Unit (new)" as Tue/Thu/Fri when nothing was studied yesterday.
/// - Sun: a combined test of every Unit *completed* (>= 80%) this week
///   (日〜土, same week definition as the Home streak strip).
/// - Mon/Sat: rest day.
SpeedmasterTodayPlan speedmasterTodayPlan({
  required DateTime now,
  required List<SpeedmasterProgress> progress,
  required Set<(int, int)> unitsWithWords,
}) {
  final completedUnits = {
    for (final p in progress.where((p) => p.isCompleted)) (p.part, p.unit),
  };

  switch (now.weekday) {
    case DateTime.monday:
    case DateTime.saturday:
      return const SpeedmasterTodayPlan(kind: SpeedmasterDayKind.rest, message: '今日は休みです');

    case DateTime.wednesday:
      final yesterday = now.subtract(const Duration(days: 1));
      final studiedYesterday = progress.where((p) => _isSameDay(p.lastStudiedAt, yesterday)).toList()
        ..sort((a, b) => b.lastStudiedAt.compareTo(a.lastStudiedAt));
      if (studiedYesterday.isEmpty) {
        return _newUnitPlan(unitsWithWords, completedUnits);
      }
      final target = studiedYesterday.first;
      return SpeedmasterTodayPlan(
        kind: SpeedmasterDayKind.review,
        part: target.part,
        unit: target.unit,
        message: 'Part${target.part} Unit${target.unit}の復習',
      );

    case DateTime.sunday:
      final startOfWeek = now.subtract(Duration(days: now.weekday % 7));
      final weekStart = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
      final thisWeekCompleted = [
        for (final p in progress)
          if (p.completedAt != null && !p.completedAt!.isBefore(weekStart)) (p.part, p.unit),
      ];
      if (thisWeekCompleted.isEmpty) {
        return const SpeedmasterTodayPlan(
          kind: SpeedmasterDayKind.weeklyTest,
          message: '今週学んだUnitはまだありません',
        );
      }
      return SpeedmasterTodayPlan(
        kind: SpeedmasterDayKind.weeklyTest,
        weeklyTestUnits: thisWeekCompleted,
        message: '今週のまとめテスト（${thisWeekCompleted.length} Unit）',
      );

    default: // Tuesday, Thursday, Friday
      return _newUnitPlan(unitsWithWords, completedUnits);
  }
}

/// [actualCompleted] = how many Units are completed overall (not just this
/// week) — compare against the fixed Tue/Thu/Fri pace since
/// [kSpeedmasterStartDate].
/// [expectedCompleted] counts Tue/Thu/Fri dates strictly *before* [now] —
/// i.e. through yesterday, not through today — so the pace indicator
/// doesn't already read "1 Unit behind" on e.g. Tuesday morning before
/// that day's Unit has been studied. Also capped at
/// [kSpeedmasterTotalUnits], since there's nothing left to be "on pace"
/// for once every Unit exists.
SpeedmasterPaceStatus speedmasterPaceStatus({
  required DateTime now,
  required int actualCompleted,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final start = DateTime(kSpeedmasterStartDate.year, kSpeedmasterStartDate.month, kSpeedmasterStartDate.day);
  final yesterday = today.subtract(const Duration(days: 1));
  if (yesterday.isBefore(start)) {
    return SpeedmasterPaceStatus(expectedCompleted: 0, actualCompleted: actualCompleted);
  }
  var expected = 0;
  for (var day = start; !day.isAfter(yesterday); day = day.add(const Duration(days: 1))) {
    if (day.weekday == DateTime.tuesday || day.weekday == DateTime.thursday || day.weekday == DateTime.friday) {
      expected++;
    }
  }
  if (expected > kSpeedmasterTotalUnits) expected = kSpeedmasterTotalUnits;
  return SpeedmasterPaceStatus(expectedCompleted: expected, actualCompleted: actualCompleted);
}
