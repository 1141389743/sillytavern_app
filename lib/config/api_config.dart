/// SillyTavern 鉴权模式
enum AuthMode {
  /// 多用户模式
  /// enableUserAccounts: true，用户通过 handle + password 登录
  multiUser,

  /// 无鉴权模式
  none,
}

/// SillyTavern API 配置
///
/// 多用户模式: POST /api/users/login (handle + password) 认证
/// 配合 CSRF token 防止跨站攻击。
///
/// 直接 AI API 连接配置
///
/// 不经过 SillyTavern 服务端，APP 直连 LLM API
class DirectApiConfig {
  bool enabled;
  DirectApiType type;
  String baseUrl;
  String apiKey;
  String model;

  DirectApiConfig({
    this.enabled = false,
    this.type = DirectApiType.openaiCompatible,
    this.baseUrl = '',
    this.apiKey = '',
    this.model = '',
  });

  /// 从 SharedPreferences JSON 还原
  factory DirectApiConfig.fromJson(Map<String, dynamic> json) {
    return DirectApiConfig(
      enabled: json['enabled'] as bool? ?? false,
      type: DirectApiType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => DirectApiType.openaiCompatible,
      ),
      baseUrl: json['baseUrl'] as String? ?? '',
      apiKey: json['apiKey'] as String? ?? '',
      model: json['model'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'type': type.name,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
      };

  bool get isValid => enabled && baseUrl.isNotEmpty && apiKey.isNotEmpty;

  /// 获取 AI 类型的显示名称
  String get typeName {
    switch (type) {
      case DirectApiType.openaiCompatible:
        return 'OpenAI 兼容';
      case DirectApiType.deepseek:
        return 'DeepSeek';
      case DirectApiType.anthropic:
        return 'Anthropic Claude';
      case DirectApiType.openrouter:
        return 'OpenRouter';
      case DirectApiType.custom:
        return '自定义';
    }
  }

  /// 获取默认 API URL 前缀
  String get defaultBaseUrl {
    switch (type) {
      case DirectApiType.openaiCompatible:
        return 'https://api.openai.com';
      case DirectApiType.deepseek:
        return 'https://api.deepseek.com';
      case DirectApiType.anthropic:
        return 'https://api.anthropic.com';
      case DirectApiType.openrouter:
        return 'https://openrouter.ai/api';
      case DirectApiType.custom:
        return '';
    }
  }

  /// 获取默认模型名称
  String get defaultModel {
    switch (type) {
      case DirectApiType.openaiCompatible:
        return 'gpt-4o-mini';
      case DirectApiType.deepseek:
        return 'deepseek-chat';
      case DirectApiType.anthropic:
        return 'claude-sonnet-4-5';
      case DirectApiType.openrouter:
        return 'openai/gpt-4o-mini';
      case DirectApiType.custom:
        return '';
    }
  }
}

/// 直接 AI API 类型
enum DirectApiType {
  openaiCompatible,
  deepseek,
  anthropic,
  openrouter,
  custom,
}

/// 可选的登录用户信息（多用户模式用）
class LoginUserInfo {
  final String handle;
  final String name;
  final bool hasPassword;
  final String? avatar;

  LoginUserInfo({
    required this.handle,
    required this.name,
    this.hasPassword = false,
    this.avatar,
  });

  factory LoginUserInfo.fromJson(Map<String, dynamic> json) {
    return LoginUserInfo(
      handle: json['handle'] as String? ?? '',
      name: json['name'] as String? ?? '',
      hasPassword: json['password'] as bool? ?? false,
      avatar: json['avatar'] as String?,
    );
  }
}

class ApiConfig {
  String serverUrl;
  String? username;
  String? password;
  AuthMode authMode;

  ApiConfig({
    this.serverUrl = '',
    this.username,
    this.password,
    this.authMode = AuthMode.multiUser,
  });

  /// 是否多用户模式
  bool get isMultiUser => true;

  /// 去掉尾部斜杠的服务器地址
  String get baseUrl => serverUrl.replaceAll(RegExp(r'/+$'), '');

  bool get isValid => serverUrl.isNotEmpty;


}
