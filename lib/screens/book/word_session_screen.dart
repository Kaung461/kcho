import 'package:flutter/cupertino.dart';

import '../../models/entry.dart';
import '../../theme/app_colors.dart';
import '../../widgets/more_menu_button.dart';
import '../flashcard_screen.dart';
import '../quiz_screen.dart';

enum _SessionMode { card, quiz }

/// Unit-scoped カード/クイズ — same カード/クイズ segmented-control +
/// IndexedStack structure as ReviewScreen, but bounded to [entries] instead
/// of the whole repository. Used by BookScreen both for a single Unit and
/// for the Sunday combined weekly test (entries from multiple completed
/// Units, [onSessionEnd] left null so nothing gets double-recorded).
class WordSessionScreen extends StatefulWidget {
  const WordSessionScreen({
    required this.title,
    required this.entries,
    this.onSessionEnd,
    super.key,
  });

  final String title;
  final List<Entry> entries;

  /// Called once when the quiz session ends, regardless of score — null
  /// for the weekly test, where there's no single Unit to record progress
  /// against.
  final void Function(int score, int total)? onSessionEnd;

  @override
  State<WordSessionScreen> createState() => _WordSessionScreenState();
}

class _WordSessionScreenState extends State<WordSessionScreen> {
  _SessionMode _mode = _SessionMode.card;

  Widget _label(String text, {required bool selected}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        style: TextStyle(
          inherit: false,
          color: selected ? CupertinoColors.white : AppColors.inkPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        middle: Text(widget.title),
        trailing: const MoreMenuButton(),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                width: 200,
                child: CupertinoSlidingSegmentedControl<_SessionMode>(
                  groupValue: _mode,
                  thumbColor: AppColors.hankoRed,
                  backgroundColor: AppColors.borderLine.withValues(alpha: 0.5),
                  onValueChanged: (value) {
                    if (value != null) setState(() => _mode = value);
                  },
                  children: {
                    _SessionMode.card: _label('カード', selected: _mode == _SessionMode.card),
                    _SessionMode.quiz: _label('クイズ', selected: _mode == _SessionMode.quiz),
                  },
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _mode == _SessionMode.card ? 0 : 1,
                children: [
                  FlashcardView(entries: widget.entries),
                  QuizView(entries: widget.entries, onSessionComplete: widget.onSessionEnd),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
