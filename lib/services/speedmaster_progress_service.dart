import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// One スピードマスター Unit's progress — see [SpeedmasterProgressService].
class SpeedmasterProgress {
  const SpeedmasterProgress({
    required this.part,
    required this.unit,
    required this.lastStudiedAt,
    required this.updatedAt,
    this.completedAt,
    this.bestScore,
  });

  final int part;
  final int unit;

  /// When this Unit's quiz/flashcard session most recently ended —
  /// recorded regardless of pass/fail (see Wednesday's review-target rule
  /// in speedmaster_schedule.dart).
  final DateTime lastStudiedAt;

  /// First time this Unit's quiz session scored >= 80%; null if never
  /// completed. Kept as the *first* completion date even if re-studied
  /// later.
  final DateTime? completedAt;

  /// Highest score fraction (0.0-1.0) achieved across all passing sessions.
  final double? bestScore;

  /// Last local modification time — used the same way as
  /// [Entry.updatedAt]: to break ties when SyncService merges the same
  /// Unit's progress edited on two different devices.
  final DateTime updatedAt;

  bool get isCompleted => completedAt != null;

  Map<String, dynamic> toJson() => {
        'part': part,
        'unit': unit,
        'lastStudiedAt': lastStudiedAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'bestScore': bestScore,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory SpeedmasterProgress.fromJson(Map<String, dynamic> json) => SpeedmasterProgress(
        part: json['part'] as int,
        unit: json['unit'] as int,
        lastStudiedAt: DateTime.parse(json['lastStudiedAt'] as String),
        completedAt:
            json['completedAt'] == null ? null : DateTime.parse(json['completedAt'] as String),
        bestScore: (json['bestScore'] as num?)?.toDouble(),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

/// Hive box key (and Firestore doc id, via SyncService) for one Unit's
/// progress record.
String speedmasterProgressKey(int part, int unit) => 'p${part}_u$unit';

/// Tracks per-Unit study progress for the 「本」 feature — separate from
/// [Entry] (which holds the words themselves), since a Unit can have words
/// pasted in long before it's ever been studied. One Hive entry per Unit,
/// mirrored to Firestore by SyncService the same way EntryRepository
/// mirrors Entry — last-write-wins by [SpeedmasterProgress.updatedAt].
class SpeedmasterProgressService {
  SpeedmasterProgressService(this._box);

  static const String boxName = 'speedmaster_progress';

  final Box<dynamic> _box;

  ValueListenable<Box<dynamic>> listenable() => _box.listenable();

  SpeedmasterProgress? get(int part, int unit) => _read(speedmasterProgressKey(part, unit));

  SpeedmasterProgress? _read(String key) {
    final raw = _box.get(key);
    if (raw is! Map) return null;
    return SpeedmasterProgress.fromJson(Map<String, dynamic>.from(raw));
  }

  List<SpeedmasterProgress> all() => _box.keys
      .cast<String>()
      .map(_read)
      .whereType<SpeedmasterProgress>()
      .toList(growable: false);

  bool isCompleted(int part, int unit) => get(part, unit)?.isCompleted ?? false;

  /// Clears a Unit's progress record entirely — used when "このUnitを全部
  /// 削除" removes every word in the Unit, so a re-pasted Unit later
  /// starts fresh rather than already showing as completed.
  Future<void> clear(int part, int unit) => _box.delete(speedmasterProgressKey(part, unit));

  /// Records the end of a Unit session — called regardless of pass/fail.
  /// [score] is a 0.0-1.0 fraction. `lastStudiedAt` always updates;
  /// `completedAt` is set once (first pass only) and `bestScore` only
  /// moves up, both only on a passing (>= 80%) session.
  Future<void> recordSession(int part, int unit, double score) async {
    final existing = get(part, unit);
    final now = DateTime.now();
    final passed = score >= 0.8;
    final updated = SpeedmasterProgress(
      part: part,
      unit: unit,
      lastStudiedAt: now,
      completedAt: existing?.completedAt ?? (passed ? now : null),
      bestScore: passed ? max(existing?.bestScore ?? 0, score) : existing?.bestScore,
      updatedAt: now,
    );
    await _box.put(speedmasterProgressKey(part, unit), updated.toJson());
  }
}
