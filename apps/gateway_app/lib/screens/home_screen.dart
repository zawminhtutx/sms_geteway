import 'package:flutter/material.dart';

import '../gateway_service.dart';
import '../settings_service.dart';
import 'activity_screen.dart';
import 'dashboard_screen.dart';
import 'inbox_screen.dart';
import 'permission_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final GatewayService service;
  final SettingsService settings;
  const HomeScreen({
    super.key,
    required this.service,
    required this.settings,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  int _inboxUnread = 0;

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_onServiceChange);
    _refreshUnread();
  }

  @override
  void dispose() {
    widget.service.removeListener(_onServiceChange);
    super.dispose();
  }

  void _onServiceChange() => _refreshUnread();

  Future<void> _refreshUnread() async {
    final n = await widget.service.countUnreadInbox();
    if (mounted) setState(() => _inboxUnread = n);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          DashboardScreen(service: widget.service, settings: widget.settings),
          ActivityScreen(service: widget.service),
          InboxScreen(service: widget.service),
          const PermissionScreen(),
          SettingsScreen(
            settings: widget.settings,
            gateway: widget.service,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 2) _refreshUnread();
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          const NavigationDestination(
            icon: Icon(Icons.swap_vert_outlined),
            selectedIcon: Icon(Icons.swap_vert),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _inboxUnread > 0,
              label: Text('$_inboxUnread'),
              child: const Icon(Icons.inbox_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: _inboxUnread > 0,
              label: Text('$_inboxUnread'),
              child: const Icon(Icons.inbox),
            ),
            label: 'Inbox',
          ),
          const NavigationDestination(
            icon: Icon(Icons.security_outlined),
            selectedIcon: Icon(Icons.security),
            label: 'Permissions',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
