import 'package:flutter_test/flutter_test.dart';
import 'package:spray_diary/domain/compliance.dart';
import 'package:spray_diary/domain/decimal.dart';
import 'package:spray_diary/domain/model.dart';

import 'fixtures.dart';

List<String> breaches(HarvestCheck c) => [
  for (final f in c.findings)
    if (f.severity == Severity.breach) f.message,
];

void main() {
  group('worked example', () {
    final b = exampleBlock();

    test('product used on the block', () {
      final t = {for (final a in b.applications) a.id: totalUsedMilli(a, b)};
      expect(t['a-1'], 800000); // 2 ml/L × 400 L
      // 450 g/ha × 2.5 acres (1.0117141056 ha) = 455.27134752 g
      expect(t['a-3'], 455271);
      expect(t['a-4'], 625000); // 250 ml/acre × 2.5 acres
    });

    test('per-acre dose on a block measured in hectares', () {
      final ha = b.copyWith(areaMilli: 1000, areaUnit: AreaUnit.hectare);
      final a = b.applications.last; // 250 ml/acre
      // 250 × 2.4710538147 acres = 617.763 ml
      expect(totalUsedMilli(a, ha), 617763);
    });

    test('earliest safe harvest is the latest PHI to run out', () {
      expect(earliestSafeHarvest(b), '2026-03-09');
      expect(earliestSafeHarvest(b.copyWith(applications: [])), isNull);
    });

    test('G-01 on 6 March is inside Insecticide B\'s 7-day PHI', () {
      final c = checkLot(b, lotG01);
      expect(c.verdict, Verdict.breach);
      expect(c.safeFrom, '2026-03-09');
      expect(c.rows.map((r) => r.daysShort), [0, 0, 0, 3]);
      expect(breaches(c), [
        '2026-03-02 Insecticide B: PHI 7 days → harvest from 2026-03-09; '
            '2026-03-06 is 3 days early',
      ]);
    });

    test('G-02 on 12 March clears every PHI and residue limit', () {
      final c = checkLot(b, lotG02);
      expect(c.findings, isEmpty);
      expect(c.verdict, Verdict.compliant);
      expect(c.activesSprayed, [
        'Active A',
        'Active C1',
        'Active C2',
        'Active B',
      ]);
    });
  });

  group('PHI', () {
    final b = exampleBlock();

    test(
      'harvest exactly on the safe day is allowed; one day before is not',
      () {
        expect(checkHarvest(b, '2026-03-09').verdict, Verdict.compliant);
        final c = checkHarvest(b, '2026-03-08');
        expect(c.verdict, Verdict.breach);
        expect(c.rows.last.daysShort, 1);
      },
    );

    test('sprays after the harvest date are left out of that harvest', () {
      final c = checkHarvest(b, '2026-02-15');
      expect(c.rows.map((r) => r.app.id), ['a-1', 'a-2', 'a-3']);
      // a-1/a-2 (PHI 30) clear 2026-02-04 and 2026-02-19.
      expect(breaches(c), hasLength(2)); // a-2 by 4 days, a-3 by 9 days
      expect(c.rows.map((r) => r.daysShort), [0, 4, 9]);
    });

    test(
      'a spray on the harvest day counts, and only a 0-day PHI clears it',
      () {
        final zero = Product(
          id: 'p-z',
          name: 'Bio Z',
          actives: ['Active Z'],
          phiDays: 0,
          registrationNo: 'R',
        );
        final one = Product(
          id: 'p-o',
          name: 'One',
          actives: ['Active O'],
          phiDays: 1,
          registrationNo: 'R',
        );
        final base = b.copyWith(applications: []);
        final z = base.copyWith(
          applications: [spray('z', '2026-03-12', zero, 1000)],
        );
        expect(checkHarvest(z, '2026-03-12').verdict, Verdict.compliant);
        final o = base.copyWith(
          applications: [spray('o', '2026-03-12', one, 1000)],
        );
        expect(checkHarvest(o, '2026-03-12').rows.single.daysShort, 1);
      },
    );

    test('the PHI logged with the spray is used, not a later label edit', () {
      final book = exampleBook().putProduct(
        Product(
          id: 'p-b',
          name: 'Insecticide B',
          actives: ['Active B'],
          phiDays: 2,
          registrationNo: 'REG-B-002',
          basis: DoseBasis.perAcre,
        ),
      );
      final block = book.block('b-1');
      expect(book.product('p-b').phiDays, 2);
      expect(checkLot(block, lotG01).verdict, Verdict.breach);
    });
  });

  group('planning warning before a spray is logged', () {
    final b = exampleBlock();

    test('lists every lot inside the new PHI window', () {
      final c = sprayConflicts(b, '2026-03-02', 7);
      expect(c.map((x) => x.lot.code), ['G-01']);
      expect(c.single.daysShort, 3);
      expect(
        c.single.toString(),
        'Lot G-01 (planned 2026-03-06) would be 3 days inside the PHI',
      );
      expect(sprayConflicts(b, '2026-03-02', 14).map((x) => x.daysShort), [
        10,
        4,
      ]);
    });

    test('lots harvested before the spray are not touched', () {
      expect(sprayConflicts(b, '2026-03-07', 30), [
        isA<Conflict>().having((c) => c.lot.code, 'lot', 'G-02'),
      ]);
      expect(sprayConflicts(b, '2026-03-13', 30), isEmpty);
    });

    test('a spray on a harvest day conflicts unless PHI is 0', () {
      expect(sprayConflicts(b, '2026-03-06', 1), hasLength(1));
      expect(sprayConflicts(b, '2026-03-06', 0), isEmpty);
    });
  });

  group('label and buyer checks', () {
    final b = exampleBlock();

    test('dose over the label maximum', () {
      final f = previewSpray(b, spray('n', '2026-03-03', fungicideC, 500001));
      expect(f.single.severity, Severity.breach);
      expect(f.single.message, contains('over the label maximum of 500 g/ha'));
      expect(
        previewSpray(b, spray('n', '2026-03-03', fungicideC, 500000)),
        isEmpty,
      );
    });

    test('more sprays than the label allows', () {
      final f = previewSpray(b, spray('n', '2026-03-01', fungicideA, 2000));
      expect(f.map((x) => x.message), [
        '2026-03-01 Fungicide A: 3rd spray this cycle; label allows 2 sprays',
      ]);
    });

    test('sprays closer than the label interval', () {
      final two = b.copyWith(
        applications: [
          spray('x', '2026-01-05', fungicideA, 2000),
          spray('y', '2026-01-12', fungicideA, 2000),
        ],
      );
      final c = checkHarvest(two, '2026-03-30');
      expect(breaches(c), [
        '2026-01-12 Fungicide A: 7 days after the previous spray; label '
            'interval is 10 days',
      ]);
    });

    test('crop not on the label', () {
      final chilli = b.copyWith(crop: 'chilli');
      expect(
        previewSpray(chilli, spray('n', '2026-03-03', insecticideB, 1)),
        isEmpty,
      ); // label crops compare without case
      final okra = b.copyWith(crop: 'Okra');
      final f = previewSpray(okra, spray('n', '2026-03-03', insecticideB, 1));
      expect(f.single.message, contains('do not include Okra'));
    });

    test('prohibited active, matched without case or spacing', () {
      final p = b.copyWith(prohibited: ['active  c2']);
      final c = checkHarvest(p, '2026-03-12');
      expect(
        breaches(c).single,
        contains('Active C2 is on the buyer\'s prohibited list'),
      );
    });

    test('missing registration no., operator and target are warnings', () {
      final bare = Product(id: 'p-x', name: 'X', actives: ['Ax'], phiDays: 1);
      final f = previewSpray(
        b,
        spray('n', '2026-03-03', bare, 1000, operator: '', target: ''),
      );
      expect(f.single.severity, Severity.warning);
      expect(
        f.single.message,
        '2026-03-03 X: record has no registration no., operator, '
        'target pest/disease',
      );
      final c = checkHarvest(
        b.copyWith(
          applications: [spray('n', '2026-01-01', bare, 1000, operator: '')],
        ),
        '2026-02-01',
      );
      expect(c.verdict, Verdict.check);
    });
  });

  group('residues', () {
    final b = exampleBlock();
    HarvestLot withResults(List<ResidueResult> r) =>
        lotG02.copyWith(residues: r);

    test('over the MRL is a breach; equal to it is within', () {
      final over = checkLot(
        b,
        withResults([
          ResidueResult(
            id: '1',
            active: 'Active B',
            detected: 101,
            mrl: 100,
            mrlSource: 'EU',
          ),
        ]),
      );
      expect(breaches(over), [
        'Active B residue 0.0101 mg/kg is over the MRL of 0.01 mg/kg (EU)',
      ]);
      final equal = checkLot(
        b,
        withResults([
          ResidueResult(id: '1', active: 'Active B', detected: 100, mrl: 100),
        ]),
      );
      expect(equal.verdict, Verdict.compliant);
    });

    test('a detection with no MRL entered asks for the limit', () {
      final c = checkLot(
        b,
        withResults([ResidueResult(id: '1', active: 'active a', detected: 30)]),
      );
      expect(c.verdict, Verdict.check);
      expect(
        c.findings.single.message,
        contains('no MRL entered — check the current limit for EU'),
      );
    });

    test('a residue of something never sprayed is flagged', () {
      final c = checkLot(
        b,
        withResults([
          ResidueResult(id: '1', active: 'Active Q', detected: 30, mrl: 100),
          ResidueResult(id: '2', active: 'Active R', mrl: 100), // ND: fine
        ]),
      );
      expect(
        c.findings.single.message,
        startsWith(
          'Active Q residue found but Active Q is not in the spray diary',
        ),
      );
    });
  });
}
