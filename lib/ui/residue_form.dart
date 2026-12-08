import 'package:flutter/material.dart';

import '../domain/compliance.dart';
import '../domain/decimal.dart';
import '../domain/model.dart';
import 'app_scope.dart';
import 'common.dart';

/// One line of a lab's residue report, with the MRL to compare it to.
class ResidueForm extends StatefulWidget {
  const ResidueForm({
    required this.blockId,
    required this.lotId,
    this.resultId,
    super.key,
  });

  final String blockId;
  final String lotId;
  final String? resultId;

  @override
  State<ResidueForm> createState() => _ResidueFormState();
}

class _ResidueFormState extends State<ResidueForm> {
  late final Block _block = BookScope.read(context).book.block(widget.blockId);
  late final HarvestLot _lot = _block.lot(widget.lotId);
  late final ResidueResult? _old = widget.resultId == null
      ? null
      : _lot.residues.firstWhere((r) => r.id == widget.resultId);
  late final _active = TextEditingController(text: _old?.active);
  late final _detected = TextEditingController(
    text: _old?.detected == null ? '' : formatResidue(_old!.detected!),
  );
  late final _mrl = TextEditingController(
    text: _old?.mrl == null ? '' : formatResidue(_old!.mrl!),
  );
  late final _source = TextEditingController(
    text: _old?.mrlSource ?? _lot.market,
  );
  late final _lab = TextEditingController(
    text: _old?.lab ?? _lot.residues.lastOrNull?.lab,
  );
  late final _report = TextEditingController(
    text: _old?.reportNo ?? _lot.residues.lastOrNull?.reportNo,
  );
  late bool _nd = _old != null && _old.detected == null;
  String? _detError;
  String? _mrlError;

  @override
  void dispose() {
    for (final c in [_active, _detected, _mrl, _source, _lab, _report]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final det = _nd ? null : parseResidue(_detected.text);
    final mrl = _mrl.text.trim().isEmpty ? null : parseResidue(_mrl.text);
    setState(() {
      _detError = !_nd && det == null
          ? 'Enter mg/kg (up to 4 decimals), or tick not detected'
          : null;
      _mrlError = _mrl.text.trim().isNotEmpty && (mrl == null || mrl == 0)
          ? 'Enter mg/kg, e.g. 0.01'
          : null;
    });
    if (_detError != null || _mrlError != null) return;
    final store = BookScope.read(context);
    final error = await store.apply(
      (b) => b.putResidue(
        _block.id,
        _lot.id,
        ResidueResult(
          id: _old?.id ?? store.newId('r'),
          active: _active.text.trim(),
          detected: det,
          mrl: mrl,
          mrlSource: _source.text.trim(),
          lab: _lab.text.trim(),
          reportNo: _report.text.trim(),
        ),
      ),
    );
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final store = BookScope.read(context);
    Navigator.pop(context);
    await store.apply((b) => b.removeResidue(_block.id, _lot.id, _old!.id));
  }

  @override
  Widget build(BuildContext context) {
    final sprayed = checkLot(_block, _lot).activesSprayed;
    return Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? 'Add residue result' : 'Edit result'),
        actions: [
          if (_old != null)
            IconButton(
              tooltip: 'Delete result',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Field(_active, 'Active ingredient tested *'),
          if (sprayed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final a in sprayed)
                    ActionChip(
                      label: Text(a),
                      onPressed: () => setState(() => _active.text = a),
                    ),
                ],
              ),
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Not detected (below the lab\'s LOQ)'),
            value: _nd,
            onChanged: (v) => setState(() => _nd = v ?? false),
          ),
          if (!_nd)
            Field(
              _detected,
              'Residue found, mg/kg *',
              number: true,
              error: _detError,
            ),
          Field(
            _mrl,
            'MRL for the destination market, mg/kg',
            number: true,
            error: _mrlError,
            helper:
                'From the market\'s current MRL list or the buyer — check '
                'current rules; limits change.',
          ),
          Field(
            _source,
            'Where the MRL comes from',
            helper: 'e.g. EU, Codex, FSSAI, buyer spec',
          ),
          Field(_lab, 'Laboratory'),
          Field(_report, 'Lab report no.'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _save,
            child: Text(_old == null ? 'Add result' : 'Save'),
          ),
        ],
      ),
    );
  }
}
