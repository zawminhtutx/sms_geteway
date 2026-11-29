import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db_service.dart';
import '../gateway_service.dart';

class LogScreen extends StatefulWidget {
  final GatewayService service;
  const LogScreen({super.key, required this.service});

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  List<SmsRecord> _records = [];
  bool _loading = true;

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
    final records = await widget.service.queryLog();
    if (mounted) {
      setState(() {
        _records = records;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Message Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
              ? Center(
                  child: Text(
                    'No messages yet.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                )
              : ListView.separated(
                  itemCount: _records.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 72),
                  itemBuilder: (context, i) =>
                      _MessageTile(record: _records[i]),
                ),
    );
  }
}

class _MessageTile extends StatelessWidget {
  final SmsRecord record;
  const _MessageTile({required this.record});

  static final _fmt = DateFormat('MMM d, HH:mm');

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
      leading: CircleAvatar(
        backgroundColor: inbound
            ? cs.secondaryContainer
            : cs.primaryContainer,
        child: Icon(
          inbound ? Icons.call_received : Icons.call_made,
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
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
          Text(
            record.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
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
