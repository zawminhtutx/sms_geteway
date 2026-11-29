import 'package:flutter/material.dart';

import '../gateway_service.dart';

class SetupScreen extends StatefulWidget {
  final GatewayService service;
  const SetupScreen({super.key, required this.service});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  bool _requesting = false;

  Future<void> _grant() async {
    setState(() => _requesting = true);
    await widget.service.requestPermissions();
    if (mounted) setState(() => _requesting = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 32),
              Icon(Icons.sms_outlined, size: 56, color: cs.primary),
              const SizedBox(height: 20),
              Text('SMS Gateway Setup', style: tt.headlineMedium),
              const SizedBox(height: 12),
              Text(
                'This app turns your Android phone into a local Wi-Fi SMS gateway. '
                'Computers and other devices on the same Wi-Fi network can send '
                'and receive SMS through this device via a simple HTTP API.',
                style: tt.bodyMedium,
              ),
              const SizedBox(height: 32),
              _PermissionRow(
                icon: Icons.sms,
                title: 'SMS',
                description: 'Send and receive text messages.',
              ),
              const SizedBox(height: 16),
              _PermissionRow(
                icon: Icons.sim_card,
                title: 'Phone State',
                description: 'Identify SIM cards for multi-SIM routing.',
              ),
              const SizedBox(height: 16),
              _PermissionRow(
                icon: Icons.notifications_outlined,
                title: 'Notifications',
                description: 'Show a persistent notification while running.',
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _requesting ? null : _grant,
                icon: _requesting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(_requesting
                    ? 'Requesting…'
                    : 'Grant Permissions & Start'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: cs.onPrimaryContainer, size: 22),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(description,
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
