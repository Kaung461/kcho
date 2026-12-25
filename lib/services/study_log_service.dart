import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Tracks how many quiz answers were recorded on each calendar day, for the
/// Home streak strip and (later) the Progress screen's "today / all-time"
/// stats. Stored as a single `yyyy-MM-dd -> count` map in its own Hive box
/// — no custom HiveObject/typeId needed since it's just Dart primitives.
class StudyLogService {
  StudyLogService(this._box);

  static const String boxName = 'study_log';
  static const String _mapKey = 'log';

  final Box<dynamic> _box;

  ValueListenable<Box<dynamic>> listenable() => _box.listenable();

  Map<String, int> _read() {
    final raw = _box.get(_mapKey);
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key as String, value as int));
    }
    return {};
  }

  String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Call whenever a quiz answer is recorded.
  Future<void> recordReview([DateTime? when]) async {
    final log = _read();
    final key = _dateKey(when ?? DateTime.now());
    log[key] = (log[key] ?? 0) + 1;
    await _box.put(_mapKey, log);
  }

  int reviewedOn(DateTime day) => _read()[_dateKey(day)] ?? 0;

  int get reviewedToday => reviewedOn(DateTime.now());

  /// Monday/Saturday are the 「本」 book's rest days (see
  /// speedmaster_schedule.dart) — [currentStreak] passes through them
  /// without requiring a review and without breaking the streak.
  bool _isRestDay(DateTime day) => day.weekday == DateTime.monday || day.weekday == DateTime.saturday;

  /// Consecutive days with at least one review, ending today — or ending
  /// yesterday if today's review hasn't happened yet, so the streak
  /// doesn't appear broken before the day is over. Monday/Saturday are
  /// skipped over regardless of whether they have a review (rest days).
  int get currentStreak {
    final log = _read();
    bool studied(DateTime d) => (log[_dateKey(d)] ?? 0) > 0;

    var day = DateTime.now();
    if (!studied(day) && !_isRestDay(day)) {
      day = day.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (true) {
      if (_isRestDay(day)) {
        day = day.subtract(const Duration(days: 1));
        continue;
      }
      if (!studied(day)) break;
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Total number of distinct days with at least one review.
  int get daysStudied => _read().values.where((v) => v > 0).length;

  /// Review counts for the last [n] days (oldest first, today last).
  List<int> lastNDays(int n) {
    final log = _read();
    final now = DateTime.now();
    return [
      for (var i = n - 1; i >= 0; i--) log[_dateKey(now.subtract(Duration(days: i)))] ?? 0,
    ];
  }
}
