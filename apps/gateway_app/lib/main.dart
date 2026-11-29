import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'gateway_service.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';
import 'settings_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'sms_gateway_channel',
      channelName: 'SMS Gateway',
      channelDescription:
          'Keeps the SMS gateway running in the background.',
      onlyAlertOnce: true,
      playSound: false,
      enableVibration: false,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.nothing(),
      autoRunOnBoot: true,
      autoRunOnMyPackageReplaced: true,
      allowWakeLock: true,
    ),
  );

  Object? initError;
  SettingsService? settings;
  GatewayService? service;

  try {
    settings = SettingsService();
    await settings.load();
    service = GatewayService(settings: settings);
    await service.init();
  } catch (e) {
    initError = e;
  }

  if (initError != null || settings == null || service == null) {
    runApp(_ErrorApp(error: '$initError'));
    return;
  }

  runApp(_GatewayApp(service: service, settings: settings));
}

class _ErrorApp extends StatelessWidget {
  final String error;
  const _ErrorApp({required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF1a1a2e),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.redAccent, size: 56),
                const SizedBox(height: 16),
                const Text(
                  'Failed to start',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    error,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontFamily: 'monospace',
                        fontSize: 12),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Try uninstalling and reinstalling the app.',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GatewayApp extends StatelessWidget {
  final GatewayService service;
  final SettingsService settings;
  const _GatewayApp({required this.service, required this.settings});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        title: 'SMS Gateway',
        debugShowCheckedModeBanner: false,
        themeMode: settings.themeMode,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.indigo,
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        home: ListenableBuilder(
          listenable: service,
          builder: (context, _) {
            if (!service.hasSmsPermissions) {
              return SetupScreen(service: service);
            }
            return HomeScreen(service: service, settings: settings);
          },
        ),
      ),
    );
  }
}
