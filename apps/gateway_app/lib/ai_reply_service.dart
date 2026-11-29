import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AiReplyException implements Exception {
  final String message;
  const AiReplyException(this.message);
  @override
  String toString() => message;
}

enum AiProvider { gemini, groq }

extension AiProviderLabel on AiProvider {
  String get label => switch (this) {
        AiProvider.gemini => 'Google Gemini',
        AiProvider.groq => 'Groq (Llama)',
      };

  static AiProvider fromString(String? s) => switch (s) {
        'groq' => AiProvider.groq,
        _ => AiProvider.gemini,
      };

  String get value => name; // 'gemini' or 'groq'
}

class AiReplyService {
  // ── Gemini defaults ──────────────────────────────────────────────────
  static const geminiDefaultModel = 'gemini-1.5-flash';
  static const _geminiBase =
      'https://generativelanguage.googleapis.com/v1beta/models';

  // ── Groq defaults ────────────────────────────────────────────────────
  static const groqDefaultModel = 'llama-3.1-8b-instant';
  static const _groqEndpoint =
      'https://api.groq.com/openai/v1/chat/completions';

  static const groqModels = [
    'llama-3.1-8b-instant',
    'llama-3.3-70b-versatile',
    'llama3-8b-8192',
    'mixtral-8x7b-32768',
    'gemma2-9b-it',
  ];

  final AiProvider provider;
  final String apiKey;
  final String model;
  final String systemPrompt;

  const AiReplyService({
    required this.provider,
    required this.apiKey,
    required this.model,
    required this.systemPrompt,
  });

  // ── Public API ───────────────────────────────────────────────────────

  Future<String?> reply({
    required String fromNumber,
    required String message,
  }) async {
    if (apiKey.isEmpty) throw AiReplyException('API key is empty.');
    return switch (provider) {
      AiProvider.gemini => _geminiReply(fromNumber, message),
      AiProvider.groq => _groqReply(fromNumber, message),
    };
  }

  /// Lists models available for the given Gemini API key.
  static Future<List<String>> listGeminiModels(String apiKey) async {
    final uri = Uri.parse(
        '$_geminiBase?key=$apiKey&pageSize=50');
    try {
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        final msg = _extractError(res.body) ?? 'HTTP ${res.statusCode}';
        throw AiReplyException(msg);
      }
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      return (j['models'] as List?)
              ?.map((m) =>
                  (m['name'] as String?)?.replaceFirst('models/', '') ?? '')
              .where((n) => n.isNotEmpty)
              .toList() ??
          [];
    } on AiReplyException {
      rethrow;
    } catch (e) {
      throw AiReplyException('$e');
    }
  }

  // ── Gemini ───────────────────────────────────────────────────────────

  Future<String?> _geminiReply(String fromNumber, String message) async {
    final prompt = _defaultPrompt;
    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': prompt}
        ],
      },
      'contents': [
        {
          'parts': [
            {'text': 'SMS from $fromNumber:\n$message'}
          ],
        }
      ],
      'generationConfig': {
        'maxOutputTokens': 160,
        'temperature': 0.7,
      },
    });

    final effectiveModel =
        model.isNotEmpty ? model : geminiDefaultModel;

    try {
      final res = await http
          .post(
            Uri.parse('$_geminiBase/$effectiveModel:generateContent?key=$apiKey'),
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 20));

      _checkStatus(res);

      final j = jsonDecode(res.body) as Map<String, dynamic>;
      return (j['candidates'] as List?)
          ?.firstOrNull
          ?['content']?['parts']
          ?.firstOrNull
          ?['text'] as String?;
    } on AiReplyException {
      rethrow;
    } catch (e) {
      throw AiReplyException('$e');
    }
  }

  // ── Groq (OpenAI-compatible) ─────────────────────────────────────────

  Future<String?> _groqReply(String fromNumber, String message) async {
    final effectiveModel =
        model.isNotEmpty ? model : groqDefaultModel;

    final body = jsonEncode({
      'model': effectiveModel,
      'messages': [
        {'role': 'system', 'content': _defaultPrompt},
        {
          'role': 'user',
          'content': 'SMS from $fromNumber:\n$message',
        },
      ],
      'max_tokens': 160,
      'temperature': 0.7,
    });

    try {
      final res = await http
          .post(
            Uri.parse(_groqEndpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 20));

      _checkStatus(res);

      final j = jsonDecode(res.body) as Map<String, dynamic>;
      return (j['choices'] as List?)
          ?.firstOrNull
          ?['message']?['content'] as String?;
    } on AiReplyException {
      rethrow;
    } catch (e) {
      throw AiReplyException('$e');
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────

  String get _defaultPrompt => systemPrompt.isNotEmpty
      ? systemPrompt
      : 'You are a helpful SMS assistant. Reply concisely in the same language as the incoming message.';

  static void _checkStatus(http.Response res) {
    if (res.statusCode == 200) return;
    final msg = _extractError(res.body) ?? 'HTTP ${res.statusCode}';
    throw AiReplyException(msg);
  }

  static String? _extractError(String body) {
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      return (j['error']?['message'] as String?) ??
          (j['error'] as String?);
    } catch (_) {
      return null;
    }
  }
}
