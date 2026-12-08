import 'package:flutter/material.dart';

import '../domain/compliance.dart';
import '../domain/decimal.dart';
import '../domain/model.dart';
import '../domain/report.dart';
import 'app_scope.dart';
import 'common.dart';
import 'lot_form.dart';
import 'residue_form.dart';

/// One harvest lot: its verdict, why, the sprays it depends on, its residue
/// results, and the report to send.
class LotScreen extends StatelessWidget {
  const LotScreen({required this.blockId, required this.lotId, super.key});

  final String blockId;
  final String lotId;

  Future<void> _delete(BuildContext context, HarvestLot lot) async {
    final store = BookScope.read(context);
    final ok = await confirm(
      context,
      title: 'Delete lot ${lot.code}?',
      body:
          'The lot and its residue results are removed. Sprays stay in '
          'the block\'s diary.',
      action: 'Delete lot',
    );
    if (!ok || !context.mounted) return;
    Navigator.pop(context);
    await store.apply((b) => b.removeLot(blockId, lotId));
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final b = book.blocks.where((x) => x.id == blockId).firstOrNull;
    final lot = b?.lots.where((l) => l.id == lotId).firstOrNull;
    if (b == null || lot == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final c = checkLot(b, lot);
    final text = Theme.of(context).textTheme;
    final name = 'Lot ${lot.code} ${b.crop}';

    return Scaffold(
      appBar: AppBar(
        title: Text('Lot ${lot.code}'),
        actions: [
          IconButton(
            tooltip: 'Edit lot',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () =>
                push(context, LotForm(blockId: blockId, lotId: lotId)),
          ),
          IconButton(
            tooltip: 'Delete lot',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, lot),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            '${b.title}\n${lot.harvested ? 'Harvested' : 'Planned harvest'} '
            '${lot.date}'
            '${lot.buyer.isEmpty ? '' : ' · ${lot.buyer}'}'
            '${lot.market.isEmpty ? '' : ' · ${lot.market}'}',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Figure(
                          'Every PHI clears on',
                          c.safeFrom ?? 'no sprays',
                        ),
                      ),
                      VerdictBadge(c.verdict),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (c.findings.isEmpty)
                    const Text(
                      'Every spray before this harvest cleared its PHI and '
                      'the label limits entered; no residue over its MRL.',
                    ),
                  for (final f in c.findings) FindingTile(f),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.ios_share),
            label: const Text('Share compliance report'),
            onPressed: () => shareText(
              context,
              lotReport(book, b, lot),
              'Spray diary and residue report · $name',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => shareText(
                  context,
                  sprayCsv(b, harvestDate: lot.date),
                  'Sprays · $name (CSV)',
                ),
                child: const Text('Sprays CSV'),
              ),
              OutlinedButton(
                onPressed: () => shareText(
                  context,
                  residueCsv(b, lot),
                  'Residues · $name (CSV)',
                ),
                child: const Text('Residues CSV'),
              ),
              OutlinedButton(
                onPressed: () =>
                    copyText(context, lotReport(book, b, lot), 'Report'),
                child: const Text('Copy report'),
              ),
            ],
          ),
          Heading(
            'Residue tests (${lot.residues.length})',
            trailing: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add result'),
              onPressed: () =>
                  push(context, ResidueForm(blockId: blockId, lotId: lotId)),
            ),
          ),
          if (lot.residues.isEmpty)
            const Text(
              'Enter each line of the lab\'s residue report with the MRL '
              'for the destination market.',
            ),
          for (final r in lot.residues)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r.active),
              subtitle: Text(
                '${r.detected == null ? 'Not detected' : '${formatResidue(r.detected!)} mg/kg'}'
                ' · MRL ${r.mrl == null ? 'not entered' : '${formatResidue(r.mrl!)} mg/kg'}'
                '${r.mrlSource.isEmpty ? '' : ' (${r.mrlSource})'}',
              ),
              trailing: Text(
                residueResult(r),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: r.exceeds ? Theme.of(context).colorScheme.error : null,
                ),
              ),
              onTap: () => push(
                context,
                ResidueForm(blockId: blockId, lotId: lotId, resultId: r.id),
              ),
            ),
          Heading('Sprays before harvest (${c.rows.length})'),
          for (final r in c.rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${r.app.date} · ${r.app.product.name}'),
              subtitle: Text(
                '${doseText(r.app)} · total ${totalText(r)}\n'
                'PHI ${r.app.product.phiDays} d → ${r.app.safeFrom}',
              ),
              isThreeLine: true,
              trailing: Text(
                r.phiOk ? 'OK' : '${r.daysShort} d early',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: r.phiOk ? null : Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
