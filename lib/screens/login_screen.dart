import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../providers/app_provider.dart' hide LoginUserInfo;

/// 服务器连接/登录界面
///
/// 多用户登录：连接服务器 -> 获取用户列表 -> 选择用户 -> 输入密码登录
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _serverUrlController = TextEditingController();
  final _loginPassController = TextEditingController();
  final _urlFormKey = GlobalKey<FormState>();
  final _loginFormKey = GlobalKey<FormState>();

  // UI 状态
  bool _isConnecting = false;
  bool _showLoginPass = false;

  // 多用户状态
  List<LoginUserInfo> _users = [];
  bool _isLoadingUsers = false;
  LoginUserInfo? _selectedUser;
  bool _isLoggingIn = false;

  @override
  void initState() {
    super.initState();
    _loadSavedConfig();
  }

  Future<void> _loadSavedConfig() async {
    final prefs = await SharedPreferences.getInstance();
    _serverUrlController.text = prefs.getString('server_url') ?? 'http://47.107.183.149:8000';
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    _loginPassController.dispose();
    super.dispose();
  }

  /// 连接服务器
  Future<void> _connect() async {
    if (!_urlFormKey.currentState!.validate()) return;

    setState(() => _isConnecting = true);

    final config = ApiConfig(
      serverUrl: _serverUrlController.text.trim(),
    );

    final provider = context.read<AppProvider>();
    final success = await provider.saveAndConnect(config);

    if (mounted) {
      setState(() => _isConnecting = false);

      if (success) {
        // 加载用户列表
        _loadUsers();
      } else {
        _showError(provider.connectionError ?? '连接失败，请检查服务器地址');
      }
    }
  }

  /// 加载可用用户列表
  Future<void> _loadUsers() async {
    final provider = context.read<AppProvider>();
    setState(() {
      _isLoadingUsers = true;
      _selectedUser = null;
      _loginPassController.clear();
    });

    await provider.loadUserList();

    if (mounted) {
      setState(() {
        _isLoadingUsers = false;
        _users = List.from(provider.availableUsers);
        if (_users.isEmpty) {
          _showError('服务器上没有可用用户账号');
        }
      });
    }
  }

  /// 选择用户并登录
  Future<void> _loginToUser() async {
    if (_selectedUser == null) return;
    if (!_loginFormKey.currentState!.validate()) return;

    setState(() => _isLoggingIn = true);

    final provider = context.read<AppProvider>();
    final success = await provider.multiUserLogin(
      _selectedUser!.handle,
      _loginPassController.text,
    );

    if (mounted) {
      setState(() => _isLoggingIn = false);

      if (success) {
        await provider.loadCharacters();
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/character_list');
        }
      } else {
        _showError(provider.lastLoginError ?? '登录失败，请检查密码');
      }
    }
  }

  /// 显示创建用户对话框
  Future<void> _showCreateUserDialog() async {
    final handleController = TextEditingController();
    final nameController = TextEditingController();
    final passController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.person_add_alt_1),
              SizedBox(width: 8),
              Text('创建新用户'),
            ],
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: handleController,
                    decoration: const InputDecoration(
                      labelText: '用户名 (handle)',
                      hintText: '英文/数字，用于登录',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return '请输入用户名';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: '显示名称 (name)',
                      hintText: '用户显示的名字',
                      prefixIcon: Icon(Icons.badge_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return '请输入显示名称';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passController,
                    decoration: const InputDecoration(
                      labelText: '密码 (可选)',
                      hintText: '留空则为无密码',
                      prefixIcon: Icon(Icons.key_outlined),
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(ctx).pop(true);
              },
              child: const Text('创建'),
            ),
          ],
        );
      },
    );

    if (result == true) {
      final handle = handleController.text.trim();
      final name = nameController.text.trim();
      final password = passController.text.trim();

      try {
        final provider = context.read<AppProvider>();
        final success = await provider.createUser(
          handle: handle,
          name: name,
          password: password,
        );

        if (mounted) {
          if (success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('用户 @$handle 创建成功'),
                backgroundColor: Colors.green.shade700,
                behavior: SnackBarBehavior.floating,
              ),
            );
            // 刷新用户列表
            _loadUsers();
          } else {
            _showError(provider.lastError ?? '创建用户失败');
          }
        }
      } catch (e) {
        if (mounted) _showError('创建用户失败: $e');
      }
    }

    handleController.dispose();
    nameController.dispose();
    passController.dispose();
  }



  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              theme.colorScheme.primary.withValues(alpha: 0.15),
              theme.colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: (_isLoadingUsers || _users.isNotEmpty || _selectedUser != null)
                  ? _buildLoginPanel(theme)
                  : _buildConnectPanel(theme),
            ),
          ),
        ),
      ),
    );
  }

  /// 连接面板（输入服务器地址）
  Widget _buildConnectPanel(ThemeData theme) {
    return Form(
      key: _urlFormKey,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildLogo(theme),
          const SizedBox(height: 48),

          // 服务器地址
          TextFormField(
            controller: _serverUrlController,
            decoration: InputDecoration(
              labelText: '服务器地址',
              hintText: 'http://192.168.1.100:8000',
              prefixIcon: const Icon(Icons.dns_outlined),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor:
                  theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            ),
            keyboardType: TextInputType.url,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return '请输入服务器地址';
              if (!v.trim().startsWith('http://') &&
                  !v.trim().startsWith('https://')) {
                return '地址格式：http(s)://ip:端口';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // 提示说明
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.people, size: 16,
                    color: theme.colorScheme.tertiary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '连接服务器后选择账号登录',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.tertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // 连接按钮
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _isConnecting ? null : _connect,
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isConnecting
                  ? const SizedBox(
                      width: 24, height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white,
                      ),
                    )
                  : const Text(
                      '连接服务器',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// 多用户登录面板（选择用户 -> 输入密码）
  Widget _buildLoginPanel(ThemeData theme) {
    if (_selectedUser == null) {
      // 显示用户列表
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildLogo(theme),
          const SizedBox(height: 16),
          Text(
            '选择账号登录',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _serverUrlController.text.trim(),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),

          if (_users.isEmpty && !_isLoadingUsers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Icon(Icons.person_off_outlined, size: 48,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
                  const SizedBox(height: 12),
                  Text('没有可用用户', style: theme.textTheme.bodyMedium),
                ],
              ),
            ),

          if (_isLoadingUsers)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: CircularProgressIndicator(),
            ),

          if (!_isLoadingUsers)
            ...List.generate(_users.length, (i) {
              final user = _users[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: user.hasPassword
                        ? () => setState(() => _selectedUser = user)
                        : () => _loginWithoutPassword(user),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          // 用户头像
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: theme.colorScheme.primaryContainer,
                            child: Text(
                              user.name.isNotEmpty
                                  ? user.name[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          // 用户名
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '@${user.handle}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // 密码标志
                          if (!user.hasPassword)
                            Chip(
                              label: Text('无密码',
                                  style: theme.textTheme.labelSmall),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),

                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),

          const SizedBox(height: 16),

          // 返回连接设置
          TextButton.icon(
            onPressed: () {
              setState(() {
                _isConnecting = false;
              });
              context.read<AppProvider>().disconnect();
            },
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('返回设置'),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),

          // 刷新按钮
          if (!_isLoadingUsers && _users.isNotEmpty)
            TextButton.icon(
              onPressed: _loadUsers,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('刷新用户列表'),
            ),

          // 创建新用户按钮
          if (!_isLoadingUsers)
            FilledButton.tonalIcon(
              onPressed: _showCreateUserDialog,
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: const Text('创建新用户'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      );
    }

    // 显示密码输入面板
    final user = _selectedUser!;
    return Form(
      key: _loginFormKey,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildLogo(theme),
          const SizedBox(height: 24),

          // 选中用户头像
          CircleAvatar(
            radius: 36,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            user.name,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            '@${user.handle}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 32),

          // 密码输入
          TextFormField(
            controller: _loginPassController,
            decoration: InputDecoration(
              labelText: '密码',
              hintText: '请输入 ${user.name} 的密码',
              prefixIcon: const Icon(Icons.key_outlined),
              suffixIcon: IconButton(
                icon: Icon(
                  _showLoginPass ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () =>
                    setState(() => _showLoginPass = !_showLoginPass),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.3),
            ),
            obscureText: !_showLoginPass,
            autofocus: true,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return '请输入密码';
              return null;
            },
            onFieldSubmitted: (_) => _loginToUser(),
          ),
          const SizedBox(height: 24),

          // 登录按钮
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: _isLoggingIn ? null : _loginToUser,
              icon: _isLoggingIn
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.login),
              label: Text(
                _isLoggingIn ? '登录中...' : '登录',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600),
              ),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 返回用户选择
          TextButton.icon(
            onPressed: () => setState(() {
              _selectedUser = null;
              _loginPassController.clear();
            }),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('切换账号'),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogo(ThemeData theme) {
    return Column(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            Icons.local_bar_rounded,
            size: 40,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '酒馆AI 移动端',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'SillyTavern 手机客户端',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }

  /// 无密码用户直接登录
  Future<void> _loginWithoutPassword(LoginUserInfo user) async {
    setState(() => _isLoggingIn = true);

    final provider = context.read<AppProvider>();
    final success = await provider.multiUserLogin(user.handle, '');

    if (mounted) {
      setState(() => _isLoggingIn = false);

      if (success) {
        await provider.loadCharacters();
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/character_list');
        }
      } else {
        _showError(provider.lastLoginError ?? '登录失败');
      }
    }
  }
}
