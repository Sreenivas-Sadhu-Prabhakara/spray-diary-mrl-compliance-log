import 'package:flutter/material.dart';

import '../domain/compliance.dart';
import '../domain/dates.dart';
import '../domain/model.dart';
import 'app_scope.dart';
import 'common.dart';

/// Plan a harvest lot, mark it harvested, or change its date. The PHI check
/// for the date typed is shown before saving.
class LotForm extends StatefulWidget {
  const LotForm({required this.blockId, this.lotId, super.key});

  final String blockId;
  final String? lotId;

  @override
  State<LotForm> createState() => _LotFormState();
}

class _LotFormState extends State<LotForm> {
  late final Block _block = BookScope.read(context).book.block(widget.blockId);
  late final HarvestLot? _old = widget.lotId == null
      ? null
      : _block.lot(widget.lotId!);
  late final _code = TextEditingController(
    text:
        _old?.code ??
        'L-${(_block.lots.length + 1).toString().padLeft(2, '0')}',
  );
  late final _date = TextEditingController(
    text: _old?.date ?? earliestSafeHarvest(_block) ?? today(),
  );
  late final _buyer = TextEditingController(text: _old?.buyer);
  late final _market = TextEditingController(text: _old?.market);
  late final _notes = TextEditingController(text: _old?.notes);
  late bool _harvested = _old?.harvested ?? false;

  @override
  void dispose() {
    for (final c in [_code, _date, _buyer, _market, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final error = await store.apply((b) {
      final fresh = HarvestLot(
        id: _old?.id ?? store.newId('l'),
        code: _code.text.trim(),
        date: _date.text.trim(),
      );
      return b.putLot(
        _block.id,
        (_old ?? fresh).copyWith(
          code: fresh.code,
          date: fresh.date,
          harvested: _harvested,
          buyer: _buyer.text.trim(),
          market: _market.text.trim(),
          notes: _notes.text.trim(),
        ),
      );
    });
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final check = isDate(_date.text) ? checkHarvest(_block, _date.text) : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? 'Add harvest lot' : 'Edit lot'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Field(
            _code,
            'Lot code *',
            helper: 'As written on crates and the packhouse docket',
          ),
          DateField(
            _date,
            _harvested ? 'Harvest date *' : 'Planned harvest date *',
            onChanged: (_) => setState(() {}),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Already harvested'),
            value: _harvested,
            onChanged: (v) => setState(() => _harvested = v),
          ),
          Field(_buyer, 'Buyer / exporter'),
          Field(
            _market,
            'Destination market',
            helper: 'e.g. EU, UK, UAE, Japan, domestic',
          ),
          Field(_notes, 'Notes', lines: 3),
          if (check != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Sprays before ${check.date}: ${check.rows.length}',
                          ),
                        ),
                        VerdictBadge(check.verdict),
                      ],
                    ),
                    if (check.safeFrom != null)
                      Text('Every PHI clears on ${check.safeFrom}'),
                    for (final f in check.findings) FindingTile(f),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _save,
            child: Text(_old == null ? 'Add lot' : 'Save'),
          ),
        ],
      ),
    );
  }
}
