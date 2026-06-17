import 'dart:convert';

/// SillyTavern 角色数据模型
class Character {
  final String name;
  final String? avatarUrl;
  final String? description;
  final String? greeting;
  final String? personality;
  final String? firstMessage;
  final String? scenario;
  final String? systemPrompt;
  final String? postHistoryInstructions;
  final String? creator;
  final String? characterVersion;
  final String? creatorNotes;
  final Map<String, dynamic>? originalData;

  Character({
    required this.name,
    this.avatarUrl,
    this.description,
    this.greeting,
    this.personality,
    this.firstMessage,
    this.scenario,
    this.systemPrompt,
    this.postHistoryInstructions,
    this.creator,
    this.characterVersion,
    this.creatorNotes,
    this.originalData,
  });

  factory Character.fromJson(Map<String, dynamic> json) {
    return Character(
      name: json['name'] as String? ?? '未知角色',
      // SillyTavern API 返回 'avatar'（文件名），兼容 'avatar_url' 备用
      avatarUrl: (json['avatar'] ?? json['avatar_url']) as String?,
      description: json['description'] as String?,
      greeting: json['greeting'] as String?,
      personality: json['personality'] as String?,
      firstMessage: json['first_mes'] as String?,
      scenario: json['scenario'] as String?,
      systemPrompt: json['system_prompt'] as String?,
      postHistoryInstructions: json['post_history_instructions'] as String?,
      creator: json['creator'] as String?,
      characterVersion: json['character_version'] as String?,
      creatorNotes: json['creator_notes'] as String?,
      originalData: json,
    );
  }

  /// 从酒馆原生字符列表格式解析
  static List<Character> fromApiResponse(Map<String, dynamic> json) {
    final characters = <Character>[];
    if (json['characters'] != null) {
      for (final c in json['characters'] as List<dynamic>) {
        characters.add(Character.fromJson(c as Map<String, dynamic>));
      }
    }
    return characters;
  }

  /// 兼容旧的字符列表格式（直接数组）
  static List<Character> fromList(List<dynamic> list) {
    return list
        .map((e) => Character.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'avatar_url': avatarUrl,
      'description': description,
      'greeting': greeting,
      'personality': personality,
      'first_mes': firstMessage,
      'scenario': scenario,
      'system_prompt': systemPrompt,
      'post_history_instructions': postHistoryInstructions,
      'creator': creator,
      'character_version': characterVersion,
      'creator_notes': creatorNotes,
    };
  }

  /// 角色简介（可用于列表展示）
  String get summary {
    return description ?? personality ?? '暂无简介';
  }

  @override
  String toString() => 'Character($name)';
}
