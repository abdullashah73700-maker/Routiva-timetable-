import '../lib/timetable_parser.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void activity(String input, String title, int start, int duration,
    {bool inferred = false}) {
  final result = parseRoutine(input);
  check(result.drafts.length == 1, 'Expected one activity: $input');
  final item = result.drafts.single;
  check(item.title == title, 'Incorrect title: $input');
  check(item.startMinute == start, 'Incorrect start time: $input');
  check(item.duration == duration, 'Incorrect duration: $input');
  check(item.inferredMeridiem == inferred, 'Incorrect inference flag: $input');
  check(result.unparsed.isEmpty, 'Unexpected review items: $input');
}

void rejected(String input) {
  final result = parseRoutine(input);
  check(result.drafts.isEmpty, 'Invalid row accepted: $input');
  check(result.unparsed.length == 1, 'Missing review row: $input');
}

void main() {
  activity('Time\n4pm to 5pm Mathematics', 'Mathematics', 960, 60);
  activity('4:00 - 5:00 PM Maths 1 hour', 'Maths', 960, 60, inferred: true);
  activity('17:15 - 18:00 Science', 'Science', 1035, 45);
  activity('11:45 PM - 12:15 AM Reading', 'Reading', 1425, 30);
  activity('4 p.m. to 5 p.m. Maths', 'Maths', 960, 60);
  activity('４：００ — ５：００ PM Art', 'Art', 960, 60, inferred: true);
  activity('Maths | 13:30 - 14:00', 'Maths', 810, 30);
  activity('5:00 -\n5:15 PM\nBreak', 'Break', 1020, 15, inferred: true);
  rejected('7 to 8 Reading');
  rejected('29:00 - 30:00 Invalid');
  rejected('4 PM - 5 PM Reading 30 minutes');
  rejected('4:9 - 5:00 PM Reading');
  final multi = parseRoutine('4pm to 5pm Mathematics\n17:15 - 18:00 Science\n7 to 8 Reading');
  check(multi.drafts.length == 2, 'Mixed rows: expected two drafts');
  check(multi.unparsed.length == 1, 'Mixed rows: expected one review item');
  print('13 parser scenarios completed successfully.');
}
