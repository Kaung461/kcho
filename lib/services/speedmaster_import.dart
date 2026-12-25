/// Parsing + fixed book structure for the「まとめて貼り付け」bulk-import flow
/// (see BulkPasteScreen). Pure, no Flutter/Hive/AI dependency — independently
/// testable.
library;

/// Fixed Unit counts for the one supported book (スピードマスター N1). Not
/// user-configurable — a different book would need its own constant.
const Map<int, int> kSpeedmasterUnitCounts = {1: 49, 2: 20};

const String kSpeedmasterSource = 'speedmaster';

/// One parsed row from a pasted line: `part|unit|漢字|よみかた|意味|例文`.
class ParsedWordRow {
  const ParsedWordRow({
    required this.part,
    required this.unit,
    required this.term,
    required this.reading,
    required this.meaningMy,
    required this.exampleSentence,
  });

  final int part;
  final int unit;
  final String term;
  final String reading;
  final String meaningMy;
  final String exampleSentence;
}

/// Result of parsing a pasted block of text.
class ParsedSpeedmasterPaste {
  const ParsedSpeedmasterPaste({required this.rows, required this.skippedLines});

  final List<ParsedWordRow> rows;
  final int skippedLines;
}

/// Parses [raw] line by line. A line is skipped (counted in
/// [ParsedSpeedmasterPaste.skippedLines]) when, after trimming, it doesn't
/// split into exactly 6 `|`-separated fields, or when the first two fields
/// aren't integers. Blank lines are ignored entirely (not counted as
/// skipped).
ParsedSpeedmasterPaste parseSpeedmasterPaste(String raw) {
  final rows = <ParsedWordRow>[];
  var skipped = 0;

  for (final rawLine in raw.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;

    final fields = line.split('|').map((f) => f.trim()).toList();
    if (fields.length != 6) {
      skipped++;
      continue;
    }

    final part = int.tryParse(fields[0]);
    final unit = int.tryParse(fields[1]);
    if (part == null || unit == null) {
      skipped++;
      continue;
    }

    rows.add(
      ParsedWordRow(
        part: part,
        unit: unit,
        term: fields[2],
        reading: fields[3],
        meaningMy: fields[4],
        exampleSentence: fields[5],
      ),
    );
  }

  return ParsedSpeedmasterPaste(rows: rows, skippedLines: skipped);
}

/// Groups [rows] by (part, unit) in first-seen order, for the preview step
/// ("Part1 Unit3：38語" per group).
List<MapEntry<(int, int), List<ParsedWordRow>>> groupByUnit(List<ParsedWordRow> rows) {
  final order = <(int, int)>[];
  final groups = <(int, int), List<ParsedWordRow>>{};
  for (final row in rows) {
    final key = (row.part, row.unit);
    final existing = groups[key];
    if (existing == null) {
      groups[key] = [row];
      order.add(key);
    } else {
      existing.add(row);
    }
  }
  return [for (final key in order) MapEntry(key, groups[key]!)];
}
