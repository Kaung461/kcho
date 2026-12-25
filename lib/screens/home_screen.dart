import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';

import '../app_scope.dart';
import '../models/entry.dart';
import '../services/speedmaster_import.dart';
import '../services/speedmaster_schedule.dart';
import '../theme/app_colors.dart';
import '../widgets/more_menu_button.dart';
import '../widgets/streak_strip.dart';
import 'book/book_screen.dart';
import 'words_home_screen.dart';

/// Home tab: 2 cards — 「今日の復習」(existing 単語/文法/読解/苦手 one-list
/// home, now at [WordsHomeScreen]) and 「本」(the スピードマスター Unit book,
/// at [BookScreen]). Neither card does any studying itself; both just open
/// the screen that does.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final progressService = AppScope.speedmasterProgressOf(context);

    return CupertinoPageScaffold(
      child: SafeArea(
        child: ValueListenableBuilder<Box<Entry>>(
          valueListenable: repo.listenable(),
          builder: (context, _, __) => ValueListenableBuilder<Box<dynamic>>(
            valueListenable: progressService.listenable(),
            builder: (context, _, __) {
              final reviewEntries = repo.all().where((e) => e.inReview).toList();
              final bookEntries = repo.all().where((e) => e.source == kSpeedmasterSource).toList();
              final unitsWithWords = {
                for (final e in bookEntries) (e.part!, e.unit!),
              };
              final progress = progressService.all();
              final completedUnits = {
                for (final p in progress.where((p) => p.isCompleted)) (p.part, p.unit),
              };

              final now = DateTime.now();
              final plan = speedmasterTodayPlan(
                now: now,
                progress: progress,
                unitsWithWords: unitsWithWords,
              );
              final pace = speedmasterPaceStatus(now: now, actualCompleted: completedUnits.length);

              return CustomScrollView(
                slivers: [
                  const SliverToBoxAdapter(child: _Header()),
                  SliverToBoxAdapter(
                    child: _ReviewCard(
                      entries: reviewEntries,
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(builder: (_) => const WordsHomeScreen()),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _BookCard(
                      plan: plan,
                      pace: pace,
                      completed: completedUnits.length,
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(builder: (_) => const BookScreen()),
                      ),
                    ),
                  ),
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

class _Header extends StatelessWidget {
  const _Header();

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'おはようございます';
    if (hour < 18) return 'こんにちは';
    return 'こんばんは';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'K帳',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
                ),
                const SizedBox(height: 2),
                Text(_greeting, style: const TextStyle(fontSize: 14, color: AppColors.inkSecondary)),
              ],
            ),
          ),
          const MoreMenuButton(),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.entries, required this.onTap});

  final List<Entry> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = entries.length;
    final mastered = entries.where((e) => e.isMastered).length;
    final dueToday = entries.where((e) => e.isDue).length;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '今日の復習',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
                ),
                Icon(CupertinoIcons.chevron_forward, size: 16, color: AppColors.inkSecondary),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$dueToday 件',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.hankoRed),
            ),
            const SizedBox(height: 4),
            Text(
              'マスター済み $mastered ・ 登録 $total',
              style: const TextStyle(fontSize: 12, color: AppColors.inkSecondary),
            ),
            const SizedBox(height: 12),
            const StreakStrip(),
          ],
        ),
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.plan,
    required this.pace,
    required this.completed,
    required this.onTap,
  });

  final SpeedmasterTodayPlan plan;
  final SpeedmasterPaceStatus pace;
  final int completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '本',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
                ),
                Icon(CupertinoIcons.chevron_forward, size: 16, color: AppColors.inkSecondary),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'スピードマスター N1',
              style: TextStyle(fontSize: 13, color: AppColors.inkSecondary),
            ),
            const SizedBox(height: 4),
            Text(
              '今日：${plan.message}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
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
          ],
        ),
      ),
    );
  }
}
