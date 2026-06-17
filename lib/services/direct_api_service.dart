import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/chat_message.dart';

/// 直接 AI API 服务层
///
/// 不经过 SillyTavern 后端，从 APP 直接调用 LLM API。
/// 支持多种 API 类型：
///   - OpenAI 兼容（OpenAI、DeepSeek、Groq、SiliconFlow 等）
///   - Anthropic Claude
class DirectApiService {
  final DirectApiConfig _config;
  final http.Client _client;

  DirectApiService(this._config) : _client = http.Client();

  void dispose() => _client.close();

  // ====================================================================
  // 连接测试
  // ====================================================================

  /// 测试 API 连接是否有效
  Future<bool> testConnection() async {
    try {
      switch (_config.type) {
        case DirectApiType.anthropic:
          return await _testAnthropicConnection();
        default:
          return await _testOpenAiCompatibleConnection();
      }
    } catch (_) {
      return false;
    }
  }

  Future<bool> _testOpenAiCompatibleConnection() async {
    final url = Uri.parse(
        '${_config.baseUrl.replaceAll(RegExp(r'/+$'), '')}/v1/models');
    final response = await _client
        .get(url, headers: _buildOpenAiHeaders())
        .timeout(const Duration(seconds: 10));
    return response.statusCode == 200;
  }

  Future<bool> _testAnthropicConnection() async {
    final url = Uri.parse(
        '${_config.baseUrl.replaceAll(RegExp(r'/+$'), '')}/v1/messages');
    final response = await _client
        .post(
          url,
          headers: _buildAnthropicHeaders(),
          body: jsonEncode({
            'model': _config.model.isNotEmpty
                ? _config.model
                : 'claude-sonnet-4-5',
            'max_tokens': 10,
            'messages': [
              {'role': 'user', 'content': 'hi'}
            ],
          }),
        )
        .timeout(const Duration(seconds: 10));
    return response.statusCode == 200 || response.statusCode == 400;
  }

  // ====================================================================
  // 请求头
  // ====================================================================

  Map<String, String> _buildOpenAiHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${_config.apiKey}',
    };
  }

  Map<String, String> _buildAnthropicHeaders() {
    return {
      'Content-Type': 'application/json',
      'x-api-key': _config.apiKey,
      'anthropic-version': '2023-06-01',
    };
  }

  // ====================================================================
  // 发送消息（非流式）
  // ====================================================================

  /// 发送消息到 LLM API
  Future<String> sendMessage({
    required List<ChatMessage> history,
    required String userMessage,
    String? systemPrompt,
    Map<String, dynamic>? overrideParams,
  }) async {
    switch (_config.type) {
      case DirectApiType.anthropic:
        return _sendAnthropicMessage(
          history: history,
          userMessage: userMessage,
          systemPrompt: systemPrompt,
          overrideParams: overrideParams,
        );
      default:
        return _sendOpenAiCompatibleMessage(
          history: history,
          userMessage: userMessage,
          systemPrompt: systemPrompt,
          overrideParams: overrideParams,
        );
    }
  }

  Future<String> _sendOpenAiCompatibleMessage({
    required List<ChatMessage> history,
    required String userMessage,
    String? systemPrompt,
    Map<String, dynamic>? overrideParams,
  }) async {
    final messages = <Map<String, dynamic>>[];

    // 系统提示词
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      messages.add({'role': 'system', 'content': systemPrompt});
    }

    // 历史消息
    if (history.isNotEmpty) {
      for (final m in history) {
        if (m.role == 'user' || m.role == 'assistant') {
          messages.add(m.toApiJson());
        }
      }
    }

    // 当前用户消息
    messages.add({'role': 'user', 'content': userMessage});

    final baseUrl = _config.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final chatUrl = baseUrl.endsWith('/chat/completions')
        ? baseUrl
        : baseUrl.endsWith('/v1')
            ? '$baseUrl/chat/completions'
            : '$baseUrl/v1/chat/completions';

    final body = <String, dynamic>{
      'model': _config.model.isNotEmpty ? _config.model : _config.defaultModel,
      'messages': messages,
    };

    if (overrideParams != null) {
      body.addAll(overrideParams);
    }

    final response = await _client
        .post(
          Uri.parse(chatUrl),
          headers: _buildOpenAiHeaders(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 60));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final choices = data['choices'] as List?;
      if (choices != null && choices.isNotEmpty) {
        final message = choices[0]['message'] as Map<String, dynamic>?;
        if (message != null && message['content'] != null) {
          return message['content'].toString();
        }
        final text = choices[0]['text'] as String?;
        if (text != null) return text;
      }
      final error = data['error'] as Map<String, dynamic>?;
      if (error != null) {
        throw DirectApiException(
            error['message']?.toString() ?? '未知错误');
      }
      return '（无回复）';
    } else {
      final errBody = response.body;
      String errMsg;
      try {
        final errData = jsonDecode(errBody) as Map<String, dynamic>;
        errMsg = errData['error']?['message']?.toString() ??
            errData['error']?.toString() ??
            errBody;
      } catch (_) {
        errMsg = errBody;
      }
      throw DirectApiException(
          'API 请求失败 (${response.statusCode}): $errMsg');
    }
  }

  Future<String> _sendAnthropicMessage({
    required List<ChatMessage> history,
    required String userMessage,
    String? systemPrompt,
    Map<String, dynamic>? overrideParams,
  }) async {
    final baseUrl = _config.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final apiUrl = baseUrl.endsWith('/messages')
        ? baseUrl
        : '$baseUrl/v1/messages';

    final messages = <Map<String, dynamic>>[];

    if (history.isNotEmpty) {
      for (final m in history) {
        if (m.role == 'user') {
          messages.add({'role': 'user', 'content': m.content});
        } else if (m.role == 'assistant') {
          messages.add({'role': 'assistant', 'content': m.content});
        }
      }
    }

    messages.add({'role': 'user', 'content': userMessage});

    final body = <String, dynamic>{
      'model': _config.model.isNotEmpty ? _config.model : _config.defaultModel,
      'max_tokens': 1024,
      'messages': messages,
    };

    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      body['system'] = systemPrompt;
    }

    if (overrideParams != null) {
      body.addAll(overrideParams);
    }

    final response = await _client
        .post(
          Uri.parse(apiUrl),
          headers: _buildAnthropicHeaders(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 60));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final content = data['content'] as List?;
      if (content != null && content.isNotEmpty) {
        final text = content
            .where((c) => c['type'] == 'text')
            .map((c) => c['text']?.toString() ?? '')
            .join('\n');
        if (text.isNotEmpty) return text;
      }
      if (data['content'] is Map) {
        return data['content']['text']?.toString() ?? '（无回复）';
      }
      return '（无回复）';
    } else {
      final errBody = response.body;
      String errMsg;
      try {
        final errData = jsonDecode(errBody) as Map<String, dynamic>;
        errMsg = errData['error']?['message']?.toString() ?? errBody;
      } catch (_) {
        errMsg = errBody;
      }
      throw DirectApiException(
          'Anthropic 请求失败 (${response.statusCode}): $errMsg');
    }
  }

  // ====================================================================
  // 发送消息（流式）
  // ====================================================================

  /// 流式发送消息（SSE）
  Stream<String> sendMessageStream({
    required List<ChatMessage> history,
    required String userMessage,
    String? systemPrompt,
    Map<String, dynamic>? overrideParams,
  }) async* {
    switch (_config.type) {
      case DirectApiType.anthropic:
        yield* _streamAnthropicMessage(
          history: history,
          userMessage: userMessage,
          systemPrompt: systemPrompt,
          overrideParams: overrideParams,
        );
        break;
      default:
        yield* _streamOpenAiCompatibleMessage(
          history: history,
          userMessage: userMessage,
          systemPrompt: systemPrompt,
          overrideParams: overrideParams,
        );
        break;
    }
  }

  Stream<String> _streamOpenAiCompatibleMessage({
    required List<ChatMessage> history,
    required String userMessage,
    String? systemPrompt,
    Map<String, dynamic>? overrideParams,
  }) async* {
    final messages = <Map<String, dynamic>>[];
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      messages.add({'role': 'system', 'content': systemPrompt});
    }
    if (history.isNotEmpty) {
      for (final m in history) {
        if (m.role == 'user' || m.role == 'assistant') {
          messages.add(m.toApiJson());
        }
      }
    }
    messages.add({'role': 'user', 'content': userMessage});

    final baseUrl = _config.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final chatUrl = baseUrl.endsWith('/chat/completions')
        ? baseUrl
        : baseUrl.endsWith('/v1')
            ? '$baseUrl/chat/completions'
            : '$baseUrl/v1/chat/completions';

    final body = <String, dynamic>{
      'model': _config.model.isNotEmpty ? _config.model : _config.defaultModel,
      'messages': messages,
      'stream': true,
    };
    if (overrideParams != null) body.addAll(overrideParams);

    final request = http.Request('POST', Uri.parse(chatUrl));
    request.headers.addAll(_buildOpenAiHeaders());
    request.body = jsonEncode(body);

    final streamedResponse =
        await _client.send(request).timeout(const Duration(seconds: 60));

    if (streamedResponse.statusCode == 200) {
      await for (final chunk
          in streamedResponse.stream.transform(utf8.decoder)) {
        final lines = chunk.split('\n');
        for (final line in lines) {
          if (line.startsWith('data: ')) {
            final dataStr = line.substring(6).trim();
            if (dataStr == '[DONE]') break;
            try {
              final data = jsonDecode(dataStr) as Map<String, dynamic>;
              final choices = data['choices'] as List?;
              if (choices != null && choices.isNotEmpty) {
                final delta =
                    choices[0]['delta'] as Map<String, dynamic>?;
                if (delta != null && delta['content'] != null) {
                  yield delta['content'].toString();
                }
                final text = choices[0]['text'] as String?;
                if (text != null) yield text;
              }
            } catch (_) {
              // 跳过无法解析的数据块
            }
          }
        }
      }
    } else {
      throw DirectApiException(
          '流式请求失败: ${streamedResponse.statusCode}');
    }
  }

  Stream<String> _streamAnthropicMessage({
    required List<ChatMessage> history,
    required String userMessage,
    String? systemPrompt,
    Map<String, dynamic>? overrideParams,
  }) async* {
    final baseUrl = _config.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final apiUrl = baseUrl.endsWith('/messages')
        ? baseUrl
        : '$baseUrl/v1/messages';

    final messages = <Map<String, dynamic>>[];
    if (history.isNotEmpty) {
      for (final m in history) {
        if (m.role == 'user') {
          messages.add({'role': 'user', 'content': m.content});
        } else if (m.role == 'assistant') {
          messages.add({'role': 'assistant', 'content': m.content});
        }
      }
    }
    messages.add({'role': 'user', 'content': userMessage});

    final body = <String, dynamic>{
      'model':
          _config.model.isNotEmpty ? _config.model : _config.defaultModel,
      'max_tokens': 1024,
      'stream': true,
      'messages': messages,
    };
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      body['system'] = systemPrompt;
    }
    if (overrideParams != null) body.addAll(overrideParams);

    final request = http.Request('POST', Uri.parse(apiUrl));
    request.headers.addAll(_buildAnthropicHeaders());
    request.body = jsonEncode(body);

    final streamedResponse =
        await _client.send(request).timeout(const Duration(seconds: 60));

    if (streamedResponse.statusCode == 200) {
      await for (final chunk
          in streamedResponse.stream.transform(utf8.decoder)) {
        final lines = chunk.split('\n');
        for (final line in lines) {
          if (line.startsWith('data: ')) {
            final dataStr = line.substring(6).trim();
            if (dataStr == '[DONE]') break;
            try {
              final data = jsonDecode(dataStr) as Map<String, dynamic>;
              final type = data['type'] as String?;
              if (type == 'content_block_delta') {
                final delta = data['delta'] as Map<String, dynamic>?;
                if (delta != null && delta['text'] != null) {
                  yield delta['text'].toString();
                }
              }
            } catch (_) {
              // skip
            }
          }
        }
      }
    } else {
      throw DirectApiException(
          'Anthropic 流式请求失败: ${streamedResponse.statusCode}');
    }
  }
}

class DirectApiException implements Exception {
  final String message;
  DirectApiException(this.message);
  @override
  String toString() => message;
}
