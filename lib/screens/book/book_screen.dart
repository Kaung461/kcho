import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';

import '../../app_scope.dart';
import '../../models/entry.dart';
import '../../services/entry_repository.dart';
import '../../services/speedmaster_import.dart';
import '../../services/speedmaster_progress_service.dart';
import '../../services/speedmaster_schedule.dart';
import '../../theme/app_colors.dart';
import '../../widgets/add_entry_action_sheet.dart';
import '../../widgets/more_menu_button.dart';
import 'unit_word_list_screen.dart';
import 'word_session_screen.dart';

/// 「本」screen: a Unit grid for スピードマスター, plus today's plan and
/// progress-vs-pace, per speedmaster_schedule.dart. Tapping a Unit reuses
/// FlashcardView/QuizView via [WordSessionScreen] — no new study UI.
class BookScreen extends StatelessWidget {
  const BookScreen({super.key});

  Future<void> _openUnit(
    BuildContext context,
    EntryRepository repo,
    SpeedmasterProgressService progressService,
    int part,
    int unit,
  ) async {
    final entries = repo
        .all()
        .where((e) => e.source == kSpeedmasterSource && e.part == part && e.unit == unit)
        .toList();
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => WordSessionScreen(
          title: 'Part$part Unit$unit',
          entries: entries,
          onSessionEnd: (score, total) async {
            final fraction = total == 0 ? 0.0 : score / total;
            await progressService.recordSession(part, unit, fraction);
            if (fraction >= 0.8) {
              await repo.markInReview([for (final e in entries) e.id]);
            }
          },
        ),
      ),
    );
  }

  Future<void> _openUnitWordList(BuildContext context, int part, int unit) async {
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => UnitWordListScreen(part: part, unit: unit),
      ),
    );
  }

  Future<void> _openWeeklyTest(
    BuildContext context,
    EntryRepository repo,
    List<(int, int)> units,
  ) async {
    final unitSet = units.toSet();
    final entries = repo
        .all()
        .where((e) => e.source == kSpeedmasterSource && unitSet.contains((e.part, e.unit)))
        .toList();
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => WordSessionScreen(title: '今週のまとめテスト', entries: entries),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final progressService = AppScope.speedmasterProgressOf(context);

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('本'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => showAddEntryActionSheet(context),
              child: const Icon(CupertinoIcons.add_circled, color: AppColors.hankoRed),
            ),
            const MoreMenuButton(),
          ],
        ),
      ),
      child: SafeArea(
        child: ValueListenableBuilder<Box<Entry>>(
          valueListenable: repo.listenable(),
          builder: (context, _, __) => ValueListenableBuilder<Box<dynamic>>(
            valueListenable: progressService.listenable(),
            builder: (context, _, __) {
              final allEntries = repo.all().where((e) => e.source == kSpeedmasterSource).toList();
              final wordCounts = <(int, int), int>{};
              for (final e in allEntries) {
                final key = (e.part!, e.unit!);
                wordCounts[key] = (wordCounts[key] ?? 0) + 1;
              }
              final progress = progressService.all();
              final completedUnits = {
                for (final p in progress.where((p) => p.isCompleted)) (p.part, p.unit),
              };

              final now = DateTime.now();
              final plan = speedmasterTodayPlan(
                now: now,
                progress: progress,
                unitsWithWords: wordCounts.keys.toSet(),
              );
              final pace = speedmasterPaceStatus(now: now, actualCompleted: completedUnits.length);

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _TodayHeader(
                      plan: plan,
                      pace: pace,
                      completed: completedUnits.length,
                      onStartWeeklyTest: plan.weeklyTestUnits.isEmpty
                          ? null
                          : () => _openWeeklyTest(context, repo, plan.weeklyTestUnits),
                    ),
                  ),
                  for (final part in kSpeedmasterUnitCounts.keys.toList()..sort()) ...[
                    SliverToBoxAdapter(child: _PartHeader(part: part)),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final unit = index + 1;
                            final key = (part, unit);
                            return _UnitTile(
                              unit: unit,
                              wordCount: wordCounts[key] ?? 0,
                              completed: completedUnits.contains(key),
                              onTap: (wordCounts[key] ?? 0) == 0
                                  ? null
                                  : () => _openUnit(context, repo, progressService, part, unit),
                              onLongPress: () => _openUnitWordList(context, part, unit),
                            );
                          },
                          childCount: kSpeedmasterUnitCounts[part]!,
                        ),
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.plan,
    required this.pace,
    required this.completed,
    required this.onStartWeeklyTest,
  });

  final SpeedmasterTodayPlan plan;
  final SpeedmasterPaceStatus pace;
  final int completed;
  final VoidCallback? onStartWeeklyTest;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLine),
        boxShadow: [
          BoxShadow(
            color: AppColors.inkPrimary.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'スピードマスター N1',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            plan.message,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '完了 $completed / $kSpeedmasterTotalUnits Unit',
                style: const TextStyle(fontSize: 12, color: AppColors.inkSecondary),
              ),
              Text(
                pace.message,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: pace.onSchedule ? AppColors.successGreen : AppColors.errorRed,
                ),
              ),
            ],
          ),
          if (onStartWeeklyTest != null) ...[
            const SizedBox(height: 14),
            CupertinoButton.filled(
              onPressed: onStartWeeklyTest,
              child: const Text('今週のまとめテストを始める'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PartHeader extends StatelessWidget {
  const _PartHeader({required this.part});

  final int part;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Text(
        'Part$part',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
      ),
    );
  }
}

class _UnitTile extends StatelessWidget {
  const _UnitTile({
    required this.unit,
    required this.wordCount,
    required this.completed,
    required this.onTap,
    required this.onLongPress,
  });

  final int unit;
  final int wordCount;
  final bool completed;
  final VoidCallback? onTap;

  /// Long-press opens the Unit's word list (view/edit/delete) — a
  /// separate gesture from [onTap] (カード/クイズ) so a normal tap never
  /// accidentally lands on a destructive screen.
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final empty = wordCount == 0;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: completed ? AppColors.successGreen.withValues(alpha: 0.12) : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: completed ? AppColors.successGreen.withValues(alpha: 0.5) : AppColors.borderLine,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$unit',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: empty ? AppColors.inkSecondary.withValues(alpha: 0.4) : AppColors.inkPrimary,
                    ),
                  ),
                  if (!empty)
                    Text(
                      '$wordCount語',
                      style: const TextStyle(fontSize: 10, color: AppColors.inkSecondary),
                    ),
                ],
              ),
            ),
            if (completed)
              const Positioned(
                top: 4,
                right: 4,
                child: Icon(CupertinoIcons.check_mark_circled_solid, size: 14, color: AppColors.successGreen),
              ),
          ],
        ),
      ),
    );
  }
}
