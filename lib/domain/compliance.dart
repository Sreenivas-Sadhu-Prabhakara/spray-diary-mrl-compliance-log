/// The checks: pre-harvest interval against every harvest, the label limits
/// entered for each product, the buyer's prohibited actives, and residue
/// results against the MRL the user entered for the destination market.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';
import 'decimal.dart';
import 'model.dart';

enum Severity { breach, warning }

enum Verdict {
  compliant('COMPLIANT'),
  check('CHECK'),
  breach('NOT COMPLIANT');

  const Verdict(this.label);
  final String label;
}

/// One thing wrong (or worth checking), in words a buyer can read.
class Finding {
  const Finding(this.severity, this.message, {this.applicationId});
  final Severity severity;
  final String message;
  final String? applicationId;

  @override
  String toString() =>
      '${severity == Severity.breach ? 'BREACH' : 'CHECK'}: $message';
}

Verdict verdictOf(Iterable<Finding> findings) {
  if (findings.any((f) => f.severity == Severity.breach)) return Verdict.breach;
  if (findings.isNotEmpty) return Verdict.check;
  return Verdict.compliant;
}

/// Product used on the whole block by [a], in thousandths of its unit:
/// dose × litres of spray for a per-litre label, dose × block area (converted
/// to the label's area unit) for a per-area label. Rounded half up.
int totalUsedMilli(Application a, Block b) {
  final unit = a.product.basis.areaUnit;
  if (unit == null) return mulDivRound(a.rateMilli, a.waterMilli, 1, 1000);
  final (num, den) = areaRatio(b.areaUnit, unit);
  return mulDivRound(a.rateMilli, b.areaMilli, num, den * 1000);
}

String _ordinal(int n) {
  final teen = n % 100 >= 11 && n % 100 <= 13;
  final suffix = teen
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$suffix';
}

/// Label and buyer checks on [apps] (oldest first) sprayed on [b]: dose over
/// the label maximum, more sprays than the label allows, sprays closer
/// together than the label interval, a crop the label does not cover, a
/// prohibited active, and record fields a GAP auditor expects.
List<Finding> labelFindings(Block b, List<Application> apps) {
  final out = <Finding>[];
  final banned = {for (final p in b.prohibited) norm(p)};
  final byProduct = <String, List<Application>>{};

  for (final a in apps) {
    final p = a.product;
    final who = '${a.date} ${p.name}';
    byProduct.putIfAbsent(p.id, () => []).add(a);

    final max = p.maxRateMilli;
    if (max != null && a.rateMilli > max) {
      out.add(
        Finding(
          Severity.breach,
          '$who: dose ${formatMilli(a.rateMilli)} ${p.rateUnit} is over the '
          'label maximum of ${formatMilli(max)} ${p.rateUnit}',
          applicationId: a.id,
        ),
      );
    }
    if (!p.coversCrop(b.crop)) {
      out.add(
        Finding(
          Severity.breach,
          '$who: label crops (${p.labelCrops.join(', ')}) do not include '
          '${b.crop}',
          applicationId: a.id,
        ),
      );
    }
    for (final active in p.actives) {
      if (banned.contains(norm(active))) {
        out.add(
          Finding(
            Severity.breach,
            '$who: $active is on the buyer\'s prohibited list for this block',
            applicationId: a.id,
          ),
        );
      }
    }
    final missing = [
      if (p.registrationNo.trim().isEmpty) 'registration no.',
      if (a.operator.trim().isEmpty) 'operator',
      if (a.target.trim().isEmpty) 'target pest/disease',
    ];
    if (missing.isNotEmpty) {
      out.add(
        Finding(
          Severity.warning,
          '$who: record has no ${missing.join(', ')}',
          applicationId: a.id,
        ),
      );
    }
  }

  for (final group in byProduct.values) {
    final p = group.first.product;
    final maxApps = p.maxApplications;
    if (maxApps != null && group.length > maxApps) {
      for (var i = maxApps; i < group.length; i++) {
        out.add(
          Finding(
            Severity.breach,
            '${group[i].date} ${p.name}: ${_ordinal(i + 1)} spray this '
            'cycle; label allows ${plural(maxApps, 'spray')}',
            applicationId: group[i].id,
          ),
        );
      }
    }
    final gap = p.minIntervalDays;
    if (gap != null) {
      for (var i = 1; i < group.length; i++) {
        final d = daysBetween(group[i - 1].date, group[i].date);
        if (d < gap) {
          out.add(
            Finding(
              Severity.breach,
              '${group[i].date} ${p.name}: ${plural(d, 'day')} after the '
              'previous spray; label interval is ${plural(gap, 'day')}',
              applicationId: group[i].id,
            ),
          );
        }
      }
    }
  }
  return out;
}

/// A spray as it bears on one harvest date.
class SprayRow {
  const SprayRow(this.app, this.totalMilli, this.daysShort);
  final Application app;

  /// Product used on the block, thousandths of its unit.
  final int totalMilli;

  /// Days the harvest falls inside this spray's PHI; 0 when clear.
  final int daysShort;

  bool get phiOk => daysShort == 0;
}

/// Everything the lot report says about one harvest date on one block.
class HarvestCheck {
  const HarvestCheck({
    required this.block,
    required this.date,
    required this.rows,
    required this.safeFrom,
    required this.findings,
    this.lot,
  });

  final Block block;
  final HarvestLot? lot;

  /// The harvest date checked.
  final String date;

  /// Sprays on or before [date], oldest first. Later sprays cannot leave a
  /// residue on this harvest and are left out.
  final List<SprayRow> rows;

  /// Earliest date every counted spray's PHI has run out; null with no
  /// sprays.
  final String? safeFrom;
  final List<Finding> findings;

  Verdict get verdict => verdictOf(findings);
  int get breaches =>
      findings.where((f) => f.severity == Severity.breach).length;

  /// Actives sprayed before this harvest, as first written.
  List<String> get activesSprayed {
    final seen = <String>{};
    final out = <String>[];
    for (final r in rows) {
      for (final a in r.app.product.actives) {
        if (seen.add(norm(a))) out.add(a);
      }
    }
    return out;
  }
}

/// Checks a harvest on [date] from [b]: every spray up to and including that
/// day must have its PHI run out by [date]. A spray on the harvest day itself
/// is counted, since the diary does not say which came first. With [lot],
/// its residue results are checked too.
HarvestCheck checkHarvest(Block b, String date, {HarvestLot? lot}) {
  final harvestDay = dayNumber(date)!;
  final rows = <SprayRow>[];
  final findings = <Finding>[];
  String? safeFrom;

  for (final a in b.applications) {
    if (dayNumber(a.date)! > harvestDay) continue;
    final safe = a.safeFrom;
    if (safeFrom == null || safe.compareTo(safeFrom) > 0) safeFrom = safe;
    final short = dayNumber(safe)! - harvestDay;
    rows.add(SprayRow(a, totalUsedMilli(a, b), short > 0 ? short : 0));
    if (short > 0) {
      findings.add(
        Finding(
          Severity.breach,
          '${a.date} ${a.product.name}: PHI ${plural(a.product.phiDays, 'day')} '
          '→ harvest from $safe; $date is ${plural(short, 'day')} early',
          applicationId: a.id,
        ),
      );
    }
  }

  findings.addAll(labelFindings(b, [for (final r in rows) r.app]));

  if (lot != null) {
    final sprayed = {
      for (final r in rows)
        for (final a in r.app.product.actives) norm(a),
    };
    for (final r in lot.residues) {
      final what = '${r.active} residue';
      final det = r.detected;
      final mrl = r.mrl;
      if (det != null && mrl != null && det > mrl) {
        findings.add(
          Finding(
            Severity.breach,
            '$what ${formatResidue(det)} mg/kg is over the MRL of '
            '${formatResidue(mrl)} mg/kg'
            '${r.mrlSource.isEmpty ? '' : ' (${r.mrlSource})'}',
          ),
        );
      } else if (det != null && mrl == null) {
        findings.add(
          Finding(
            Severity.warning,
            '$what ${formatResidue(det)} mg/kg: no MRL entered — check the '
            'current limit for ${lot.market.isEmpty ? 'the destination market' : lot.market}',
          ),
        );
      }
      if (det != null && !sprayed.contains(norm(r.active))) {
        findings.add(
          Finding(
            Severity.warning,
            '$what found but ${r.active} is not in the spray diary before '
            'this harvest — check for drift, an earlier crop or a missing '
            'record',
          ),
        );
      }
    }
  }

  return HarvestCheck(
    block: b,
    lot: lot,
    date: date,
    rows: rows,
    safeFrom: safeFrom,
    findings: findings,
  );
}

HarvestCheck checkLot(Block b, HarvestLot lot) =>
    checkHarvest(b, lot.date, lot: lot);

/// Earliest date every spray on [b] has cleared its PHI; null with no sprays.
String? earliestSafeHarvest(Block b) {
  String? out;
  for (final a in b.applications) {
    final s = a.safeFrom;
    if (out == null || s.compareTo(out) > 0) out = s;
  }
  return out;
}

/// A harvest a spray being planned would land inside the PHI of.
class Conflict {
  const Conflict(this.lot, this.daysShort);
  final HarvestLot lot;
  final int daysShort;

  @override
  String toString() =>
      'Lot ${lot.code} (${lot.harvested ? 'harvested' : 'planned'} '
      '${lot.date}) would be ${plural(daysShort, 'day')} inside the PHI';
}

/// The warning shown before a spray on [date] with a [phiDays] PHI is
/// logged: every lot on [b] harvested from [date] up to the day before the
/// PHI runs out. Lots before [date] are not touched by the spray.
List<Conflict> sprayConflicts(Block b, String date, int phiDays) {
  final from = dayNumber(date)!;
  final safe = from + phiDays;
  return [
    for (final l in b.lots)
      if (dayNumber(l.date)! >= from && dayNumber(l.date)! < safe)
        Conflict(l, safe - dayNumber(l.date)!),
  ];
}

/// Label findings a spray would raise if logged on [b] — for the form's
/// live warning.
List<Finding> previewSpray(Block b, Application a) {
  final apps = [...b.applications.where((o) => o.id != a.id), a]
    ..sort((x, y) => x.date.compareTo(y.date));
  final upTo = apps.where((o) => o.date.compareTo(a.date) <= 0).toList();
  return labelFindings(b, upTo).where((f) => f.applicationId == a.id).toList();
}
