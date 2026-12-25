import 'package:flutter/cupertino.dart';

import '../models/entry.dart';
import '../screens/add_entry_screen.dart';
import '../screens/book/bulk_paste_screen.dart';

/// Shared ＋ button action sheet: "1語ずつ追加" (the existing single-entry
/// flow) or "まとめて貼り付け" (bulk-paste a スピードマスター Unit) — used by
/// both WordsHomeScreen and BookScreen.
void showAddEntryActionSheet(BuildContext context, {EntryType initialType = EntryType.tango}) {
  showCupertinoModalPopup<void>(
    context: context,
    builder: (sheetContext) => CupertinoActionSheet(
      actions: [
        CupertinoActionSheetAction(
          onPressed: () {
            Navigator.of(sheetContext).pop();
            Navigator.of(context).push(
              CupertinoPageRoute<void>(builder: (_) => AddEntryScreen(initialType: initialType)),
            );
          },
          child: const Text('1語ずつ追加'),
        ),
        CupertinoActionSheetAction(
          onPressed: () {
            Navigator.of(sheetContext).pop();
            Navigator.of(context).push(
              CupertinoPageRoute<void>(builder: (_) => const BulkPasteScreen()),
            );
          },
          child: const Text('まとめて貼り付け'),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(sheetContext).pop(),
        isDefaultAction: true,
        child: const Text('キャンセル'),
      ),
    ),
  );
}
