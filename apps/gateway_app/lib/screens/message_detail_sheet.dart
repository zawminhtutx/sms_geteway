import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../db_service.dart';

void showMessageDetail(BuildContext context, SmsRecord record) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _MessageDetailSheet(record: record),
  );
}

class _MessageDetailSheet extends StatelessWidget {
  final SmsRecord record;
  const _MessageDetailSheet({required this.record});

  static final _fmt = DateFormat('MMM d, yyyy  h:mm:ss a');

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

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Column(
        children: [
          // drag handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: cs.onSurfaceVariant.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // header row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      inbound ? cs.secondaryContainer : cs.primaryContainer,
                  child: Icon(
                    inbound ? Icons.arrow_downward : Icons.arrow_upward,
                    size: 20,
                    color: inbound
                        ? cs.onSecondaryContainer
                        : cs.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.address,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        inbound ? 'Received' : 'Sent',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    record.status,
                    style: TextStyle(
                      fontSize: 12,
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // scrollable body
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              children: [
                // message body card
                Card(
                  color: cs.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Message',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: cs.primary),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.copy, size: 18),
                              tooltip: 'Copy',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                Clipboard.setData(
                                    ClipboardData(text: record.body));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Copied to clipboard'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          record.body,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // metadata
                _MetaRow(
                  icon: Icons.access_time,
                  label: 'Time',
                  value: _fmt.format(ts),
                ),
                if (record.subscriptionId != null &&
                    record.subscriptionId! >= 0)
                  _MetaRow(
                    icon: Icons.sim_card_outlined,
                    label: 'SIM',
                    value: 'Subscription ${record.subscriptionId}',
                  ),
                if (record.partCount != null && record.partCount! > 1)
                  _MetaRow(
                    icon: Icons.splitscreen,
                    label: 'Parts',
                    value: '${record.partCount} parts',
                  ),
                if (record.errorName != null)
                  _MetaRow(
                    icon: Icons.error_outline,
                    label: 'Error',
                    value: record.errorName!,
                    valueColor: cs.error,
                  ),
                _MetaRow(
                  icon: Icons.tag,
                  label: 'ID',
                  value: record.id,
                  mono: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final bool mono;

  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 8),
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: valueColor ?? cs.onSurface,
                    fontFamily: mono ? 'monospace' : null,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
