import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:http/http.dart' as http;
import 'package:network_info_plus/network_info_plus.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:permission_handler/permission_handler.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:sms_gateway_protocol/sms_gateway_protocol.dart';
import 'package:uuid/uuid.dart';

import 'ai_reply_service.dart';
import 'db_service.dart';
import 'platform/sms_api.g.dart' as p;
import 'settings_service.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_GatewayTaskHandler());
}

class _GatewayTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}

class GatewayService extends ChangeNotifier implements p.SmsFlutterApi {
  final p.SmsHostApi _smsApi = p.SmsHostApi();
  final DbService _db = DbService();
  final SettingsService _settings;
  final _uuid = const Uuid();
  final _netInfo = NetworkInfo();
  final _webhookClient = http.Client();

  HttpServer? _httpServer;
  nsd.Registration? _nsdReg;

  bool _hasSmsPermissions = false;
  bool _serverRunning = false;
  String? _ip;
  List<SimInfoDto> _sims = [];
  String _deviceName = '';

  final List<InboundSmsDto> _inboundQueue = [];

  GatewayService({required SettingsService settings}) : _settings = settings;

  bool get hasSmsPermissions => _hasSmsPermissions;
  bool get serverRunning => _serverRunning;
  String? get ip => _ip;
  int get port => _settings.port;
  List<SimInfoDto> get sims => List.unmodifiable(_sims);
  String get deviceName => _deviceName;

  Future<void> init() async {
    await _db.init();
    p.SmsFlutterApi.setUp(this);
    await _checkPermissions();
    if (_hasSmsPermissions) {
      await _loadDeviceInfo();
      await _drainEvents();
      await startServer();
    }
  }

  Future<void> _checkPermissions() async {
    _hasSmsPermissions = await _smsApi.hasSmsPermissions();
    notifyListeners();
  }

  Future<void> requestPermissions() async {
    await [Permission.notification].request();

    final statuses = await [
      Permission.sms,
      Permission.phone,
    ].request();

    _hasSmsPermissions =
        (statuses[Permission.sms] == PermissionStatus.granted) &&
        (statuses[Permission.phone] == PermissionStatus.granted ||
         statuses[Permission.phone] == PermissionStatus.limited);

    // Notify immediately so UI navigates to HomeScreen.
    notifyListeners();

    if (_hasSmsPermissions) {
      try {
        await _loadDeviceInfo();
        await _drainEvents();
        await startServer();
      } catch (e) {
        debugPrint('Post-permission init error: $e');
      }
      notifyListeners();
    }
  }

  Future<void> _loadDeviceInfo() async {
    _deviceName = await _smsApi.deviceName();
    final raw = await _smsApi.listSims();
    _sims = raw
        .map((s) => SimInfoDto(
              subscriptionId: s.subscriptionId,
              slotIndex: s.slotIndex,
              carrierName: s.carrierName,
              displayName: s.displayName,
              phoneNumber: s.phoneNumber,
            ))
        .toList();
    _ip = await _netInfo.getWifiIP();
    notifyListeners();
  }

  @override
  void onEventsAvailable() {
    _drainEvents();
  }

  Future<void> _drainEvents() async {
    try {
      final parts = await _smsApi.drainPartResults();
      for (final part in parts) {
        await _db.updatePartResult(
          messageId: part.messageId,
          partIndex: part.partIndex,
          kind: part.kind,
          resultCode: part.resultCode,
          errorName: part.errorName,
        );
      }

      final inbound = await _smsApi.drainInboundSms();
      for (final sms in inbound) {
        final dto = InboundSmsDto(
          from: sms.fromAddress,
          body: sms.body,
          timestampMs: sms.timestampMs,
          subscriptionId: sms.subscriptionId,
        );
        _inboundQueue.add(dto);
        await _db.insertInbound(
          id: _uuid.v4(),
          from: sms.fromAddress,
          body: sms.body,
          timestampMs: sms.timestampMs,
          subscriptionId: sms.subscriptionId,
        );
        _sendWebhook(dto);
        _sendAiReply(sms.fromAddress, sms.body,
            subscriptionId: sms.subscriptionId);
      }

      if (inbound.isNotEmpty || parts.isNotEmpty) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[GatewayService] drainEvents error: $e');
    }
  }

  void _sendAiReply(String from, String body, {required int subscriptionId}) {
    if (!_settings.aiAutoReplyEnabled) return;
    if (_settings.geminiApiKey.isEmpty) return;

    final ai = AiReplyService(
      provider: _settings.aiProvider,
      apiKey: _settings.geminiApiKey,
      model: _settings.aiModel,
      systemPrompt: _settings.aiSystemPrompt,
    );

    ai.reply(fromNumber: from, message: body).then((reply) async {
      if (reply == null || reply.isEmpty) return;
      final messageId = _uuid.v4();
      await _db.insertOutbound(
        id: messageId,
        address: from,
        body: reply,
        subscriptionId: subscriptionId >= 0 ? subscriptionId : null,
        partCount: 1,
      );
      await _smsApi.sendSms(p.SendSmsRequest(
        messageId: messageId,
        address: from,
        body: reply,
        subscriptionId: subscriptionId >= 0 ? subscriptionId : null,
      ));
      notifyListeners();
    }).catchError((Object e) {
      debugPrint('[GatewayService] AI reply failed: $e');
    });
  }

  void _sendWebhook(InboundSmsDto dto) {
    final url = _settings.webhookUrl;
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;

    _webhookClient
        .post(
      uri,
      headers: {'content-type': 'application/json'},
      body: jsonEncode(dto.toJson()),
    )
        .then((_) {})
        .catchError((Object e) {
      debugPrint('[GatewayService] webhook POST failed: $e');
    });
  }

  Future<void> startServer() async {
    if (_serverRunning) return;
    try {
      _httpServer = await shelf_io.serve(
        _buildHandler(),
        InternetAddress.anyIPv4,
        _settings.port,
      );
      _httpServer!.autoCompress = true;
      _serverRunning = true;
      _ip = await _netInfo.getWifiIP();
      await _registerMdns();
      await _startForegroundTask();
      notifyListeners();
    } catch (e) {
      debugPrint('[GatewayService] startServer error: $e');
      _serverRunning = false;
      notifyListeners();
    }
  }

  Future<void> stopServer() async {
    await _httpServer?.close(force: true);
    _httpServer = null;
    _serverRunning = false;
    await _unregisterMdns();
    await FlutterForegroundTask.stopService();
    notifyListeners();
  }

  Future<void> restartServer() async {
    await stopServer();
    await startServer();
  }

  Future<void> refreshIp() async {
    _ip = await _netInfo.getWifiIP();
    notifyListeners();
  }

  Future<List<SmsRecord>> queryLog() => _db.queryAll();
  Future<List<SmsRecord>> queryFiltered({String? direction, String? status}) =>
      _db.queryFiltered(direction: direction, status: status);
  Future<List<SmsRecord>> queryInbox() => _db.queryInbox();
  Future<int> countUnreadInbox() => _db.countUnreadInbox();
  Future<void> markAllInboundRead() => _db.markAllInboundRead();

  Future<void> requestIgnoreBatteryOptimizations() =>
      _smsApi.requestIgnoreBatteryOptimizations();

  Future<bool> openAutoStartSettings() => _smsApi.openAutoStartSettings();

  Handler _buildHandler() {
    final router = Router();
    router.get(ApiPaths.health, _handleHealth);
    router.get(ApiPaths.sims, _handleSims);
    router.post(ApiPaths.smsSend, _handleSmsSend);
    router.get(ApiPaths.smsInbound, _handleSmsInbound);
    router.all('/<ignored|.*>', _handle404);

    return const Pipeline()
        .addMiddleware(_corsMiddleware())
        .addMiddleware(_authMiddleware())
        .addHandler(router.call);
  }

  Middleware _corsMiddleware() {
    const headers = {
      'access-control-allow-origin': '*',
      'access-control-allow-methods': 'GET, POST, OPTIONS',
      'access-control-allow-headers': 'content-type, authorization',
    };
    return (handler) => (request) async {
          if (request.method == 'OPTIONS') {
            return Response.ok('', headers: headers);
          }
          final response = await handler(request);
          return response.change(headers: {...headers, ...response.headers});
        };
  }

  Middleware _authMiddleware() {
    return (handler) => (request) async {
          final key = _settings.apiKey;
          if (key.isEmpty) return handler(request);

          // Health check is exempt so SDK can discover without knowing the key
          if (request.url.path == ApiPaths.health.substring(1)) {
            return handler(request);
          }

          final auth = request.headers['authorization'];
          if (auth != 'Bearer $key') {
            return Response(
              401,
              body: jsonEncode({'error': 'Unauthorized'}),
              headers: {
                'content-type': 'application/json',
                'www-authenticate': 'Bearer',
              },
            );
          }
          return handler(request);
        };
  }

  Future<Response> _handleHealth(Request req) async {
    return _jsonOk(HealthResponse(
      status: 'ok',
      device: _deviceName,
      version: '1.0.0',
    ).toJson());
  }

  Future<Response> _handleSims(Request req) async {
    return _jsonOk(SimsResponse(sims: _sims).toJson());
  }

  Future<Response> _handleSmsSend(Request req) async {
    final body = await req.readAsString();
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return _jsonError(400, 'Invalid JSON');
    }

    final SendSmsRequest proto;
    try {
      proto = SendSmsRequest.fromJson(json);
    } catch (e) {
      return _jsonError(400, e.toString());
    }

    final messageId = _uuid.v4();
    try {
      final result = await _smsApi.sendSms(p.SendSmsRequest(
        messageId: messageId,
        address: proto.to,
        body: proto.body,
        subscriptionId: proto.subscriptionId,
      ));

      await _db.insertOutbound(
        id: messageId,
        address: proto.to,
        body: proto.body,
        subscriptionId: proto.subscriptionId,
        partCount: result.partCount,
      );
      notifyListeners();

      return _jsonOk(SendSmsResponse(
        messageId: messageId,
        partCount: result.partCount,
      ).toJson());
    } on PlatformException catch (e) {
      return _jsonError(500, '${e.code}: ${e.message}');
    } catch (e) {
      return _jsonError(500, e.toString());
    }
  }

  Future<Response> _handleSmsInbound(Request req) async {
    final batch = List<InboundSmsDto>.from(_inboundQueue);
    _inboundQueue.clear();
    return _jsonOk(InboundSmsResponse(messages: batch).toJson());
  }

  Response _handle404(Request req) => _jsonError(404, 'Not found');

  Response _jsonOk(Map<String, dynamic> body) => Response.ok(
        jsonEncode(body),
        headers: {'content-type': 'application/json'},
      );

  Response _jsonError(int status, String message) => Response(
        status,
        body: jsonEncode({'error': message}),
        headers: {'content-type': 'application/json'},
      );

  Future<void> _registerMdns() async {
    try {
      _nsdReg = await nsd.register(nsd.Service(
        name: 'SMS Gateway${_deviceName.isNotEmpty ? ' - $_deviceName' : ''}',
        type: ApiPaths.mdnsServiceType,
        port: _settings.port,
      ));
    } catch (e) {
      debugPrint('[GatewayService] mDNS registration failed: $e');
    }
  }

  Future<void> _unregisterMdns() async {
    if (_nsdReg != null) {
      try {
        await nsd.unregister(_nsdReg!);
      } catch (_) {}
      _nsdReg = null;
    }
  }

  Future<void> _startForegroundTask() async {
    await FlutterForegroundTask.startService(
      serviceId: 100,
      notificationTitle: 'SMS Gateway',
      notificationText: 'Running on ${_ip ?? '?'}:${_settings.port}',
      callback: startCallback,
    );
  }

  @override
  void dispose() {
    stopServer();
    _db.close();
    _webhookClient.close();
    super.dispose();
  }
}
