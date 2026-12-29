/// Standalone text parser extracted from the Routiva 0.5.3 beta.
/// No Flutter, OCR SDK, or network dependency.

class RoutineDraft {
  const RoutineDraft(
    this.title,
    this.startMinute,
    this.duration, {
    this.days = const [1, 2, 3, 4, 5, 6, 7],
    this.inferredMeridiem = false,
  });
  final String title;
  final int startMinute;
  final int duration;
  final List<int> days;
  final bool inferredMeridiem;
}

/// Parsed activities and any remaining lines which need human review.
class ImportResult {
  const ImportResult(this.drafts, this.unparsed);
  final List<RoutineDraft> drafts;
  final List<String> unparsed;
}

// Keep the six clock capture groups stable. Boundaries disallow partial
// matches inside malformed times (such as 4:9 or 24:30:00).
const _timeToken = r'(\d{1,2})(?:\s*[:.]\s*(\d{2}))?(?:\s*(am|pm))?';
const _looseTime = r'\d{1,2}(?:\s*[:.]\s*\d{2})?(?:\s*(?:am|pm))?';
const _separator = r'(?:-|to\b|→|~)';
final _range = RegExp(
  r'(?<![\w:.])' +
      _timeToken +
      r'\s*' +
      _separator +
      r'\s*' +
      _timeToken +
      r'(?![\w:.])',
  caseSensitive: false,
);
final _heading = RegExp(
  r'^(?:time(?:\s+(?:activity|subject|task)(?:\s*\(study focus\))?(?:\s+duration)?)?|subject|activity|task|duration|schedule|timetable|study plan|routine)(?:\s*\|\s*(?:time|subject|activity|task|duration))*\s*[:|]?$',
  caseSensitive: false,
);
final _metadata = RegExp(
  r'^(?:class\s+\d|target\s*:|final exam\s*:|weekly plan\b|total (?:study|focus) time\b|(?:mon|tue|wed|thu|fri|sat|sun)(?:day|sday|nesday|rsday|urday)?\s*[/|])',
  caseSensitive: false,
);
final _endsClock = RegExp(
  r'(?<![\w:.])' + _looseTime + r'\s*$',
  caseSensitive: false,
);
final _endsSeparator = RegExp(
  r'(?<![\w:.])' + _looseTime + r'\s*' + _separator + r'\s*$',
  caseSensitive: false,
);
final _startsClock = RegExp(
  r'^\s*' + _looseTime + r'(?![\w:.])',
  caseSensitive: false,
);
final _startsSeparator = RegExp(
  r'^\s*' + _separator + r'\s*' + _looseTime + r'(?![\w:.])',
  caseSensitive: false,
);
final _separatorOnly = RegExp(
  r'^\s*' + _separator + r'\s*$',
  caseSensitive: false,
);
final _durationTail = RegExp(
  r'(?:^|\s+)(?:(\d{1,3})\s*(?:hours?|hrs?|h)\.?(?:\s*(\d{1,3})\s*(?:minutes?|mins?|m))?|(\d{1,3})\s*(?:minutes?|mins?|m))\.?\s*$',
  caseSensitive: false,
);

String _normalizeOcr(String text) {
  // Normalize common Unicode OCR punctuation and spacing without guessing
  // letter-to-number substitutions (e.g. O vs 0).
  var result = text
      .replaceAll(RegExp(r'[‐‑‒–—―−﹣－]'), '-')
      .replaceAll(RegExp(r'[：﹕]'), ':')
      .replaceAll(RegExp(r'[\u00a0\u2007\u202f\u2002-\u200a\t]'), ' ')
      .replaceAll(RegExp(r'[\u200b\u200c\u200d\u2060\ufeff]'), '')
      .replaceAllMapped(RegExp(r'[０-９०-९]'), (m) {
        final code = m.group(0)!.codeUnitAt(0);
        return (code >= 0xff10 ? code - 0xff10 : code - 0x0966).toString();
      });
  result = result.replaceAllMapped(
    RegExp(r'(?:\b|(?<=\d))([ap])[ \t]*\.?[ \t]*m\b\.?', caseSensitive: false),
    (m) => '${m.group(1)}m',
  );
  return result;
}

int? _clock(String h, String? m, String? suffix) {
  final hour = int.tryParse(h);
  final minute = m == null ? 0 : int.tryParse(m);
  if (hour == null || minute == null || minute > 59 || hour > 23) return null;
  if (suffix == null) return hour * 60 + minute;
  if (hour < 1 || hour > 12) return null;
  return ((hour % 12) + (suffix.toLowerCase() == 'pm' ? 12 : 0)) * 60 + minute;
}

int _duration(int start, int end) => (end - start + 1440) % 1440;

/// With one AM/PM marker, choose the unique forward interval shorter than
/// twelve hours. This handles noon/midnight, not just copying the suffix.
/// With no markers, require minute fields (24-hour format); no guessed
/// morning/evening for bare "7 to 8". Reject a 12-hour inferred interval.
({int start, int duration, bool inferred})? _resolveRange(RegExpMatch match) {
  final h1 = match.group(1)!;
  final m1 = match.group(2);
  final s1 = match.group(3);
  final h2 = match.group(4)!;
  final m2 = match.group(5);
  final s2 = match.group(6);
  if (s1 == null && s2 == null && (m1 == null || m2 == null)) return null;
  final missingOne = (s1 == null) != (s2 == null);
  List<int> candidates(String h, String? m, String? suffix) {
    final hour = int.tryParse(h);
    if (missingOne &&
        suffix == null &&
        hour != null &&
        hour >= 1 &&
        hour <= 12) {
      return ['am', 'pm'].map((s) => _clock(h, m, s)).whereType<int>().toList();
    }
    final value = _clock(h, m, suffix);
    return value == null ? [] : [value];
  }

  final solutions = <({int start, int duration, bool inferred})>[];
  for (final start in candidates(h1, m1, s1)) {
    for (final end in candidates(h2, m2, s2)) {
      final duration = _duration(start, end);
      if (duration > 0 && duration <= (missingOne ? 719 : 720)) {
        solutions.add((start: start, duration: duration, inferred: missingOne));
      }
    }
  }
  return solutions.length == 1 ? solutions.single : null;
}

String _cleanCell(String text) =>
    text.replaceAll(RegExp(r'^[\s:|\-•]+|[\s:|\-•]+$'), '').trim();

bool _hasTitle(String value) {
  final title = _cleanCell(value);
  if (title.isEmpty ||
      _heading.hasMatch(title) ||
      _metadata.hasMatch(title) ||
      _startsClock.hasMatch(title) ||
      _separatorOnly.hasMatch(title))
    return false;
  final duration = _durationTail.firstMatch(title);
  return duration == null || duration.start > 0;
}

/// Join only complementary OCR fragments. Do not merge adjacent complete
/// ranges or guess a missing separator.
List<String> _joinBrokenRanges(List<String> lines) {
  final rows = <String>[];
  for (var i = 0; i < lines.length; i++) {
    var row = lines[i];
    if (!_range.hasMatch(row) &&
        i + 1 < lines.length &&
        !_range.hasMatch(lines[i + 1]) &&
        !_metadata.hasMatch(row)) {
      final next = lines[i + 1];
      if ((_endsSeparator.hasMatch(row) && _startsClock.hasMatch(next)) ||
          (_endsClock.hasMatch(row) && _startsSeparator.hasMatch(next))) {
        final combined = '$row $next';
        if (_range.hasMatch(combined)) {
          row = combined;
          i++;
        }
      } else if (_endsClock.hasMatch(row) &&
          _separatorOnly.hasMatch(next) &&
          i + 2 < lines.length &&
          !_range.hasMatch(lines[i + 2]) &&
          _startsClock.hasMatch(lines[i + 2])) {
        final combined = '$row $next ${lines[i + 2]}';
        if (_range.hasMatch(combined)) {
          row = combined;
          i += 2;
        }
      }
    }
    rows.add(row);
  }
  return rows;
}

ImportResult parseRoutine(String text) {
  final drafts = <RoutineDraft>[];
  final unparsed = <String>[];
  final lines = _joinBrokenRanges(
    _normalizeOcr(text)
        .split(RegExp(r'[\r\n\u2028\u2029]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && !_heading.hasMatch(s))
        .toList(),
  );
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    var match = _range.firstMatch(line);
    if (_metadata.hasMatch(line)) {
      unparsed.add(line);
      continue;
    }
    // OCR may emit the time and subject in separate consecutive lines.
    // Do not consume another time row or a structural heading as a title.
    if (match != null &&
        _cleanCell(line.substring(0, match.start)).isEmpty &&
        _cleanCell(line.substring(match.end)).isEmpty &&
        i + 1 < lines.length &&
        !_range.hasMatch(lines[i + 1]) &&
        _hasTitle(lines[i + 1])) {
      line = '$line ${lines[++i]}';
      match = _range.firstMatch(line);
    } else if (match == null && _hasTitle(line) && i + 1 < lines.length) {
      final next = lines[i + 1];
      final following = _range.firstMatch(next);
      if (following != null &&
          _cleanCell(next.substring(0, following.start)).isEmpty &&
          _cleanCell(next.substring(following.end)).isEmpty) {
        line = '$line ${lines[++i]}';
        match = _range.firstMatch(line);
      }
    }
    if (match == null || _range.allMatches(line).length != 1) {
      unparsed.add(line);
      continue;
    }
    final times = _resolveRange(match);
    var title = _cleanCell(
      '${line.substring(0, match.start)} ${line.substring(match.end)}',
    ).replaceAll(RegExp(r'\s+'), ' ');
    // A timetable's redundant duration column is useful to verify the
    // inferred time, but should not become part of the activity label.
    final tail = _durationTail.firstMatch(title);
    if (tail != null && tail.start > 0) {
      final stated =
          (int.tryParse(tail.group(1) ?? '') ?? 0) * 60 +
          (int.tryParse(tail.group(2) ?? tail.group(3) ?? '') ?? 0);
      if (times == null || stated != times.duration) {
        unparsed.add(line);
        continue;
      }
      title = _cleanCell(title.substring(0, tail.start));
    }
    if (times == null || !_hasTitle(title)) {
      unparsed.add(line);
      continue;
    }
    drafts.add(
      RoutineDraft(
        title,
        times.start,
        times.duration,
        inferredMeridiem: times.inferred,
      ),
    );
  }
  return ImportResult(drafts, unparsed);
}
