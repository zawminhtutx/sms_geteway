import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

typedef _PermDef = ({
  Permission permission,
  String label,
  String description,
  bool required,
});

const _permissions = <_PermDef>[
  (
    permission: Permission.sms,
    label: 'SMS',
    description: 'Send and receive SMS messages via the HTTP API.',
    required: true,
  ),
  (
    permission: Permission.phone,
    label: 'Phone State',
    description: 'Read SIM / subscription info to route multi-SIM sends.',
    required: true,
  ),
  (
    permission: Permission.notification,
    label: 'Notifications',
    description: 'Show a persistent notification while the gateway is running.',
    required: false,
  ),
];

class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen>
    with WidgetsBindingObserver {
  Map<Permission, PermissionStatus> _statuses = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final statuses = <Permission, PermissionStatus>{};
    for (final p in _permissions) {
      statuses[p.permission] = await p.permission.status;
    }
    if (mounted) {
      setState(() {
        _statuses = statuses;
        _loading = false;
      });
    }
  }

  Future<void> _request(_PermDef def) async {
    final status = _statuses[def.permission];
    if (status == PermissionStatus.permanentlyDenied) {
      await openAppSettings();
      return;
    }
    final result = await def.permission.request();
    if (mounted) {
      setState(() => _statuses[def.permission] = result);
    }
  }

  Future<void> _requestAll() async {
    final toRequest = _permissions
        .where((p) {
          final s = _statuses[p.permission];
          return s != PermissionStatus.granted;
        })
        .map((p) => p.permission)
        .toList();
    if (toRequest.isEmpty) return;
    final results = await toRequest.request();
    if (mounted) {
      setState(() => _statuses.addAll(results));
    }
  }

  int get _grantedCount =>
      _statuses.values.where((s) => s == PermissionStatus.granted).length;

  bool get _allGranted => _grantedCount == _permissions.length;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Permissions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SummaryCard(
                  grantedCount: _grantedCount,
                  total: _permissions.length,
                  allGranted: _allGranted,
                  onGrantAll: _requestAll,
                ),
                const SizedBox(height: 16),
                ...List.generate(_permissions.length, (i) {
                  final def = _permissions[i];
                  final status =
                      _statuses[def.permission] ?? PermissionStatus.denied;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _PermissionCard(
                      def: def,
                      status: status,
                      onRequest: () => _request(def),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Card(
                  color: cs.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline,
                            size: 20, color: cs.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'To send SMS without a confirmation dialog, '
                            'set this app as the Default SMS App in '
                            'your phone\'s Settings → Apps → Default Apps.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final int grantedCount;
  final int total;
  final bool allGranted;
  final VoidCallback onGrantAll;

  const _SummaryCard({
    required this.grantedCount,
    required this.total,
    required this.allGranted,
    required this.onGrantAll,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = allGranted ? Colors.green : cs.error;

    return Card(
      color: color.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              allGranted ? Icons.check_circle : Icons.warning_amber_rounded,
              color: color,
              size: 32,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    allGranted
                        ? 'All permissions granted'
                        : '$grantedCount / $total permissions granted',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (!allGranted)
                    Text(
                      'Some features may not work correctly.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                ],
              ),
            ),
            if (!allGranted)
              FilledButton(
                onPressed: onGrantAll,
                child: const Text('Grant All'),
              ),
          ],
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final _PermDef def;
  final PermissionStatus status;
  final VoidCallback onRequest;

  const _PermissionCard({
    required this.def,
    required this.status,
    required this.onRequest,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final granted = status == PermissionStatus.granted;
    final permanent = status == PermissionStatus.permanentlyDenied;

    final statusColor = switch (status) {
      PermissionStatus.granted => Colors.green,
      PermissionStatus.permanentlyDenied => cs.error,
      _ => cs.tertiary,
    };

    final statusLabel = switch (status) {
      PermissionStatus.granted => 'Granted',
      PermissionStatus.denied => 'Denied',
      PermissionStatus.permanentlyDenied => 'Blocked',
      PermissionStatus.restricted => 'Restricted',
      _ => 'Unknown',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              granted ? Icons.check_circle_outline : Icons.radio_button_unchecked,
              color: statusColor,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        def.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (def.required) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: cs.error.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Required',
                            style: TextStyle(
                                fontSize: 10,
                                color: cs.error,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    def.description,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (!granted)
              OutlinedButton(
                onPressed: onRequest,
                style: OutlinedButton.styleFrom(
                  foregroundColor: permanent ? cs.error : null,
                  side: permanent
                      ? BorderSide(color: cs.error.withValues(alpha: 0.5))
                      : null,
                ),
                child: Text(permanent ? 'Open Settings' : 'Grant'),
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
