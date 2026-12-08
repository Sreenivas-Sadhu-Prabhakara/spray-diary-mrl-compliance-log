import 'package:flutter/material.dart';

import '../domain/compliance.dart';
import '../domain/dates.dart';
import '../domain/model.dart';
import 'app_scope.dart';
import 'block_form.dart';
import 'block_screen.dart';
import 'common.dart';
import 'products_screen.dart';
import 'settings_screen.dart';

/// Every block on this phone, with when each can next be harvested.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spray diary'),
        actions: [
          IconButton(
            tooltip: 'Products',
            icon: const Icon(Icons.science_outlined),
            onPressed: () => push(context, const ProductsScreen()),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => push(context, const SettingsScreen()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New block'),
        onPressed: () => push(context, const BlockForm()),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (!store.isPersistent)
            const Notice(
              'This device gave the app no storage: sprays will be lost when '
              'it closes. Share each report before you leave.',
            ),
          if (store.saveError != null) Notice(store.saveError!),
          if (book.products.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Start with your products', style: text.titleMedium),
                    const SizedBox(height: 6),
                    const Text(
                      'Add each product you spray as its label states it: '
                      'name, active ingredient, pre-harvest interval (PHI), '
                      'and the label dose and limits if you have them.',
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => push(context, const ProductsScreen()),
                      child: const Text('Add products'),
                    ),
                  ],
                ),
              ),
            ),
          if (book.blocks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Text('No blocks yet.', style: text.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                    'A block is one crop cycle on one plot. Log every spray '
                    'on it, plan each harvest lot, and the app tells you '
                    'whether the harvest date clears every PHI.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          for (final b in book.blocks) _BlockTile(b),
        ],
      ),
    );
  }
}

class _BlockTile extends StatelessWidget {
  const _BlockTile(this.block);

  final Block block;

  @override
  Widget build(BuildContext context) {
    final safe = earliestSafeHarvest(block);
    final now = today();
    final String when;
    if (safe == null) {
      when = 'no sprays yet';
    } else if (safe.compareTo(now) <= 0) {
      when = 'all PHIs clear since $safe';
    } else {
      when =
          'harvest from $safe (${plural(daysBetween(now, safe), 'day')} to go)';
    }
    final next = block.lots.where((l) => !l.harvested).firstOrNull;
    final nextCheck = next == null ? null : checkLot(block, next);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(block.title),
      subtitle: Text(
        '${plural(block.applications.length, 'spray')} · $when'
        '${next == null ? '' : '\nNext lot ${next.code} on ${next.date}'}',
      ),
      isThreeLine: next != null,
      trailing: nextCheck == null ? null : VerdictBadge(nextCheck.verdict),
      onTap: () => push(context, BlockScreen(blockId: block.id)),
    );
  }
}
