import 'dart:convert';

/// 聊天消息数据模型
class ChatMessage {
  final String role; // 'user', 'assistant', 'system', 'character'
  final String content;
  final DateTime timestamp;
  final String? id;
  final String? name; // 角色名称或用户名称
  final bool isStreaming;
  final Map<String, dynamic>? extra;

  ChatMessage({
    required this.role,
    required this.content,
    DateTime? timestamp,
    this.id,
    this.name,
    this.isStreaming = false,
    this.extra,
  }) : timestamp = timestamp ?? DateTime.now();

  /// 转换为 API 格式
  Map<String, dynamic> toApiJson() {
    return {
      'role': role == 'character' ? 'assistant' : role,
      'content': content,
      if (name != null) 'name': name,
    };
  }

  /// 从酒馆API消息格式解析
  factory ChatMessage.fromApiJson(Map<String, dynamic> json) {
    return ChatMessage(
      role: json['role'] as String? ?? 'user',
      content: json['content']?.toString() ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      id: json['id'] as String?,
      name: json['name'] as String?,
      isStreaming: json['is_streaming'] as bool? ?? false,
      extra: json['extra'] as Map<String, dynamic>?,
    );
  }

  /// 从 SillyTavern 聊天文件 JSON 格式解析
  factory ChatMessage.fromSillyTavernJson(Map<String, dynamic> json) {
    final isUser = json.containsKey('user_name') &&
        (json['user_name'] as String?)?.isNotEmpty == true;
    final name = isUser
        ? (json['user_name'] as String? ?? 'You')
        : (json['name'] as String? ?? json['character_name'] as String? ?? '');

    return ChatMessage(
      role: isUser ? 'user' : 'assistant',
      content: json['mes'] as String? ?? '',
      timestamp: json['send_date'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              (json['send_date'] as num).toInt())
          : DateTime.now(),
      name: name,
    );
  }

  /// 转换为 SillyTavern 聊天文件 JSON 格式
  Map<String, dynamic> toSillyTavernJson() {
    return {
      'user_name': isUser ? (name ?? 'You') : '',
      'character_name': isAssistant ? (name ?? '') : '',
      'name': name ?? '',
      'mes': content,
      'send_date': timestamp.millisecondsSinceEpoch,
    };
  }

  /// 判断是否由AI发出
  bool get isAssistant => role == 'assistant' || role == 'character';

  /// 判断是否由用户发出
  bool get isUser => role == 'user';

  /// 格式化的时间
  String get formattedTime {
    final d = timestamp;
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  /// 估算 token 数（中英文通用）
  int get estimatedTokens {
    int count = 0;
    for (final char in content.runes) {
      if (char <= 0x7F) {
        count++;
      } else {
        count += 2;
      }
    }
    return count;
  }

  ChatMessage copyWith({
    String? role,
    String? content,
    DateTime? timestamp,
    String? id,
    String? name,
    bool? isStreaming,
    Map<String, dynamic>? extra,
  }) {
    return ChatMessage(
      role: role ?? this.role,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      id: id ?? this.id,
      name: name ?? this.name,
      isStreaming: isStreaming ?? this.isStreaming,
      extra: extra ?? this.extra,
    );
  }

  @override
  String toString() =>
      'ChatMessage(role: $role, content: ${content.length}chars)';
}
