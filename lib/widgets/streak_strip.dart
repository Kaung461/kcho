import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';

import '../app_scope.dart';
import '../theme/app_colors.dart';

/// This week (日〜土) with a filled dot on days that had at least one quiz
/// answer, today outlined; current streak on the right. Shared by
/// HomeScreen's 「今日の復習」card and WordsHomeScreen.
class StreakStrip extends StatelessWidget {
  const StreakStrip({super.key});

  static const _weekdayLabels = ['日', '月', '火', '水', '木', '金', '土'];

  bool _isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final log = AppScope.studyLogOf(context);
    return ValueListenableBuilder<Box<dynamic>>(
      valueListenable: log.listenable(),
      builder: (context, _, __) {
        final now = DateTime.now();
        final startOfWeek = now.subtract(Duration(days: now.weekday % 7));
        final days = List.generate(7, (i) => startOfWeek.add(Duration(days: i)));

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderLine),
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final day in days)
                      _DayDot(
                        label: _weekdayLabels[day.weekday % 7],
                        studied: log.reviewedOn(day) > 0,
                        isToday: _isSameDay(day, now),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${log.currentStreak}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.hankoRed),
                  ),
                  const Text('連続日', style: TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.label, required this.studied, required this.isToday});

  final String label;
  final bool studied;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: studied ? AppColors.hankoRed : AppColors.paperBackground,
            border: Border.all(
              color: isToday ? AppColors.hankoRed : AppColors.borderLine,
              width: isToday ? 1.5 : 1,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.inkSecondary)),
      ],
    );
  }
}
