/// Calendar days, held as `yyyy-mm-dd` strings in the model and as whole day
/// numbers for arithmetic. Pre-harvest intervals are counted in whole days,
/// so no time of day and no time zone ever enters a comparison.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

final RegExp _iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Days since 1970-01-01 for a valid `yyyy-mm-dd`, or `null`.
int? dayNumber(String iso) {
  final m = _iso.firstMatch(iso.trim());
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  if (y < 1900 || y > 2999 || mo < 1 || mo > 12 || d < 1) return null;
  final t = DateTime.utc(y, mo, d);
  // DateTime rolls 2026-02-30 over into March; refuse it instead.
  if (t.month != mo || t.day != d) return null;
  return t.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
}

bool isDate(String iso) => dayNumber(iso) != null;

/// The `yyyy-mm-dd` for a day number.
String isoFromDay(int day) {
  final t = DateTime.fromMillisecondsSinceEpoch(
    day * Duration.millisecondsPerDay,
    isUtc: true,
  );
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}';
}

/// [iso] plus [days] calendar days. [iso] must be valid.
String addDays(String iso, int days) => isoFromDay(dayNumber(iso)! + days);

/// Whole days from [from] to [to] (negative when [to] is earlier).
int daysBetween(String from, String to) => dayNumber(to)! - dayNumber(from)!;

/// `yyyy-mm-dd` for a local [DateTime].
String isoOf(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}';
}

/// "1 day" / "3 days".
String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';
