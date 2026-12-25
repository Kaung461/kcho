import 'package:flutter/cupertino.dart';

import '../../app_scope.dart';
import '../../services/speedmaster_import.dart';
import '../../theme/app_colors.dart';

enum _Step { input, preview, done }

/// 「まとめて貼り付け」 — paste `part|unit|漢字|よみかた|意味|例文` lines, preview
/// the parsed Units, then save. Never calls AI; see speedmaster_import.dart
/// for the (pure) parser and EntryRepository.createManySpeedmasterBatch for
/// the actual save (skips rows that already exist).
class BulkPasteScreen extends StatefulWidget {
  const BulkPasteScreen({super.key});

  @override
  State<BulkPasteScreen> createState() => _BulkPasteScreenState();
}

class _BulkPasteScreenState extends State<BulkPasteScreen> {
  final TextEditingController _controller = TextEditingController();
  _Step _step = _Step.input;
  ParsedSpeedmasterPaste? _parsed;
  int? _savedCount;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _preview() {
    final parsed = parseSpeedmasterPaste(_controller.text);
    setState(() {
      _parsed = parsed;
      _step = _Step.preview;
    });
  }

  Future<void> _confirm() async {
    final repo = AppScope.of(context);
    final saved = await repo.createManySpeedmasterBatch(_parsed!.rows);
    if (!mounted) return;
    setState(() {
      _savedCount = saved;
      _step = _Step.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('まとめて貼り付け')),
      child: SafeArea(
        child: switch (_step) {
          _Step.input => _InputView(controller: _controller, onNext: _preview),
          _Step.preview => _PreviewView(
              parsed: _parsed!,
              onConfirm: _confirm,
              onBack: () => setState(() => _step = _Step.input),
            ),
          _Step.done => _DoneView(
              savedCount: _savedCount!,
              totalParsed: _parsed!.rows.length,
              onClose: () => Navigator.of(context).pop(),
            ),
        },
      ),
    );
  }
}

class _InputView extends StatelessWidget {
  const _InputView({required this.controller, required this.onNext});

  final TextEditingController controller;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '1行＝1語：part|unit|漢字|よみかた|意味|例文',
            style: TextStyle(fontSize: 13, color: AppColors.inkSecondary),
          ),
          const SizedBox(height: 4),
          const Text(
            '例）1|3|経験|けいけん|အတွေ့အကြုံ|海外で働いた経験があります。',
            style: TextStyle(fontSize: 12, color: AppColors.inkSecondary),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: CupertinoTextField(
              controller: controller,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderLine),
              ),
            ),
          ),
          const SizedBox(height: 16),
          CupertinoButton.filled(onPressed: onNext, child: const Text('プレビュー')),
        ],
      ),
    );
  }
}

class _PreviewView extends StatelessWidget {
  const _PreviewView({required this.parsed, required this.onConfirm, required this.onBack});

  final ParsedSpeedmasterPaste parsed;
  final VoidCallback onConfirm;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final groups = groupByUnit(parsed.rows);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '合計 ${parsed.rows.length} 語',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
          ),
          if (parsed.skippedLines > 0) ...[
            const SizedBox(height: 4),
            Text(
              '不正な行 ${parsed.skippedLines} 件をスキップしました',
              style: const TextStyle(fontSize: 13, color: AppColors.errorRed),
            ),
          ],
          const SizedBox(height: 16),
          Expanded(
            child: groups.isEmpty
                ? const Center(
                    child: Text('有効な行がありません。', style: TextStyle(color: AppColors.inkSecondary)),
                  )
                : ListView.separated(
                    itemCount: groups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      final (part, unit) = group.key;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderLine),
                        ),
                        child: Text(
                          'Part$part Unit$unit：${group.value.length}語',
                          style: const TextStyle(fontSize: 15, color: AppColors.inkPrimary),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          CupertinoButton.filled(
            onPressed: groups.isEmpty ? null : onConfirm,
            child: const Text('保存する'),
          ),
          const SizedBox(height: 4),
          CupertinoButton(onPressed: onBack, child: const Text('戻る')),
        ],
      ),
    );
  }
}

class _DoneView extends StatelessWidget {
  const _DoneView({required this.savedCount, required this.totalParsed, required this.onClose});

  final int savedCount;
  final int totalParsed;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final skippedAsDuplicate = totalParsed - savedCount;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.check_mark_circled_solid, size: 48, color: AppColors.successGreen),
            const SizedBox(height: 16),
            Text(
              '$savedCount 語を追加しました',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.inkPrimary),
            ),
            if (skippedAsDuplicate > 0) ...[
              const SizedBox(height: 6),
              Text(
                '（$skippedAsDuplicate 件は既に登録済みのためスキップ）',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
              ),
            ],
            const SizedBox(height: 20),
            CupertinoButton.filled(onPressed: onClose, child: const Text('閉じる')),
          ],
        ),
      ),
    );
  }
}
