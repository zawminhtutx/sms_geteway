import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db_service.dart';
import '../gateway_service.dart';
import 'message_detail_sheet.dart';

class InboxScreen extends StatefulWidget {
  final GatewayService service;
  const InboxScreen({super.key, required this.service});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  List<SmsRecord> _records = [];
  bool _loading = true;
  int _unread = 0;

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
    final records = await widget.service.queryInbox();
    final unread = await widget.service.countUnreadInbox();
    if (mounted) {
      setState(() {
        _records = records;
        _unread = unread;
        _loading = false;
      });
    }
  }

  Future<void> _markAllRead() async {
    await widget.service.markAllInboundRead();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('Inbox'),
            if (_unread > 0) ...[
              const SizedBox(width: 8),
              Badge(
                label: Text('$_unread'),
              ),
            ],
          ],
        ),
        actions: [
          if (_unread > 0)
            TextButton.icon(
              icon: const Icon(Icons.done_all),
              label: const Text('Mark all read'),
              onPressed: _markAllRead,
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _loading = true);
              _reload();
            },
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
              ? Center(
                  child: Text(
                    'No received messages.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                )
              : ListView.separated(
                  itemCount: _records.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 72),
                  itemBuilder: (_, i) => _InboxTile(record: _records[i]),
                ),
    );
  }
}

class _InboxTile extends StatelessWidget {
  final SmsRecord record;
  const _InboxTile({required this.record});

  void _open(BuildContext context) => showMessageDetail(context, record);

  static final _fmt = DateFormat('MMM d, h:mm a');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ts = DateTime.fromMillisecondsSinceEpoch(record.createdAt);
    final unread = !record.isRead;

    return ListTile(
      onTap: () => _open(context),
      leading: CircleAvatar(
        backgroundColor:
            unread ? cs.primaryContainer : cs.surfaceContainerHighest,
        child: Icon(
          Icons.arrow_downward,
          size: 20,
          color: unread ? cs.onPrimaryContainer : cs.onSurfaceVariant,
        ),
      ),
      title: Text(
        record.address,
        style: TextStyle(
          fontWeight: unread ? FontWeight.w700 : FontWeight.w400,
        ),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(
            record.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: unread ? FontWeight.w500 : FontWeight.w400,
            ),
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
