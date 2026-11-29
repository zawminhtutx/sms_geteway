import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;

import 'ai_reply_service.dart' show AiProvider, AiProviderLabel;
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sms_gateway_protocol/sms_gateway_protocol.dart';

class SettingsService extends ChangeNotifier {
  static const _fileName = 'gateway_settings.json';
  static const _channel =
      MethodChannel('com.localsmsgateway.gateway_app/settings');

  String _apiKey = '';
  int _port = ApiPaths.defaultPort;
  String _webhookUrl = '';
  bool _autoStartOnBoot = false;
  ThemeMode _themeMode = ThemeMode.system;
  String _geminiApiKey = '';
  bool _aiAutoReplyEnabled = false;
  String _aiSystemPrompt = '';
  String _aiModel = 'gemini-1.5-flash';
  AiProvider _aiProvider = AiProvider.gemini;

  String get apiKey => _apiKey;
  int get port => _port;
  String get webhookUrl => _webhookUrl;
  bool get autoStartOnBoot => _autoStartOnBoot;
  ThemeMode get themeMode => _themeMode;
  String get geminiApiKey => _geminiApiKey;
  bool get aiAutoReplyEnabled => _aiAutoReplyEnabled;
  String get aiSystemPrompt => _aiSystemPrompt;
  String get aiModel => _aiModel;
  AiProvider get aiProvider => _aiProvider;

  Future<void> load() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(join(dir.path, _fileName));
      if (await file.exists()) {
        final j =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        _apiKey = j['apiKey'] as String? ?? '';
        _port = (j['port'] as int?)?.clamp(1024, 65535) ??
            ApiPaths.defaultPort;
        _webhookUrl = j['webhookUrl'] as String? ?? '';
        _autoStartOnBoot = j['autoStartOnBoot'] as bool? ?? false;
        _themeMode = switch (j['themeMode'] as String?) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
        _geminiApiKey = j['geminiApiKey'] as String? ?? '';
        _aiAutoReplyEnabled = j['aiAutoReplyEnabled'] as bool? ?? false;
        _aiSystemPrompt = j['aiSystemPrompt'] as String? ?? '';
        _aiModel = (j['aiModel'] as String?)?.trim().isNotEmpty == true
            ? j['aiModel'] as String
            : 'gemini-1.5-flash';
        _aiProvider = AiProviderLabel.fromString(j['aiProvider'] as String?);
      }
    } catch (e) {
      debugPrint('[SettingsService] load error: $e');
    }
    // Sync auto-start from native SharedPreferences (source of truth for boot)
    try {
      final native =
          await _channel.invokeMethod<bool>('getAutoStartOnBoot');
      if (native != null) _autoStartOnBoot = native;
    } catch (_) {}
  }

  Future<void> update({
    String? apiKey,
    int? port,
    String? webhookUrl,
    bool? autoStartOnBoot,
    ThemeMode? themeMode,
    String? geminiApiKey,
    bool? aiAutoReplyEnabled,
    String? aiSystemPrompt,
    String? aiModel,
    AiProvider? aiProvider,
  }) async {
    bool changed = false;
    if (apiKey != null && apiKey != _apiKey) {
      _apiKey = apiKey;
      changed = true;
    }
    if (port != null && port != _port) {
      _port = port.clamp(1024, 65535);
      changed = true;
    }
    if (webhookUrl != null && webhookUrl != _webhookUrl) {
      _webhookUrl = webhookUrl;
      changed = true;
    }
    if (autoStartOnBoot != null && autoStartOnBoot != _autoStartOnBoot) {
      _autoStartOnBoot = autoStartOnBoot;
      await _setNativeAutoStart(autoStartOnBoot);
      changed = true;
    }
    if (themeMode != null && themeMode != _themeMode) {
      _themeMode = themeMode;
      changed = true;
    }
    if (geminiApiKey != null && geminiApiKey != _geminiApiKey) {
      _geminiApiKey = geminiApiKey;
      changed = true;
    }
    if (aiAutoReplyEnabled != null && aiAutoReplyEnabled != _aiAutoReplyEnabled) {
      _aiAutoReplyEnabled = aiAutoReplyEnabled;
      changed = true;
    }
    if (aiSystemPrompt != null && aiSystemPrompt != _aiSystemPrompt) {
      _aiSystemPrompt = aiSystemPrompt;
      changed = true;
    }
    if (aiModel != null && aiModel.isNotEmpty && aiModel != _aiModel) {
      _aiModel = aiModel;
      changed = true;
    }
    if (aiProvider != null && aiProvider != _aiProvider) {
      _aiProvider = aiProvider;
      changed = true;
    }
    if (changed) {
      await _persist();
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(join(dir.path, _fileName));
      await file.writeAsString(jsonEncode({
        'apiKey': _apiKey,
        'port': _port,
        'webhookUrl': _webhookUrl,
        'autoStartOnBoot': _autoStartOnBoot,
        'themeMode': switch (_themeMode) {
          ThemeMode.light => 'light',
          ThemeMode.dark => 'dark',
          _ => 'system',
        },
        'geminiApiKey': _geminiApiKey,
        'aiAutoReplyEnabled': _aiAutoReplyEnabled,
        'aiSystemPrompt': _aiSystemPrompt,
        'aiModel': _aiModel,
        'aiProvider': _aiProvider.value,
      }));
    } catch (e) {
      debugPrint('[SettingsService] persist error: $e');
    }
  }

  Future<void> _setNativeAutoStart(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setAutoStartOnBoot', enabled);
    } catch (e) {
      debugPrint('[SettingsService] setAutoStartOnBoot error: $e');
    }
  }
}
