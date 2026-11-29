import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AiReplyException implements Exception {
  final String message;
  const AiReplyException(this.message);
  @override
  String toString() => message;
}

class AiReplyService {
  static const defaultModel = 'gemini-1.5-flash';
  static const _base =
      'https://generativelanguage.googleapis.com/v1beta/models';

  final String apiKey;
  final String model;
  final String systemPrompt;

  const AiReplyService({
    required this.apiKey,
    this.model = defaultModel,
    required this.systemPrompt,
  });

  String get _endpoint => '$_base/$model:generateContent';

  /// Lists models available for this API key.
  static Future<List<String>> listModels(String apiKey) async {
    final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey&pageSize=50');
    try {
      final res =
          await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final msg = j['error']?['message'] as String? ?? 'HTTP ${res.statusCode}';
        throw AiReplyException(msg);
      }
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final models = (j['models'] as List?)
              ?.map((m) => (m['name'] as String?)?.replaceFirst('models/', '') ?? '')
              .where((n) => n.isNotEmpty)
              .toList() ??
          [];
      return models;
    } on AiReplyException {
      rethrow;
    } catch (e) {
      throw AiReplyException('$e');
    }
  }

  /// Returns AI-generated reply text, or throws a descriptive [AiReplyException].
  Future<String?> reply({
    required String fromNumber,
    required String message,
  }) async {
    if (apiKey.isEmpty) throw AiReplyException('API key is empty.');

    final prompt = systemPrompt.isNotEmpty
        ? systemPrompt
        : 'You are a helpful SMS assistant. Reply concisely in the same language as the incoming message.';

    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': prompt},
        ],
      },
      'contents': [
        {
          'parts': [
            {'text': 'SMS from $fromNumber:\n$message'},
          ],
        },
      ],
      'generationConfig': {
        'maxOutputTokens': 160,
        'temperature': 0.7,
      },
    });

    try {
      final res = await http
          .post(
            Uri.parse('$_endpoint?key=$apiKey'),
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 20));

      if (res.statusCode != 200) {
        String detail = 'HTTP ${res.statusCode}';
        try {
          final j = jsonDecode(res.body) as Map<String, dynamic>;
          final msg = j['error']?['message'] as String?;
          if (msg != null) detail += ': $msg';
        } catch (_) {}
        throw AiReplyException(detail);
      }

      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final text = (j['candidates'] as List?)
          ?.firstOrNull
          ?['content']?['parts']
          ?.firstOrNull
          ?['text'] as String?;

      return text?.trim();
    } on AiReplyException {
      rethrow;
    } catch (e) {
      throw AiReplyException('$e');
    }
  }
}
