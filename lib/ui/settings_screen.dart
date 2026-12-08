import 'package:flutter/material.dart';

import '../domain/decimal.dart';
import '../domain/model.dart';
import 'app_scope.dart';
import 'common.dart';

/// Grower name and GAP number for reports, defaults for new sprays and
/// blocks, and the way to wipe the phone.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Book _book = BookScope.read(context).book;
  late final _grower = TextEditingController(text: _book.grower);
  late final _gap = TextEditingController(text: _book.gapId);
  late final _operator = TextEditingController(text: _book.operator);
  late final _prohibited = TextEditingController(
    text: _book.prohibited.join(', '),
  );
  late AreaUnit _unit = _book.areaUnit;

  @override
  void dispose() {
    for (final c in [_grower, _gap, _operator, _prohibited]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final error = await BookScope.read(context).apply(
      (b) => b.withSettings(
        grower: _grower.text,
        gapId: _gap.text,
        operator: _operator.text,
        areaUnit: _unit,
        prohibited: splitList(_prohibited.text),
      ),
    );
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  Future<void> _deleteAll() async {
    final store = BookScope.read(context);
    final ok = await confirm(
      context,
      title: 'Delete everything?',
      body:
          'Every product, block, spray, lot and residue result on this phone '
          'is removed. This cannot be undone.',
      action: 'Delete everything',
    );
    if (!ok) return;
    await store.deleteEverything();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Field(_grower, 'Grower / FPO / packhouse (printed on reports)'),
          Field(
            _gap,
            'GAP or farm registration no.',
            helper:
                'e.g. GLOBALG.A.P. GGN or PhilGAP certificate — printed as '
                'declared, never checked',
          ),
          Field(_operator, 'Operator (filled in on new sprays)'),
          Text('Area unit for new blocks', style: text.bodySmall),
          const SizedBox(height: 6),
          SegmentedButton<AreaUnit>(
            segments: [
              for (final u in AreaUnit.values)
                ButtonSegment(value: u, label: Text(u.plural)),
            ],
            selected: {_unit},
            onSelectionChanged: (s) => setState(() => _unit = s.first),
          ),
          const SizedBox(height: 14),
          Field(
            _prohibited,
            'Buyer-prohibited actives for new blocks',
            helper: 'Comma-separated. Each block keeps its own copy.',
            lines: 3,
          ),
          FilledButton(onPressed: _save, child: const Text('Save')),
          const SizedBox(height: 32),
          Text(
            'Everything stays on this phone: no account, no server, no '
            'sync. Share each lot report and the diary CSV to keep a copy '
            'elsewhere.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _deleteAll,
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
  }
}
