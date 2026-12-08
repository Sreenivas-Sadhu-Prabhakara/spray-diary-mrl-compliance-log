import 'package:flutter/material.dart';

import '../domain/compliance.dart';
import '../domain/dates.dart';
import '../domain/decimal.dart';
import '../domain/model.dart';
import 'app_scope.dart';
import 'common.dart';
import 'products_screen.dart';

/// Log a spray, or correct one. Before saving it shows when the crop may be
/// harvested after it, which planned lots it would push inside the PHI, and
/// any label limit it breaks. It records what happened either way.
class SprayForm extends StatefulWidget {
  const SprayForm({required this.blockId, this.appId, super.key});

  final String blockId;
  final String? appId;

  @override
  State<SprayForm> createState() => _SprayFormState();
}

class _SprayFormState extends State<SprayForm> {
  late final Book _book = BookScope.read(context).book;
  late final Block _block = _book.block(widget.blockId);
  late final Application? _old = widget.appId == null
      ? null
      : _block.applications.firstWhere((a) => a.id == widget.appId);

  late Product? _product = _old?.product;
  late final _date = TextEditingController(text: _old?.date ?? today());
  late final _rate = TextEditingController(
    text: _old == null ? '' : formatMilli(_old.rateMilli),
  );
  late final _water = TextEditingController(
    text: _old == null || _old.waterMilli == 0
        ? ''
        : formatMilli(_old.waterMilli),
  );
  late final _target = TextEditingController(text: _old?.target);
  late final _operator = TextEditingController(
    text: _old?.operator ?? _book.operator,
  );
  late final _equipment = TextEditingController(text: _old?.equipment);
  late final _weather = TextEditingController(text: _old?.weather);
  late final _notes = TextEditingController(text: _old?.notes);

  @override
  void dispose() {
    for (final c in [
      _date,
      _rate,
      _water,
      _target,
      _operator,
      _equipment,
      _weather,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The products to pick from: the library, plus the copy this spray was
  /// logged with if the library no longer has that exact product.
  List<Product> get _choices {
    final old = _old?.product;
    return [
      if (old != null && !_book.products.any((p) => p.id == old.id)) old,
      ..._book.products,
    ];
  }

  bool get _perLitre => _product?.basis == DoseBasis.perLitre;

  /// The spray as typed, or the reason it cannot be one yet.
  (Application?, String?) _draft(String id) {
    final p = _product;
    if (p == null) return (null, 'Pick the product');
    final rate = parseMilli(_rate.text);
    if (rate == null || rate == 0) return (null, 'Enter the dose, e.g. 2.5');
    final water = _perLitre ? parseMilli(_water.text) : 0;
    if (water == null || (_perLitre && water == 0)) {
      return (null, 'Enter the litres of spray solution');
    }
    try {
      return (
        Application(
          id: id,
          date: _date.text.trim(),
          product: p,
          rateMilli: rate,
          waterMilli: water,
          target: _target.text.trim(),
          operator: _operator.text.trim(),
          equipment: _equipment.text.trim(),
          weather: _weather.text.trim(),
          notes: _notes.text.trim(),
        ),
        null,
      );
    } on DiaryException catch (e) {
      return (null, e.message);
    }
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final (app, why) = _draft(_old?.id ?? store.newId('s'));
    if (app == null) return showMessage(context, why!);
    final error = await store.apply((b) => b.putApplication(_block.id, app));
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final store = BookScope.read(context);
    final ok = await confirm(
      context,
      title: 'Delete this spray?',
      body:
          'A spray diary should show every spray. Delete only a spray '
          'logged by mistake.',
      action: 'Delete spray',
    );
    if (!ok || !mounted) return;
    Navigator.pop(context);
    await store.apply((b) => b.removeApplication(_block.id, _old!.id));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final choices = _choices;
    if (choices.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('New spray')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Add the product to your product list first, with its '
                'active ingredient and the PHI from its label.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ProductsScreen(),
                  ),
                ),
                child: const Text('Go to products'),
              ),
            ],
          ),
        ),
      );
    }

    final p = _product;
    final (draft, why) = _draft(_old?.id ?? '_draft');
    final validDate = isDate(_date.text);
    final conflicts = p == null || !validDate
        ? const <Conflict>[]
        : sprayConflicts(_block, _date.text, p.phiDays);
    final labelIssues = draft == null
        ? const <Finding>[]
        : previewSpray(_block, draft);

    return Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? 'New spray' : 'Edit spray'),
        actions: [
          if (_old != null)
            IconButton(
              tooltip: 'Delete spray',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_block.title, style: text.titleMedium),
          const SizedBox(height: 12),
          DateField(_date, 'Spray date *', onChanged: (_) => setState(() {})),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DropdownButtonFormField<String>(
              initialValue: p?.id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Product *'),
              items: [
                for (final c in choices)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text(
                      '${c.name} · ${c.activesText}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (id) => setState(
                () => _product = choices.firstWhere((c) => c.id == id),
              ),
            ),
          ),
          if (p != null) ...[
            Field(
              _rate,
              'Dose, ${p.rateUnit} *',
              number: true,
              helper: p.maxRateMilli == null
                  ? 'Label maximum not entered for this product'
                  : 'Label maximum ${formatMilli(p.maxRateMilli!)} ${p.rateUnit}',
              onChanged: (_) => setState(() {}),
            ),
            if (_perLitre)
              Field(
                _water,
                'Spray solution used, litres *',
                number: true,
                onChanged: (_) => setState(() {}),
              ),
          ],
          Field(_target, 'Target pest / disease'),
          Field(_operator, 'Operator'),
          Field(
            _equipment,
            'Equipment',
            helper: 'e.g. knapsack, boom, mist blower',
          ),
          Field(_weather, 'Weather', helper: 'e.g. calm, 28 °C'),
          Field(_notes, 'Notes', lines: 3),
          if (p != null && validDate)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Figure(
                      'PHI ${plural(p.phiDays, 'day')} → harvest no earlier than',
                      addDays(_date.text, p.phiDays),
                    ),
                    if (draft != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Product for the block: '
                        '${formatMilli(totalUsedMilli(draft, _block))} '
                        '${p.unit.symbol}',
                      ),
                    ],
                    for (final c in conflicts)
                      FindingTile(Finding(Severity.breach, '$c')),
                    for (final f in labelIssues) FindingTile(f),
                    if (conflicts.isEmpty && labelIssues.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('No planned lot falls inside this PHI.'),
                      ),
                  ],
                ),
              ),
            ),
          if (why != null && p != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(why, style: text.bodySmall),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: draft == null ? null : _save,
            child: Text(_old == null ? 'Log spray' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}
