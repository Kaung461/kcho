import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';

import '../../app_scope.dart';
import '../../models/entry.dart';
import '../../services/speedmaster_import.dart';
import '../../theme/app_colors.dart';
import '../../widgets/entry_tile.dart';
import '../../widgets/more_menu_button.dart';
import '../add_entry_screen.dart';

/// Lists one スピードマスター Unit's words for viewing/editing/deleting —
/// reached by long-pressing a Unit tile on [BookScreen] (a normal tap
/// there still opens カード/クイズ). Deliberately no swipe-to-delete, to
/// avoid accidental deletes; deleting a word goes through the existing
/// AddEntryScreen edit screen's 削除 button (with its confirm dialog + 5
/// second undo).
class UnitWordListScreen extends StatelessWidget {
  const UnitWordListScreen({required this.part, required this.unit, super.key});

  final int part;
  final int unit;

  Future<void> _confirmDeleteUnit(BuildContext context) async {
    final shouldDelete = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('このUnitを全部削除しますか？'),
        content: Text('Part$part Unit$unit の単語をすべて削除します。この操作は元に戻せません。'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('キャンセル'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (!(shouldDelete ?? false)) return;
    if (!context.mounted) return;

    final repo = AppScope.of(context);
    final quizConfusions = AppScope.quizConfusionsOf(context);
    final progressService = AppScope.speedmasterProgressOf(context);
    final navigator = Navigator.of(context);

    final entries = repo
        .all()
        .where((e) => e.source == kSpeedmasterSource && e.part == part && e.unit == unit)
        .toList();
    for (final entry in entries) {
      await repo.delete(entry);
      await quizConfusions.forgetEntry(entry.id);
    }
    await progressService.clear(part, unit);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text('Part$part Unit$unit'),
        trailing: MoreMenuButton(
          extraActions: [
            MoreMenuAction(label: 'このUnitを全部削除', onSelected: _confirmDeleteUnit),
          ],
        ),
      ),
      child: SafeArea(
        child: ValueListenableBuilder<Box<Entry>>(
          valueListenable: repo.listenable(),
          builder: (context, _, __) {
            final entries = repo
                .all()
                .where((e) => e.source == kSpeedmasterSource && e.part == part && e.unit == unit)
                .toList()
              ..sort((a, b) => a.term.compareTo(b.term));

            if (entries.isEmpty) {
              return const Center(
                child: Text('単語がありません。', style: TextStyle(color: AppColors.inkSecondary)),
              );
            }

            return ListView.separated(
              itemCount: entries.length,
              separatorBuilder: (_, __) => Container(
                margin: const EdgeInsets.only(left: 16),
                height: 0.5,
                color: AppColors.borderLine,
              ),
              itemBuilder: (context, index) {
                final entry = entries[index];
                return EntryTile(
                  entry: entry,
                  onTap: () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(builder: (_) => AddEntryScreen(existing: entry)),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
