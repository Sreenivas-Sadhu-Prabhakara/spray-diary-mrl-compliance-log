/// Exact decimals held as whole numbers of a fixed fraction: doses and
/// volumes in thousandths (`2.5` ml → 2500), residues in ten-thousandths of a
/// mg/kg (`0.01` → 100). No binary float is ever used for a dose, an area or
/// a residue limit, so `0.01 mg/kg` against `0.01 mg/kg` is equal, not
/// "slightly over".
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Thousandths: doses, water, product quantities, areas.
const int milli = 3;

/// Ten-thousandths of a mg/kg: residue results and MRLs.
const int residueScale = 4;

int _pow10(int n) {
  var r = 1;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}

/// Reads a non-negative decimal (`2`, `2.5`, `0.005`, `1,200.5`) with at most
/// [decimals] fraction digits as a whole number of that fraction, or `null`.
/// A longer fraction is refused, never silently rounded.
int? parseFixed(String raw, int decimals, {int maxWhole = 999999999}) {
  final s = raw.trim().replaceAll(',', '');
  final m = RegExp(r'^(\d{1,9})?(?:\.(\d+))?$').firstMatch(s);
  if (m == null || s.isEmpty || s == '.') return null;
  final frac = m.group(2) ?? '';
  if (frac.length > decimals) return null;
  final whole = int.parse(m.group(1) ?? '0');
  if (whole > maxWhole) return null;
  return whole * _pow10(decimals) + int.parse(frac.padRight(decimals, '0'));
}

/// `2500` at 3 decimals → `2.5`; trailing zeros dropped, `0` stays `0`.
String formatFixed(int value, int decimals) {
  final neg = value < 0;
  final v = value.abs();
  final p = _pow10(decimals);
  final whole = v ~/ p;
  var frac = (v % p).toString().padLeft(decimals, '0');
  frac = frac.replaceFirst(RegExp(r'0+$'), '');
  final s = frac.isEmpty ? '$whole' : '$whole.$frac';
  return neg ? '-$s' : s;
}

String formatMilli(int v) => formatFixed(v, milli);
String formatResidue(int v) => formatFixed(v, residueScale);
int? parseMilli(String raw) => parseFixed(raw, milli);
int? parseResidue(String raw) => parseFixed(raw, residueScale);

/// `a × b × num ÷ den`, rounded half up, for non-negative inputs. Done in
/// [BigInt] so the product cannot overflow, even on the web where `int` is a
/// double.
int mulDivRound(int a, int b, int num, int den) {
  assert(a >= 0 && b >= 0 && num >= 0 && den > 0);
  final top = BigInt.from(a) * BigInt.from(b) * BigInt.from(num);
  final d = BigInt.from(den);
  return ((top * BigInt.two + d) ~/ (d * BigInt.two)).toInt();
}

/// Square metres in one international acre: 4046.8564224, held as
/// 40468564224 ÷ 10^7 so every conversion stays exact until the last
/// rounding.
const int acreM2Num = 40468564224;
const int acreM2Den = 10000000;
const int hectareM2 = 10000;

/// Area units a lot can be measured in.
enum AreaUnit {
  acre('acre', 'acres'),
  hectare('ha', 'hectares');

  const AreaUnit(this.symbol, this.plural);
  final String symbol;
  final String plural;

  static AreaUnit byName(String? name) =>
      values.firstWhere((u) => u.name == name, orElse: () => AreaUnit.acre);
}

/// Multiply an area in [from] by `num ÷ den` to get it in [to]. Kept as a
/// ratio so a dose × area product is rounded once, at the end.
(int, int) areaRatio(AreaUnit from, AreaUnit to) {
  if (from == to) return (1, 1);
  // 1 acre = 4046.8564224 m²; 1 ha = 10000 m².
  return from == AreaUnit.acre
      ? (acreM2Num, acreM2Den * hectareM2)
      : (acreM2Den * hectareM2, acreM2Num);
}
