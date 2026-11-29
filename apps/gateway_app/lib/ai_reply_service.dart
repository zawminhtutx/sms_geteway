import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AiReplyService {
  static const _model = 'gemini-2.0-flash';
  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent';

  final String apiKey;
  final String systemPrompt;

  const AiReplyService({
    required this.apiKey,
    required this.systemPrompt,
  });

  /// Returns AI-generated reply text, or null on failure.
  Future<String?> reply({
    required String fromNumber,
    required String message,
  }) async {
    if (apiKey.isEmpty) return null;

    final prompt = systemPrompt.isNotEmpty
        ? systemPrompt
        : 'You are a helpful SMS assistant. Reply concisely in the same language as the incoming message.';

    final body = jsonEncode({
      'system_instruction': {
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
        debugPrint('[AiReplyService] HTTP ${res.statusCode}: ${res.body}');
        return null;
      }

      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final text = (j['candidates'] as List?)
          ?.firstOrNull
          ?['content']?['parts']
          ?.firstOrNull
          ?['text'] as String?;

      return text?.trim();
    } catch (e) {
      debugPrint('[AiReplyService] error: $e');
      return null;
    }
  }
}
