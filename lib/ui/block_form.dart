import 'package:flutter/material.dart';

import '../domain/decimal.dart';
import '../domain/model.dart';
import 'app_scope.dart';
import 'block_screen.dart';
import 'common.dart';

/// New block, or edit one. A new block opens straight after saving.
class BlockForm extends StatefulWidget {
  const BlockForm({this.blockId, super.key});

  final String? blockId;

  @override
  State<BlockForm> createState() => _BlockFormState();
}

class _BlockFormState extends State<BlockForm> {
  late final Book _book = BookScope.read(context).book;
  late final Block? _old = widget.blockId == null
      ? null
      : _book.block(widget.blockId!);
  late final _name = TextEditingController(text: _old?.name);
  late final _crop = TextEditingController(text: _old?.crop);
  late final _variety = TextEditingController(text: _old?.variety);
  late final _season = TextEditingController(text: _old?.season);
  late final _area = TextEditingController(
    text: _old == null ? '' : formatMilli(_old.areaMilli),
  );
  late final _prohibited = TextEditingController(
    text: (_old?.prohibited ?? _book.prohibited).join(', '),
  );
  late AreaUnit _unit = _old?.areaUnit ?? _book.areaUnit;
  String? _areaError;

  @override
  void dispose() {
    for (final c in [_name, _crop, _variety, _season, _area, _prohibited]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final area = parseMilli(_area.text);
    if (area == null || area == 0) {
      setState(() => _areaError = 'Enter the area, e.g. 2.5');
      return;
    }
    final store = BookScope.read(context);
    final id = _old?.id ?? store.newId('b');
    final error = await store.apply((book) {
      final fields = Block(
        id: id,
        name: _name.text.trim(),
        crop: _crop.text.trim(),
        areaMilli: area,
      );
      final old = _old;
      return book.putBlock(
        (old ?? fields).copyWith(
          name: fields.name,
          crop: fields.crop,
          variety: _variety.text.trim(),
          season: _season.text.trim(),
          areaMilli: area,
          areaUnit: _unit,
          prohibited: splitList(_prohibited.text),
        ),
      );
    });
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    if (_old == null) {
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(builder: (_) => BlockScreen(blockId: id)),
      );
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_old == null ? 'New block' : 'Edit block')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Field(_name, 'Block / plot name *'),
          Field(
            _crop,
            'Crop *',
            helper: 'As on the product labels, e.g. Grapes',
          ),
          Field(_variety, 'Variety'),
          Field(_season, 'Season / crop cycle', helper: 'e.g. Rabi 2026'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Field(
                  _area,
                  'Area *',
                  number: true,
                  error: _areaError,
                  onChanged: (_) => setState(() => _areaError = null),
                ),
              ),
              const SizedBox(width: 12),
              SegmentedButton<AreaUnit>(
                segments: [
                  for (final u in AreaUnit.values)
                    ButtonSegment(value: u, label: Text(u.symbol)),
                ],
                selected: {_unit},
                onSelectionChanged: (s) => setState(() => _unit = s.first),
              ),
            ],
          ),
          Field(
            _prohibited,
            'Actives the buyer does not accept',
            helper:
                'Comma-separated. From the buyer\'s list — check their current '
                'version.',
            lines: 3,
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _save,
            child: Text(_old == null ? 'Create block' : 'Save'),
          ),
        ],
      ),
    );
  }
}
