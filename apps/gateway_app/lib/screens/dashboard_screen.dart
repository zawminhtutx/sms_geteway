import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sms_gateway_protocol/sms_gateway_protocol.dart';

import '../gateway_service.dart';
import '../settings_service.dart';

class DashboardScreen extends StatelessWidget {
  final GatewayService service;
  final SettingsService settings;
  const DashboardScreen({
    super.key,
    required this.service,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SMS Gateway'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: service.refreshIp,
            tooltip: 'Refresh IP',
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StatusCard(service: service),
            const SizedBox(height: 16),
            _AiReplyCard(settings: settings),
            const SizedBox(height: 16),
            if (service.serverRunning && service.ip != null) ...[
              _QrCard(service: service),
              const SizedBox(height: 16),
            ],
            _SimsCard(sims: service.sims),
            const SizedBox(height: 16),
            _ActionsCard(service: service),
          ],
        ),
      ),
    );
  }
}

class _AiReplyCard extends StatelessWidget {
  final SettingsService settings;
  const _AiReplyCard({required this.settings});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = settings.aiAutoReplyEnabled;
    final hasKey = settings.geminiApiKey.isNotEmpty;

    return Card(
      color: enabled && hasKey
          ? Colors.green.withValues(alpha: 0.08)
          : null,
      child: SwitchListTile(
        secondary: CircleAvatar(
          backgroundColor: enabled && hasKey
              ? Colors.green.withValues(alpha: 0.15)
              : cs.surfaceContainerHighest,
          child: Icon(
            Icons.smart_toy_outlined,
            color: enabled && hasKey ? Colors.green : cs.onSurfaceVariant,
          ),
        ),
        title: const Text(
          'AI Auto-Reply',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          !hasKey
              ? 'Set Gemini API Key in Settings first'
              : enabled
                  ? 'Gemini replies to every incoming SMS'
                  : 'Tap to enable auto-reply',
          style: TextStyle(
            color: !hasKey ? cs.error : null,
            fontSize: 12,
          ),
        ),
        value: enabled,
        onChanged: hasKey
            ? (v) => settings.update(aiAutoReplyEnabled: v)
            : null,
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final GatewayService service;
  const _StatusCard({required this.service});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final running = service.serverRunning;
    final ip = service.ip ?? '—';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  running ? Icons.wifi : Icons.wifi_off,
                  color: running ? Colors.green : cs.error,
                ),
                const SizedBox(width: 8),
                Text(
                  running ? 'Gateway Running' : 'Gateway Stopped',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                Switch(
                  value: running,
                  onChanged: (v) =>
                      v ? service.startServer() : service.stopServer(),
                ),
              ],
            ),
            if (running) ...[
              const Divider(height: 24),
              _InfoRow(label: 'IP', value: ip),
              const SizedBox(height: 6),
              _InfoRow(label: 'Port', value: '${service.port}'),
              const SizedBox(height: 6),
              _InfoRow(label: 'URL', value: 'http://$ip:${service.port}'),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy URL'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(
                        text: 'http://$ip:${service.port}'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('URL copied to clipboard')),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QrCard extends StatelessWidget {
  final GatewayService service;
  const _QrCard({required this.service});

  @override
  Widget build(BuildContext context) {
    final url = 'http://${service.ip}:${service.port}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Connect via QR',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Scan from the SDK or a browser to connect.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(8),
                child: QrImageView(
                  data: url,
                  version: QrVersions.auto,
                  size: 180,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                url,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SimsCard extends StatelessWidget {
  final List<SimInfoDto> sims;
  const _SimsCard({required this.sims});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SIM Cards',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (sims.isEmpty)
              Text(
                'No SIM cards detected.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.outline),
              )
            else
              for (int i = 0; i < sims.length; i++) ...[
                _SimRow(sim: sims[i]),
                if (i < sims.length - 1) const Divider(height: 20),
              ],
          ],
        ),
      ),
    );
  }
}

class _SimRow extends StatelessWidget {
  final SimInfoDto sim;
  const _SimRow({required this.sim});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final label = sim.displayName ??
        sim.carrierName ??
        'SIM ${sim.slotIndex + 1}';
    return Row(
      children: [
        Icon(Icons.sim_card, color: cs.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              if (sim.phoneNumber != null)
                Text(sim.phoneNumber!,
                    style: Theme.of(context).textTheme.bodySmall),
              Text(
                'Slot ${sim.slotIndex} · Sub ID ${sim.subscriptionId}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionsCard extends StatelessWidget {
  final GatewayService service;
  const _ActionsCard({required this.service});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Power Management',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.battery_saver_outlined),
              title: const Text('Battery Optimization'),
              subtitle: const Text(
                  'Exempt this app to prevent Android from killing the gateway.'),
              trailing: OutlinedButton(
                onPressed: () =>
                    service.requestIgnoreBatteryOptimizations(),
                child: const Text('Exempt'),
              ),
            ),
            const Divider(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.power_settings_new_outlined),
              title: const Text('Auto-Start on Boot'),
              subtitle: const Text(
                  'Allow this app to start automatically after reboot (OEM setting).'),
              trailing: OutlinedButton(
                onPressed: () => service.openAutoStartSettings(),
                child: const Text('Configure'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 40,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SelectableText(
            value,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
