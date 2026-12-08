import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spray_diary/data/book_repository.dart';
import 'package:spray_diary/data/book_store.dart';
import 'package:spray_diary/domain/compliance.dart';
import 'package:spray_diary/main.dart';

/// Runs the real widget tree over a diary held in memory: add a product, a
/// block and a planned lot, log a spray that lands inside the PHI, and read
/// the lot's verdict.
Future<BookStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = BookStore(BookRepository.unavailable());
  await tester.pumpWidget(SprayDiaryApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      f,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(f.last);
  await tester.pumpAndSettle();
  await tester.tap(f.last);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String label, String value) async {
  final f = find.widgetWithText(TextField, label);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.enterText(f, value);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an empty diary explains the first steps', (tester) async {
    await pumpApp(tester);
    expect(find.text('Spray diary'), findsOneWidget);
    expect(find.text('Start with your products'), findsOneWidget);
    expect(find.text('No blocks yet.'), findsOneWidget);
    expect(find.textContaining('gave the app no storage'), findsOneWidget);
  });

  testWidgets('product → block → lot → spray inside the PHI → breach', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await tapText(tester, 'Add products');
    await tapText(tester, 'Add product');
    await enter(tester, 'Trade name *', 'Insecticide B');
    await enter(tester, 'Active ingredient(s) *', 'Active B');
    await enter(tester, 'Pre-harvest interval (PHI), days *', '7');
    await enter(tester, 'Registration no. on the label', 'REG-B-002');
    await tapText(tester, 'Add product');
    expect(find.text('Insecticide B'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tapText(tester, 'New block');
    await enter(tester, 'Block / plot name *', 'B-3 East');
    await enter(tester, 'Crop *', 'Grapes');
    await enter(tester, 'Area *', '2.5');
    await tapText(tester, 'Create block');
    expect(find.text('B-3 East'), findsOneWidget);

    await tapText(tester, 'Add lot');
    await enter(tester, 'Planned harvest date *', '2026-03-06');
    await tapText(tester, 'Add lot');
    expect(find.text('Lot L-01'), findsOneWidget);
    expect(find.text('COMPLIANT'), findsOneWidget);

    await tapText(tester, 'Log spray');
    await enter(tester, 'Spray date *', '2026-03-02');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tapText(tester, 'Insecticide B · Active B');
    await enter(tester, 'Dose, ml/L *', '2');
    await enter(tester, 'Spray solution used, litres *', '400');
    await enter(tester, 'Target pest / disease', 'Thrips');
    await enter(tester, 'Operator', 'Ravi K');
    expect(find.text('2026-03-09'), findsOneWidget);
    expect(find.text('Product for the block: 800 ml'), findsOneWidget);
    expect(
      find.text('Lot L-01 (planned 2026-03-06) would be 3 days inside the PHI'),
      findsOneWidget,
    );
    await tapText(tester, 'Log spray');

    expect(find.text('NOT COMPLIANT'), findsOneWidget);
    final block = store.book.blocks.single;
    expect(block.applications.single.waterMilli, 400000);
    expect(checkLot(block, block.lots.single).verdict, Verdict.breach);

    await tapText(tester, 'Lot L-01');
    expect(find.text('Share compliance report'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('3 d early'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('3 d early'), findsOneWidget);
  });

  testWidgets('a spray cannot be saved without water for a per-litre dose', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapText(tester, 'Add products');
    await tapText(tester, 'Add product');
    await enter(tester, 'Trade name *', 'X');
    await enter(tester, 'Active ingredient(s) *', 'Ax');
    await enter(tester, 'Pre-harvest interval (PHI), days *', '3');
    await tapText(tester, 'Add product');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapText(tester, 'New block');
    await enter(tester, 'Block / plot name *', 'P');
    await enter(tester, 'Crop *', 'Okra');
    await enter(tester, 'Area *', '1');
    await tapText(tester, 'Create block');
    await tapText(tester, 'Log spray');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tapText(tester, 'X · Ax');
    await enter(tester, 'Dose, ml/L *', '1.5');
    expect(find.text('Enter the litres of spray solution'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Log spray');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
  });
}
