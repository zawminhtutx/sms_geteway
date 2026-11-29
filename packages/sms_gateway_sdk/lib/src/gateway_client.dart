import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sms_gateway_protocol/sms_gateway_protocol.dart';

class GatewayException implements Exception {
  final int statusCode;
  final String body;

  const GatewayException(this.statusCode, this.body);

  @override
  String toString() => 'GatewayException($statusCode): $body';
}

class GatewayClient {
  final String host;
  final int port;
  final String? apiKey;
  final http.Client _http;

  GatewayClient({
    required this.host,
    this.port = ApiPaths.defaultPort,
    this.apiKey,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  void dispose() => _http.close();

  Uri _uri(String path) =>
      Uri(scheme: 'http', host: host, port: port, path: path);

  Map<String, String> get _headers => {
        'content-type': 'application/json',
        'accept': 'application/json',
        if (apiKey != null && apiKey!.isNotEmpty)
          'authorization': 'Bearer $apiKey',
      };

  void _check(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw GatewayException(res.statusCode, res.body);
    }
  }

  Future<HealthResponse> health() async {
    final res = await _http.get(_uri(ApiPaths.health), headers: _headers);
    _check(res);
    return HealthResponse.fromJson(
        jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<SimInfoDto>> listSims() async {
    final res = await _http.get(_uri(ApiPaths.sims), headers: _headers);
    _check(res);
    return SimsResponse.fromJson(
            jsonDecode(res.body) as Map<String, dynamic>)
        .sims;
  }

  Future<SendSmsResponse> sendSms(SendSmsRequest request) async {
    final res = await _http.post(
      _uri(ApiPaths.smsSend),
      headers: _headers,
      body: jsonEncode(request.toJson()),
    );
    _check(res);
    return SendSmsResponse.fromJson(
        jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<InboundSmsDto>> drainInbound() async {
    final res = await _http.get(_uri(ApiPaths.smsInbound), headers: _headers);
    _check(res);
    return InboundSmsResponse.fromJson(
            jsonDecode(res.body) as Map<String, dynamic>)
        .messages;
  }
}
