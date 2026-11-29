import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db_service.dart';
import '../gateway_service.dart';
import 'message_detail_sheet.dart';

typedef _Filter = ({String label, String? direction, String? status});

const _filters = <_Filter>[
  (label: 'All', direction: null, status: null),
  (label: 'Sent', direction: 'outbound', status: 'sent'),
  (label: 'Recv', direction: 'inbound', status: null),
  (label: 'Fail', direction: null, status: 'failed'),
  (label: 'Dlvd', direction: 'outbound', status: 'delivered'),
];

class ActivityScreen extends StatefulWidget {
  final GatewayService service;
  const ActivityScreen({super.key, required this.service});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  List<SmsRecord> _records = [];
  bool _loading = true;
  int _filterIdx = 0;

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    widget.service.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final f = _filters[_filterIdx];
    final records = await widget.service.queryFiltered(
      direction: f.direction,
      status: f.status,
    );
    if (mounted) {
      setState(() {
        _records = records;
        _loading = false;
      });
    }
  }

  void _selectFilter(int idx) {
    if (_filterIdx == idx) return;
    setState(() {
      _filterIdx = idx;
      _loading = true;
    });
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _loading = true);
              _reload();
            },
            tooltip: 'Refresh',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: _FilterBar(
            selected: _filterIdx,
            onSelect: _selectFilter,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
              ? Center(
                  child: Text(
                    'No messages.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                )
              : ListView.separated(
                  itemCount: _records.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 72),
                  itemBuilder: (_, i) => _MessageTile(record: _records[i]),
                ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;
  const _FilterBar({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          return FilterChip(
            label: Text(_filters[i].label),
            selected: selected == i,
            onSelected: (_) => onSelect(i),
            showCheckmark: false,
          );
        },
      ),
    );
  }
}

class _MessageTile extends StatelessWidget {
  final SmsRecord record;
  const _MessageTile({required this.record});

  void _open(BuildContext context) => showMessageDetail(context, record);

  static final _fmt = DateFormat('MMM d, h:mm a');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inbound = record.direction == 'inbound';
    final ts = DateTime.fromMillisecondsSinceEpoch(record.createdAt);

    final statusColor = switch (record.status) {
      'delivered' => Colors.green,
      'sent' => Colors.blue,
      'received' => cs.primary,
      'failed' => cs.error,
      _ => cs.outline,
    };

    return ListTile(
      onTap: () => _open(context),
      leading: CircleAvatar(
        backgroundColor:
            inbound ? cs.secondaryContainer : cs.primaryContainer,
        child: Icon(
          inbound ? Icons.arrow_downward : Icons.arrow_upward,
          size: 20,
          color: inbound ? cs.onSecondaryContainer : cs.onPrimaryContainer,
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              record.address,
              style: const TextStyle(fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              record.status,
              style: TextStyle(
                fontSize: 11,
                color: statusColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(record.body, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            _fmt.format(ts),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.outline,
                ),
          ),
        ],
      ),
      isThreeLine: true,
    );
  }
}
