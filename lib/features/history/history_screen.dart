import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import 'charge_list_tile.dart';
import 'history_filter_bar.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  DateFilter _filter = const DateFilter();

  @override
  Widget build(BuildContext context) {
    final chargesAsync = ref.watch(chargeListProvider(_filter));
    final socAsync = ref.watch(liveSocProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Charge History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart),
            onPressed: () => Navigator.pushNamed(context, '/charts'),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live SOC header card
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Text('🏠🔋 Home battery: ',
                      style: TextStyle(fontSize: 16)),
                  socAsync.when(
                    data: (soc) => Text('${soc.toInt()}%',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    loading: () => const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    error: (_, __) =>
                        const Text('--', style: TextStyle(color: Colors.grey)),
                  ),
                ],
              ),
            ),
          ),
          HistoryFilterBar(onFilterChanged: (f) => setState(() => _filter = f)),
          Expanded(
            child: chargesAsync.when(
              data: (charges) => charges.isEmpty
                  ? const Center(child: Text('No charges recorded yet.'))
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(chargeListProvider(_filter)),
                      child: ListView.separated(
                        itemCount: charges.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) =>
                            ChargeListTile(charge: charges[i]),
                      ),
                    ),
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, '/track'),
        icon: const Icon(Icons.bolt),
        label: const Text('Track Charge'),
      ),
    );
  }
}
