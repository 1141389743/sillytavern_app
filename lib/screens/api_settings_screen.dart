import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/api_config.dart';
import '../providers/app_provider.dart';
import '../services/direct_api_service.dart';

/// AI 后端配置页面
///
/// 用户在此页面配置直接连接 LLM API 的参数：
///   - API 类型（OpenAI 兼容 / DeepSeek / Anthropic / OpenRouter / 自定义）
///   - API 地址
///   - API Key
///   - 模型名称
///   并可在此切换使用「直接 API」还是「SillyTavern 后端」
class ApiSettingsScreen extends StatefulWidget {
  const ApiSettingsScreen({super.key});

  @override
  State<ApiSettingsScreen> createState() => _ApiSettingsScreenState();
}

class _ApiSettingsScreenState extends State<ApiSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late bool _useDirectApi;
  late DirectApiType _apiType;
  late TextEditingController _baseUrlCtrl;
  late TextEditingController _apiKeyCtrl;
  late TextEditingController _modelCtrl;
  bool _showApiKey = false;
  bool _isTesting = false;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    // Use WidgetsBinding to safely access provider after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppProvider>().loadBackends();
    });
    final provider = context.read<AppProvider>();
    final config = provider.directApiConfig;
    _useDirectApi = provider.useDirectApi;
    _apiType = config.type;
    _baseUrlCtrl = TextEditingController(text: config.baseUrl);
    _apiKeyCtrl = TextEditingController(text: config.apiKey);
    _modelCtrl = TextEditingController(text: config.model);
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  // 当 API 类型变更时，自动填充默认 URL 和模型名
  void _onTypeChanged(DirectApiType? type) {
    if (type == null || type == _apiType) return;
    setState(() {
      _apiType = type;
      final defaultConfig = DirectApiConfig(type: type);
      // 如果用户还没手动填过，填充默认值
      if (_baseUrlCtrl.text.isEmpty ||
          _baseUrlCtrl.text == defaultConfig.defaultBaseUrl) {
        _baseUrlCtrl.text = defaultConfig.defaultBaseUrl;
      }
      if (_modelCtrl.text.isEmpty) {
        _modelCtrl.text = defaultConfig.defaultModel;
      }
    });
  }

  Future<void> _testConnection() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isTesting = true;
      _testResult = null;
    });

    // 构建临时配置用于测试
    final testConfig = DirectApiConfig(
      type: _apiType,
      baseUrl: _baseUrlCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      model: _modelCtrl.text.trim(),
    );

    final service = DirectApiService(testConfig);
    try {
      final ok = await service.testConnection();
      if (mounted) {
        setState(() {
          _testResult = ok ? '✅ 连接成功' : '❌ 连接失败，请检查地址和 API Key';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _testResult = '❌ 连接失败: $e';
        });
      }
    } finally {
      service.dispose();
      if (mounted) {
        setState(() => _isTesting = false);
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final config = DirectApiConfig(
      enabled: _useDirectApi,
      type: _apiType,
      baseUrl: _baseUrlCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      model: _modelCtrl.text.trim(),
    );

    await context
        .read<AppProvider>()
        .saveDirectApiConfig(config, enabled: _useDirectApi);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_useDirectApi ? '已保存并切换到直接 API' : '已保存 API 配置'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 后端配置'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('保存',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // ── 使用模式切换 ──
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: theme.colorScheme.outline.withValues(alpha: 0.2),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '发送消息方式',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    _buildModeOption(
                      theme,
                      icon: Icons.wifi_tethering,
                      title: '使用 SillyTavern 服务端后端',
                      subtitle:
                          '通过 SillyTavern 网页端已配置的 AI 后端生成回复',
                      selected: !_useDirectApi,
                      onTap: () => setState(() => _useDirectApi = false),
                    ),
                    const SizedBox(height: 8),
                    _buildModeOption(
                      theme,
                      icon: Icons.settings_ethernet,
                      title: 'APP 直接连接 AI API',
                      subtitle:
                          '在 APP 内直接填写 API 地址和 Key，绕过服务端配置',
                      selected: _useDirectApi,
                      onTap: () => setState(() => _useDirectApi = true),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── SillyTavern 服务端后端选择 ──
            if (!_useDirectApi) ...[
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: theme.colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI 模型选择',
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Consumer<AppProvider>(
                        builder: (context, provider, _) {
                          final backends = provider.backends;
                          final currentName = provider.currentBackendName;
                          final isLoading = provider.isLoadingBackends;

                          if (isLoading && backends.isEmpty) {
                            return const SizedBox(
                              height: 48,
                              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                            );
                          }

                          if (backends.isEmpty) {
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.warning_amber_rounded, size: 18, color: Colors.orange.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '没有可用的 AI 后端。请在 SillyTavern 网页端配置 API 后端后刷新。',
                                      style: TextStyle(fontSize: 12, color: Colors.orange.shade800),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          return DropdownButtonFormField<String>(
                            value: currentName != null && backends.any((b) => b['id'] == currentName)
                                ? currentName
                                : null,
                            decoration: InputDecoration(
                              labelText: '选择模型',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  Icons.refresh,
                                  size: 20,
                                  color: isLoading ? Colors.grey : theme.colorScheme.primary,
                                ),
                                onPressed: isLoading ? null : () => provider.loadBackends(),
                                tooltip: '刷新',
                              ),
                            ),
                            items: [
                              for (final b in backends)
                                DropdownMenuItem(
                                  value: b['id'] as String?,
                                  child: Text(
                                    b['name'] as String? ?? '未知',
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                provider.switchBackend(value);
                              }
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            // ── 直接 API 配置表单 ──
            if (_useDirectApi) ...[
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: theme.colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'API 连接配置',
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),

                      // API 类型选择
                      DropdownButtonFormField<DirectApiType>(
                        value: _apiType,
                        decoration: InputDecoration(
                          labelText: 'API 类型',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor:
                              theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.3),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        items: [
                          for (final type in DirectApiType.values)
                            DropdownMenuItem(
                              value: type,
                              child:
                                  Text(DirectApiConfig(type: type).typeName),
                            ),
                        ],
                        onChanged: _onTypeChanged,
                      ),
                      const SizedBox(height: 16),

                      // API 地址
                      TextFormField(
                        controller: _baseUrlCtrl,
                        decoration: InputDecoration(
                          labelText: 'API 地址',
                          hintText: '例如: https://api.openai.com',
                          prefixIcon: const Icon(Icons.link, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor:
                              theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.3),
                        ),
                        keyboardType: TextInputType.url,
                        validator: (v) {
                          if (_useDirectApi &&
                              (v == null || v.trim().isEmpty)) {
                            return '请输入 API 地址';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // API Key
                      TextFormField(
                        controller: _apiKeyCtrl,
                        decoration: InputDecoration(
                          labelText: 'API Key',
                          hintText: 'sk-...',
                          prefixIcon: const Icon(Icons.key, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showApiKey
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 20,
                            ),
                            onPressed: () =>
                                setState(() => _showApiKey = !_showApiKey),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor:
                              theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.3),
                        ),
                        obscureText: !_showApiKey,
                        validator: (v) {
                          if (_useDirectApi &&
                              (v == null || v.trim().isEmpty)) {
                            return '请输入 API Key';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // 模型名称
                      TextFormField(
                        controller: _modelCtrl,
                        decoration: InputDecoration(
                          labelText: '模型',
                          hintText: '例如: gpt-4o-mini',
                          prefixIcon: const Icon(Icons.memory, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor:
                              theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.3),
                        ),
                        validator: (v) {
                          if (_useDirectApi &&
                              (v == null || v.trim().isEmpty)) {
                            return '请输入模型名称';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // 测试连接按钮
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isTesting ? null : _testConnection,
                          icon: _isTesting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : const Icon(Icons.wifi_find, size: 20),
                          label:
                              Text(_isTesting ? '测试中...' : '测试连接'),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),

                      // 测试结果
                      if (_testResult != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _testResult!.startsWith('✅')
                                ? Colors.green.shade50
                                : Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _testResult!.startsWith('✅')
                                    ? Icons.check_circle
                                    : Icons.error,
                                size: 18,
                                color: _testResult!.startsWith('✅')
                                    ? Colors.green
                                    : Colors.red,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _testResult!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: _testResult!.startsWith('✅')
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // 提示信息
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer
                      .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.tertiary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: theme.colorScheme.tertiary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '使用「直连」模式时，对话记录不会自动同步到 SillyTavern 服务端。角色的数据（头像、介绍）仍然从服务端获取。',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildModeOption(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
              : theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary.withValues(alpha: 0.4)
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 24,
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.normal,
                      color: selected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.5),
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                Icons.check_circle,
                color: theme.colorScheme.primary,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
