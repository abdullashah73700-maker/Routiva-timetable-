# Routiva Timetable Parser

A standalone, dependency-free Dart text-to-timetable parser extracted from the
Routiva Android productivity app's 0.5.3 beta. This is an actual component of the
app, separated into a small runnable project, rather than a copy of the entire
private app.

## What it does

- Converts common 12-hour and 24-hour time ranges into structured activity drafts.
- Normalizes common OCR punctuation, spacing and certain Unicode digits.
- Rejoins certain split text lines from OCR and checks duration columns.
- Flags ambiguous or invalid rows for review; it never schedules alarms itself.
- Runs locally without an account, server, or API key.

## Run

Install Dart SDK 3.x, then from this directory:

```sh
dart run bin/parse.dart examples/timetable.txt
dart run test/parser_test.dart
```

The first command prints JSON. The second runs 13 regression scenarios with
explicit checks (no test package required). For instance:

| Input | Start | Duration | Review |
|---|---:|---:|---|
| 4pm to 5pm Mathematics | 960 | 60 min | No |
| 5:00 - 5:15 PM Break 15 minutes | 1020 | 15 min | Verify inferred AM/PM |
| 17:15 - 18:00 Science | 1035 | 45 min | No |
| 7 to 8 Reading | — | — | Ambiguous |

Start values are minutes after local midnight. Inferred AM/PM must be confirmed
by a person before scheduling any activity.

## Scope and limitations

This is a text parser, not OCR itself. Images, PDFs, handwriting recognition,
Android alarms, focus sessions, login, and the Routiva UI are not part of this
repository. Input must have a recognizable row-based text layout. Bare ambiguous
hours and conflicting durations need manual review; overnight intervals are
supported within the parser's duration rules. Complex grid layouts and weekday
rules may need pre-processing or manual review.

## Project status

Initial standalone extraction. The project has been reviewed for unwanted app
assets and configuration. The accompanying test script has not yet been run
against a Dart SDK in this workspace, because Dart is unavailable here.
No adoption, contributor count, or usage claims are made.

## Contributing and licensing

Before public release, the owner should review and select an appropriate
license for this original component. A public repository alone does not give
permission to reuse the code. This draft has no open-source license yet.
Do not include personal timetables, photos, private source, credentials, or
signing keys in issues or example files.
