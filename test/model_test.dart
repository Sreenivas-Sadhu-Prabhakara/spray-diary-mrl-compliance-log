import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:spray_diary/domain/decimal.dart';
import 'package:spray_diary/domain/model.dart';

import 'fixtures.dart';

Matcher refuses(String text) => throwsA(
  isA<DiaryException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  group('validation', () {
    test('product needs a name, an active and a PHI in range', () {
      expect(
        () => Product(id: 'x', name: ' ', actives: ['A'], phiDays: 1),
        refuses('product (trade) name'),
      );
      expect(
        () => Product(id: 'x', name: 'N', actives: [], phiDays: 1),
        refuses('active ingredient'),
      );
      expect(
        () => Product(id: 'x', name: 'N', actives: ['A'], phiDays: -1),
        refuses('0–365'),
      );
      expect(
        () => Product(
          id: 'x',
          name: 'N',
          actives: ['A'],
          phiDays: 1,
          maxApplications: 0,
        ),
        refuses('at least 1'),
      );
    });

    test(
      'spray needs a real date, a dose, and water for a per-litre label',
      () {
        expect(
          () => Application(
            id: 'a',
            date: '2026-02-30',
            product: fungicideA,
            rateMilli: 1,
            waterMilli: 1,
          ),
          refuses('yyyy-mm-dd'),
        );
        expect(
          () => Application(
            id: 'a',
            date: '2026-02-03',
            product: fungicideA,
            rateMilli: 0,
            waterMilli: 1,
          ),
          refuses('dose'),
        );
        expect(
          () => Application(
            id: 'a',
            date: '2026-02-03',
            product: fungicideA,
            rateMilli: 1,
          ),
          refuses('litres'),
        );
        // A per-area label needs no water figure.
        expect(
          Application(
            id: 'a',
            date: '2026-02-03',
            product: insecticideB,
            rateMilli: 1,
          ).safeFrom,
          '2026-02-10',
        );
      },
    );

    test('block, lot and residue checks', () {
      expect(
        () => Block(id: 'b', name: 'B', crop: 'Grapes', areaMilli: 0),
        refuses('area'),
      );
      expect(
        () => HarvestLot(id: 'l', code: 'L', date: '6/3/2026'),
        refuses('harvest date'),
      );
      expect(() => ResidueResult(id: 'r', active: 'A', mrl: 0), refuses('MRL'));
    });
  });

  group('book changes', () {
    test('products are kept sorted and names are unique', () {
      var book = const Book().putProduct(insecticideB).putProduct(fungicideA);
      expect(book.products.map((p) => p.name), [
        'Fungicide A',
        'Insecticide B',
      ]);
      expect(
        () => book.putProduct(
          Product(id: 'z', name: 'fungicide  a', actives: ['Q'], phiDays: 1),
        ),
        refuses('already in the list'),
      );
      book = book.removeProduct('p-a');
      expect(book.products.single.id, 'p-b');
    });

    test('sprays are kept in date order whatever order they are logged', () {
      var book = exampleBook();
      book = book.putApplication(
        'b-1',
        spray('a-0', '2026-01-01', fungicideA, 1000),
      );
      expect(book.block('b-1').applications.first.id, 'a-0');
      book = book.removeApplication('b-1', 'a-0');
      expect(book.block('b-1').applications.first.id, 'a-1');
    });

    test('editing a spray replaces it', () {
      final book = exampleBook().putApplication(
        'b-1',
        spray('a-4', '2026-03-02', insecticideB, 200000),
      );
      final apps = book.block('b-1').applications;
      expect(apps, hasLength(4));
      expect(apps.last.rateMilli, 200000);
    });

    test('lot codes are unique per block; residues add and remove', () {
      var book = exampleBook();
      expect(
        () => book.putLot(
          'b-1',
          HarvestLot(id: 'new', code: 'g-01', date: '2026-03-20'),
        ),
        refuses('already exists'),
      );
      book = book.putResidue(
        'b-1',
        'l-1',
        ResidueResult(id: 'r-9', active: 'Active B', detected: 10, mrl: 100),
      );
      expect(book.block('b-1').lot('l-1').residues.single.id, 'r-9');
      book = book.removeResidue('b-1', 'l-1', 'r-9');
      expect(book.block('b-1').lot('l-1').residues, isEmpty);
      book = book.removeLot('b-1', 'l-1');
      expect(book.block('b-1').lots.single.code, 'G-02');
    });

    test('a missing block or lot is a readable refusal', () {
      expect(() => exampleBook().block('nope'), refuses('no longer exists'));
      expect(
        () => exampleBook().block('b-1').lot('nope'),
        refuses('no longer exists'),
      );
    });

    test('new blocks go first; removing one leaves the rest', () {
      final b2 = Block(id: 'b-2', name: 'C-1', crop: 'Chilli', areaMilli: 1000);
      final book = exampleBook().putBlock(b2);
      expect(book.blocks.map((b) => b.id), ['b-2', 'b-1']);
      expect(book.removeBlock('b-1').blocks.single.id, 'b-2');
    });
  });

  group('JSON', () {
    test('round-trips the whole example exactly', () {
      final book = exampleBook().withSettings(
        grower: ' Example Grape Growers FPO ',
        gapId: 'GGN 1',
        operator: 'Ravi K',
        areaUnit: AreaUnit.hectare,
        prohibited: ['Active X'],
      );
      final text = jsonEncode(book.toJson());
      final back = Book.fromJson(jsonDecode(text));
      expect(jsonEncode(back.toJson()), text);
      expect(back.grower, 'Example Grape Growers FPO');
      expect(back.areaUnit, AreaUnit.hectare);
      final b = back.block('b-1');
      expect(b.applications[2].product.basis, DoseBasis.perHectare);
      expect(b.applications[2].product.unit, ProductUnit.g);
      expect(b.lot('l-2').residues[0].detected, isNull);
      expect(b.lot('l-2').residues[1].detected, 80);
    });

    test('anything else is a FormatException, not a crash', () {
      expect(() => Book.fromJson([1, 2]), throwsFormatException);
      expect(
        () => Book.fromJson({
          'blocks': [
            {'id': 'b', 'name': 'B', 'crop': 'C', 'area': 0},
          ],
        }),
        throwsFormatException,
      );
      expect(Book.fromJson(<String, Object?>{}).blocks, isEmpty);
    });
  });

  test('splitList and norm', () {
    expect(splitList(' Active A , active  b;\nC,, '), [
      'Active A',
      'active b',
      'C',
    ]);
    expect(norm('  Active   B '), 'active b');
  });
}
