import 'dart:convert';
import 'dart:io';
import '../lib/timetable_parser.dart';

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('Usage: dart run bin/parse.dart <timetable.txt>');
    exitCode = 64;
    return;
  }
  try {
    final result = parseRoutine(await File(args.single).readAsString());
    final output = {
      'activities': result.drafts.map((d) => {
        'title': d.title,
        'startMinute': d.startMinute,
        'durationMinutes': d.duration,
        'inferredMeridiem': d.inferredMeridiem,
      }).toList(),
      'needsReview': result.unparsed,
    };
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(output));
  } on FileSystemException {
    stderr.writeln('Could not read the timetable file.');
    exitCode = 66;
  }
}
