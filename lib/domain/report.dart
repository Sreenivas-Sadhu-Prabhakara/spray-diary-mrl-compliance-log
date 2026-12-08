/// The lot's residue-compliance report (plain text, for the share sheet) and
/// the spray diary and residue results as CSV.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'compliance.dart';
import 'decimal.dart';
import 'model.dart';

const String _rule =
    '----------------------------------------------------------------------';

String _pad(String s, int w) => s.length >= w ? s : s.padRight(w);

String doseText(Application a) =>
    '${formatMilli(a.rateMilli)} ${a.product.rateUnit}';

String totalText(SprayRow r) =>
    '${formatMilli(r.totalMilli)} ${r.app.product.unit.symbol}';

String areaText(Block b) =>
    '${formatMilli(b.areaMilli)} ${b.areaMilli == 1000 ? b.areaUnit.symbol : b.areaUnit.plural}';

/// The buyer / GAP-auditor report for one harvest lot.
String lotReport(Book book, Block b, HarvestLot lot) {
  final c = checkLot(b, lot);
  final s = StringBuffer();
  void line([String t = '']) => s.writeln(t);

  line('SPRAY DIARY & RESIDUE COMPLIANCE REPORT');
  if (book.grower.isNotEmpty) line('Grower / FPO: ${book.grower}');
  if (book.gapId.isNotEmpty) {
    line('GAP / registration (as declared): ${book.gapId}');
  }
  line('Block: ${b.name} · ${areaText(b)}');
  line(
    'Crop: ${b.crop}${b.variety.isEmpty ? '' : ' · ${b.variety}'}'
    '${b.season.isEmpty ? '' : ' · ${b.season}'}',
  );
  line(
    'Lot: ${lot.code} · ${lot.harvested ? 'harvested' : 'planned harvest'} '
    '${lot.date}',
  );
  if (lot.buyer.isNotEmpty) line('Buyer: ${lot.buyer}');
  if (lot.market.isNotEmpty) line('Destination market: ${lot.market}');
  if (b.prohibited.isNotEmpty) {
    line('Buyer-prohibited actives: ${b.prohibited.join(', ')}');
  }
  line(_rule);
  line('RESULT: ${c.verdict.label}');
  line(
    c.safeFrom == null
        ? 'No sprays recorded on this block up to the harvest date.'
        : 'All PHIs clear from: ${c.safeFrom}',
  );
  for (final f in c.findings) {
    line('  - $f');
  }
  line(_rule);
  line('SPRAYS UP TO ${c.date} (${c.rows.length})');
  line(
    '${_pad('Date', 11)}${_pad('Product', 22)}${_pad('PHI', 5)}'
    '${_pad('Safe from', 11)}PHI check',
  );
  for (final r in c.rows) {
    final a = r.app;
    line(
      '${_pad(a.date, 11)}${_pad(a.product.name, 22)}'
      '${_pad('${a.product.phiDays}d', 5)}${_pad(a.safeFrom, 11)}'
      '${r.phiOk ? 'OK' : '${r.daysShort} d EARLY'}',
    );
  }
  line(_rule);
  for (final r in c.rows) {
    final a = r.app;
    final p = a.product;
    line('${a.date} · ${p.name}');
    line('  Active: ${p.activesText}');
    line('  Reg. no.: ${p.registrationNo.isEmpty ? '—' : p.registrationNo}');
    line(
      '  Dose: ${doseText(a)}'
      '${p.maxRateMilli == null ? '' : ' (label max ${formatMilli(p.maxRateMilli!)})'}'
      '${p.basis == DoseBasis.perLitre ? ' · water ${formatMilli(a.waterMilli)} L' : ''}'
      ' · total ${totalText(r)}',
    );
    line('  Target: ${a.target.isEmpty ? '—' : a.target}');
    line(
      '  Operator: ${a.operator.isEmpty ? '—' : a.operator}'
      '${a.equipment.isEmpty ? '' : ' · ${a.equipment}'}',
    );
    if (a.weather.isNotEmpty) line('  Weather: ${a.weather}');
    if (a.notes.isNotEmpty) line('  Notes: ${a.notes}');
  }
  line(_rule);
  line('RESIDUE TESTS (${lot.residues.length})');
  if (lot.residues.isEmpty) {
    line('None entered.');
  } else {
    line(
      '${_pad('Active', 24)}${_pad('Found mg/kg', 13)}${_pad('MRL mg/kg', 11)}'
      'Result',
    );
    for (final r in lot.residues) {
      line(
        '${_pad(r.active, 24)}'
        '${_pad(r.detected == null ? 'ND' : formatResidue(r.detected!), 13)}'
        '${_pad(r.mrl == null ? '—' : formatResidue(r.mrl!), 11)}'
        '${residueResult(r)}',
      );
      final src = [
        if (r.mrlSource.isNotEmpty) 'MRL: ${r.mrlSource}',
        if (r.lab.isNotEmpty) 'Lab: ${r.lab}',
        if (r.reportNo.isNotEmpty) 'Report: ${r.reportNo}',
      ];
      if (src.isNotEmpty) line('  ${src.join(' · ')}');
    }
  }
  final sprayed = c.activesSprayed;
  if (sprayed.isNotEmpty) {
    line('Actives sprayed before harvest: ${sprayed.join(', ')}');
  }
  line(_rule);
  line('ND = not detected (below the lab\'s limit of quantification).');
  line(
    'PHIs, label limits and MRLs are as entered by the grower from product '
    'labels and the buyer\'s / market\'s current limits.',
  );
  line();
  line('Recorded by: ____________________   Date: __________');
  line('Checked by:  ____________________   Date: __________');
  return s.toString();
}

String residueResult(ResidueResult r) {
  if (r.detected == null) return 'ND';
  if (r.mrl == null) return 'NO MRL ENTERED';
  return r.exceeds ? 'OVER MRL' : 'WITHIN MRL';
}

String csvCell(String v) {
  if (!v.contains(RegExp(r'[",\n\r]'))) return v;
  return '"${v.replaceAll('"', '""')}"';
}

String _csv(List<List<String>> rows) =>
    '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';

/// Every spray on [b] (or, with [harvestDate], those up to it), one row
/// each, with its PHI check against [harvestDate] when given.
String sprayCsv(Block b, {String? harvestDate}) {
  final rows = <List<String>>[
    [
      'block',
      'crop',
      'date',
      'product',
      'active_ingredients',
      'registration_no',
      'dose',
      'dose_unit',
      'water_litres',
      'total_used',
      'total_unit',
      'target',
      'operator',
      'equipment',
      'weather',
      'phi_days',
      'safe_from',
      'phi_check',
      'notes',
    ],
  ];
  final checked = harvestDate == null ? null : checkHarvest(b, harvestDate);
  final list =
      checked?.rows ??
      [for (final a in b.applications) SprayRow(a, totalUsedMilli(a, b), 0)];
  for (final r in list) {
    final a = r.app;
    final p = a.product;
    rows.add([
      b.name,
      b.crop,
      a.date,
      p.name,
      p.actives.join(' + '),
      p.registrationNo,
      formatMilli(a.rateMilli),
      p.rateUnit,
      p.basis == DoseBasis.perLitre ? formatMilli(a.waterMilli) : '',
      formatMilli(r.totalMilli),
      p.unit.symbol,
      a.target,
      a.operator,
      a.equipment,
      a.weather,
      '${p.phiDays}',
      a.safeFrom,
      checked == null ? '' : (r.phiOk ? 'OK' : '${r.daysShort} days early'),
      a.notes,
    ]);
  }
  return _csv(rows);
}

/// The lot's residue results, one row each.
String residueCsv(Block b, HarvestLot lot) => _csv([
  [
    'lot',
    'harvest_date',
    'crop',
    'market',
    'active',
    'detected_mg_per_kg',
    'mrl_mg_per_kg',
    'mrl_source',
    'result',
    'lab',
    'report_no',
  ],
  for (final r in lot.residues)
    [
      lot.code,
      lot.date,
      b.crop,
      lot.market,
      r.active,
      r.detected == null ? 'ND' : formatResidue(r.detected!),
      r.mrl == null ? '' : formatResidue(r.mrl!),
      r.mrlSource,
      residueResult(r),
      r.lab,
      r.reportNo,
    ],
]);
