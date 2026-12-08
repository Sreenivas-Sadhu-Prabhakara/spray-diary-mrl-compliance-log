import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/decimal.dart';
import '../domain/model.dart';
import 'app_scope.dart';
import 'common.dart';

/// The products this farm sprays, as their labels state them.
class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final products = BookScope.of(context).book.products;
    return Scaffold(
      appBar: AppBar(title: const Text('Products')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
        onPressed: () => push(context, const ProductForm()),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          const Text(
            'Copy each figure from the product label. The PHI is required; '
            'other limits are checked only when you enter them. A spray keeps '
            'the product details it was logged with, so editing here never '
            'changes an old record.',
          ),
          const SizedBox(height: 8),
          if (products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('No products yet.', textAlign: TextAlign.center),
            ),
          for (final p in products)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.name),
              subtitle: Text(
                '${p.activesText}\nPHI ${plural(p.phiDays, 'day')}'
                '${p.maxRateMilli == null ? '' : ' · max ${formatMilli(p.maxRateMilli!)} ${p.rateUnit}'}'
                '${p.registrationNo.isEmpty ? ' · no reg. no.' : ' · ${p.registrationNo}'}',
              ),
              isThreeLine: true,
              onTap: () => push(context, ProductForm(productId: p.id)),
            ),
        ],
      ),
    );
  }
}

class ProductForm extends StatefulWidget {
  const ProductForm({this.productId, super.key});

  final String? productId;

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  late final Product? _old = widget.productId == null
      ? null
      : BookScope.read(context).book.product(widget.productId!);
  late final _name = TextEditingController(text: _old?.name);
  late final _actives = TextEditingController(text: _old?.actives.join(', '));
  late final _reg = TextEditingController(text: _old?.registrationNo);
  late final _phi = TextEditingController(text: _old?.phiDays.toString());
  late final _maxRate = TextEditingController(
    text: _old?.maxRateMilli == null ? '' : formatMilli(_old!.maxRateMilli!),
  );
  late final _maxApps = TextEditingController(
    text: _old?.maxApplications?.toString(),
  );
  late final _interval = TextEditingController(
    text: _old?.minIntervalDays?.toString(),
  );
  late final _crops = TextEditingController(text: _old?.labelCrops.join(', '));
  late final _notes = TextEditingController(text: _old?.notes);
  late ProductUnit _unit = _old?.unit ?? ProductUnit.ml;
  late DoseBasis _basis = _old?.basis ?? DoseBasis.perLitre;

  @override
  void dispose() {
    for (final c in [
      _name,
      _actives,
      _reg,
      _phi,
      _maxRate,
      _maxApps,
      _interval,
      _crops,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Blank → null; a whole number → it; anything else → refused.
  int? _whole(TextEditingController c, String what) {
    final s = c.text.trim();
    if (s.isEmpty) return null;
    final v = int.tryParse(s);
    if (v == null) throw DiaryException('$what must be a whole number');
    return v;
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final error = await store.apply((b) {
      final phi = _whole(_phi, 'PHI');
      if (phi == null) {
        throw const DiaryException('Enter the PHI in days from the label');
      }
      final rateText = _maxRate.text.trim();
      final rate = rateText.isEmpty ? null : parseMilli(rateText);
      if (rateText.isNotEmpty && rate == null) {
        throw const DiaryException('Label maximum dose must be a number');
      }
      return b.putProduct(
        Product(
          id: _old?.id ?? store.newId('p'),
          name: _name.text.trim(),
          actives: splitList(_actives.text),
          phiDays: phi,
          registrationNo: _reg.text.trim(),
          unit: _unit,
          basis: _basis,
          maxRateMilli: rate,
          maxApplications: _whole(_maxApps, 'Maximum sprays'),
          minIntervalDays: _whole(_interval, 'Interval'),
          labelCrops: splitList(_crops.text),
          notes: _notes.text.trim(),
        ),
      );
    });
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final store = BookScope.read(context);
    final ok = await confirm(
      context,
      title: 'Remove ${_old!.name}?',
      body: 'Sprays already logged with it keep their copy of its details.',
      action: 'Remove',
    );
    if (!ok || !mounted) return;
    Navigator.pop(context);
    await store.apply((b) => b.removeProduct(_old.id));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? 'New product' : 'Edit product'),
        actions: [
          if (_old != null)
            IconButton(
              tooltip: 'Remove product',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Field(_name, 'Trade name *'),
          Field(
            _actives,
            'Active ingredient(s) *',
            helper: 'Comma-separated for a mixture',
          ),
          Field(
            _phi,
            'Pre-harvest interval (PHI), days *',
            number: true,
            helper: 'The waiting period on the label for this crop',
          ),
          Field(
            _reg,
            'Registration no. on the label',
            helper: 'CIB&RC (India) or FPA (Philippines) — recorded as printed',
          ),
          Text(
            'Dose is measured in',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          SegmentedButton<ProductUnit>(
            segments: [
              for (final u in ProductUnit.values)
                ButtonSegment(value: u, label: Text(u.symbol)),
            ],
            selected: {_unit},
            onSelectionChanged: (s) => setState(() => _unit = s.first),
          ),
          const SizedBox(height: 10),
          SegmentedButton<DoseBasis>(
            segments: [
              for (final b in DoseBasis.values)
                ButtonSegment(value: b, label: Text(b.short)),
            ],
            selected: {_basis},
            onSelectionChanged: (s) => setState(() => _basis = s.first),
          ),
          const SizedBox(height: 14),
          Field(
            _maxRate,
            'Label maximum dose, ${_unit.symbol}${_basis.short}',
            number: true,
          ),
          Field(_maxApps, 'Maximum sprays per crop cycle', number: true),
          Field(_interval, 'Minimum days between sprays', number: true),
          Field(
            _crops,
            'Crops on the label',
            helper: 'Comma-separated. Leave blank to skip this check.',
          ),
          Field(_notes, 'Notes', lines: 3),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _save,
            child: Text(_old == null ? 'Add product' : 'Save'),
          ),
        ],
      ),
    );
  }
}
