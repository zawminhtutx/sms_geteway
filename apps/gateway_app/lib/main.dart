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

  final settings = SettingsService();
  await settings.load();

  final service = GatewayService(settings: settings);
  await service.init();

  runApp(_GatewayApp(service: service, settings: settings));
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
