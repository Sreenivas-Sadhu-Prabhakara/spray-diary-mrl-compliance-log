import 'package:flutter_test/flutter_test.dart';
import 'package:spray_diary/domain/report.dart';

import 'fixtures.dart';

void main() {
  final book = exampleBook();
  final b = exampleBlock();

  test('lot report: header, verdict, PHI table, signature lines', () {
    final r = lotReport(book, b, lotG01);
    expect(r, startsWith('SPRAY DIARY & RESIDUE COMPLIANCE REPORT\n'));
    expect(r, contains('Grower / FPO: Example Grape Growers FPO'));
    expect(r, contains('GAP / registration (as declared): GGN 0000000000000'));
    expect(r, contains('Block: B-3 East · 2.5 acres'));
    expect(r, contains('Lot: G-01 · planned harvest 2026-03-06'));
    expect(r, contains('RESULT: NOT COMPLIANT'));
    expect(r, contains('All PHIs clear from: 2026-03-09'));
    expect(
      r,
      contains('2026-03-02 Insecticide B         7d   2026-03-09 3 d EARLY'),
    );
    expect(r, contains('Dose: 450 g/ha (label max 500) · total 455.271 g'));
    expect(
      r,
      contains('Dose: 2 ml/L (label max 2) · water 400 L · total 800 ml'),
    );
    expect(r, contains('RESIDUE TESTS (0)\nNone entered.'));
    expect(r, contains('Recorded by: ____'));
  });

  test('lot report: residue table with ND and sources', () {
    final r = lotReport(book, b, lotG02);
    expect(r, contains('RESULT: COMPLIANT'));
    expect(r, contains('Active A                ND           0.01       ND'));
    expect(
      r,
      contains('Active B                0.008        0.01       WITHIN MRL'),
    );
    expect(
      r,
      contains('MRL: EU · Lab: Example Residue Lab · Report: ERL-2026-0412'),
    );
    expect(
      r,
      contains(
        'Actives sprayed before harvest: Active A, Active C1, '
        'Active C2, Active B',
      ),
    );
  });

  test('a block with no sprays says so', () {
    final empty = b.copyWith(applications: []);
    final r = lotReport(book, empty, lotG01);
    expect(r, contains('RESULT: COMPLIANT'));
    expect(r, contains('No sprays recorded on this block up to the harvest'));
  });

  test('spray CSV with the PHI check against a harvest date', () {
    final csv = sprayCsv(b, harvestDate: '2026-03-06');
    final lines = csv.split('\r\n');
    expect(lines.first, startsWith('block,crop,date,product,'));
    expect(lines, hasLength(6)); // header, 4 sprays, trailing empty
    expect(
      lines[3],
      'B-3 East,Grapes,2026-02-10,Fungicide C,Active C1 + Active C2,'
      'REG-C-003,450,g/ha,,455.271,g,Powdery mildew,Ravi K,,,14,'
      '2026-02-24,OK,',
    );
    expect(lines[4], endsWith(',7,2026-03-09,3 days early,'));
  });

  test('spray CSV without a date lists every spray, no PHI column filled', () {
    final lines = sprayCsv(b).split('\r\n');
    expect(lines, hasLength(6));
    expect(lines[1], endsWith(',30,2026-02-04,,'));
  });

  test('residue CSV', () {
    final lines = residueCsv(b, lotG02).split('\r\n');
    expect(lines[1], 'G-02,2026-03-12,Grapes,EU,Active A,ND,0.01,EU,ND,,');
    expect(
      lines[2],
      'G-02,2026-03-12,Grapes,EU,Active B,0.008,0.01,EU,WITHIN MRL,'
      'Example Residue Lab,ERL-2026-0412',
    );
  });

  test('CSV cells with commas, quotes or newlines are quoted', () {
    expect(csvCell('plain'), 'plain');
    expect(csvCell('a, b'), '"a, b"');
    expect(csvCell('say "hi"'), '"say ""hi"""');
    expect(csvCell('two\nlines'), '"two\nlines"');
  });
}
