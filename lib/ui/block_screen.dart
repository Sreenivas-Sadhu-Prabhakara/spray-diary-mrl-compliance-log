import 'package:flutter/material.dart';

import '../domain/compliance.dart';
import '../domain/dates.dart';
import '../domain/model.dart';
import '../domain/report.dart';
import 'app_scope.dart';
import 'block_form.dart';
import 'common.dart';
import 'lot_form.dart';
import 'lot_screen.dart';
import 'spray_form.dart';

/// One block: when it can be harvested, its harvest lots, and its diary.
class BlockScreen extends StatefulWidget {
  const BlockScreen({required this.blockId, super.key});

  final String blockId;

  @override
  State<BlockScreen> createState() => _BlockScreenState();
}

class _BlockScreenState extends State<BlockScreen> {
  final _whatIf = TextEditingController();

  @override
  void dispose() {
    _whatIf.dispose();
    super.dispose();
  }

  Future<void> _delete(Block b) async {
    final store = BookScope.read(context);
    final ok = await confirm(
      context,
      title: 'Delete ${b.name}?',
      body:
          'Its ${plural(b.applications.length, 'spray')} and '
          '${plural(b.lots.length, 'lot')} are removed from this phone. '
          'Share the reports first if you need them.',
      action: 'Delete block',
    );
    if (!ok || !mounted) return;
    Navigator.pop(context);
    await store.apply((book) => book.removeBlock(b.id));
  }

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    final b = book.blocks.where((x) => x.id == widget.blockId).firstOrNull;
    if (b == null) return const Scaffold(body: SizedBox.shrink());
    final text = Theme.of(context).textTheme;
    final safe = earliestSafeHarvest(b);
    final now = today();
    final whatIf = isDate(_whatIf.text) ? checkHarvest(b, _whatIf.text) : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(b.name),
        actions: [
          IconButton(
            tooltip: 'Edit block',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => push(context, BlockForm(blockId: b.id)),
          ),
          IconButton(
            tooltip: 'Share spray diary CSV',
            icon: const Icon(Icons.ios_share),
            onPressed: () => shareText(
              context,
              sprayCsv(b),
              'Spray diary ${b.name} ${b.crop}',
            ),
          ),
          IconButton(
            tooltip: 'Delete block',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(b),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.water_drop_outlined),
        label: const Text('Log spray'),
        onPressed: () => push(context, SprayForm(blockId: b.id)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Text(
            '${b.crop}${b.variety.isEmpty ? '' : ' · ${b.variety}'} · '
            '${areaText(b)}${b.season.isEmpty ? '' : ' · ${b.season}'}',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Figure('Every PHI clears on', safe ?? 'no sprays yet'),
                  if (safe != null && safe.compareTo(now) > 0)
                    Text('${plural(daysBetween(now, safe), 'day')} from today'),
                  const SizedBox(height: 12),
                  DateField(
                    _whatIf,
                    'Can I harvest on…',
                    onChanged: (_) => setState(() {}),
                  ),
                  if (whatIf != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Harvest on ${whatIf.date}',
                            style: text.titleMedium,
                          ),
                        ),
                        VerdictBadge(whatIf.verdict),
                      ],
                    ),
                    if (whatIf.findings.isEmpty)
                      const Text('Every spray before it has cleared its PHI.'),
                    for (final f in whatIf.findings) FindingTile(f),
                  ],
                ],
              ),
            ),
          ),
          Heading(
            'Harvest lots',
            trailing: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add lot'),
              onPressed: () => push(context, LotForm(blockId: b.id)),
            ),
          ),
          if (b.lots.isEmpty)
            const Text(
              'Plan each harvest or picking as a lot. Every lot is checked '
              'against the PHI of every spray before it.',
            ),
          for (final l in b.lots)
            Builder(
              builder: (context) {
                final c = checkLot(b, l);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Lot ${l.code}'),
                  subtitle: Text(
                    '${l.harvested ? 'Harvested' : 'Planned'} ${l.date}'
                    '${l.buyer.isEmpty ? '' : ' · ${l.buyer}'}'
                    '${l.residues.isEmpty ? '' : ' · ${plural(l.residues.length, 'residue result')}'}',
                  ),
                  trailing: VerdictBadge(c.verdict),
                  onTap: () =>
                      push(context, LotScreen(blockId: b.id, lotId: l.id)),
                );
              },
            ),
          Heading('Spray diary (${b.applications.length})'),
          if (b.applications.isEmpty)
            const Text('No sprays logged on this block yet.'),
          for (final a in b.applications.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${a.date} · ${a.product.name}'),
              subtitle: Text(
                '${doseText(a)} · ${a.product.activesText}\n'
                'PHI ${plural(a.product.phiDays, 'day')} → harvest from '
                '${a.safeFrom}${a.target.isEmpty ? '' : ' · ${a.target}'}',
              ),
              isThreeLine: true,
              onTap: () => push(context, SprayForm(blockId: b.id, appId: a.id)),
            ),
        ],
      ),
    );
  }
}
