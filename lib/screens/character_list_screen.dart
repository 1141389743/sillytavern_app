import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/character.dart';
import '../providers/app_provider.dart';
import 'create_character_screen.dart';
import '../services/sillytavern_service.dart';
import 'api_settings_screen.dart';
import 'import_screen.dart';

/// 角色列表页面
class CharacterListScreen extends StatefulWidget {
  const CharacterListScreen({super.key});

  @override
  State<CharacterListScreen> createState() => _CharacterListScreenState();
}

class _CharacterListScreenState extends State<CharacterListScreen> {
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AppProvider>();
      if (provider.characters.isEmpty) {
        provider.loadCharacters();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Character> get _filteredCharacters {
    final provider = context.read<AppProvider>();
    final chars = List<Character>.from(provider.characters);
    if (_searchQuery.isEmpty) return chars;
    return chars
        .where((c) =>
            c.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (c.summary?.toLowerCase() ?? '')
                .contains(_searchQuery.toLowerCase()))
        .toList();
  }

  String? _getAvatarUrl(Character character) {
    final provider = context.read<AppProvider>();
    final service = provider.service as SillyTavernService?;
    return service?.getCharacterAvatarUrl(character.avatarUrl);
  }

  Future<void> _refresh() async {
    final provider = context.read<AppProvider>();
    await provider.loadCharacters();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        final isLoading = provider.isLoadingCharacters;
        final chars = _filteredCharacters;

        return Scaffold(
          appBar: AppBar(
            title: const Text('角色列表'),
            centerTitle: true,
            actions: [
              // AI 后端选择按钮
              IconButton(
                icon: const Icon(Icons.memory_outlined),
                tooltip: 'AI 后端配置',
                onPressed: () => _openApiSettings(context),
              ),
              // 连接状态按钮
              IconButton(
                icon: Icon(
                  provider.isConnected ? Icons.wifi : Icons.wifi_off,
                  color: provider.isConnected ? Colors.green : Colors.red,
                ),
                tooltip: provider.isConnected ? '已连接' : '未连接',
                onPressed: () => _showSettingsMenu(context, provider),
              ),
            ],
          ),
          body: Column(
            children: [
              // 搜索栏
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: '搜索角色...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),

              // 角色列表（撑满空间）
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : chars.isEmpty
                        ? _buildEmptyState(theme)
                        : RefreshIndicator(
                            onRefresh: _refresh,
                            child: ListView.builder(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: chars.length,
                              itemBuilder: (context, index) {
                                return _CharacterCard(
                                  character: chars[index],
                                  avatarUrl: _getAvatarUrl(chars[index]),
                                  onTap: () =>
                                      _openChat(context, chars[index]),
                                );
                              },
                            ),
                          ),
              ),

              // 底部导入/创建按钮
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _importCharacter(context),
                          icon:
                              const Icon(Icons.file_download_outlined, size: 20),
                          label: const Text('导入'),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _createCharacter(context),
                          icon: const Icon(Icons.add, size: 20),
                          label: const Text('新建'),
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _searchQuery.isNotEmpty
                ? Icons.search_off
                : Icons.person_off_outlined,
            size: 64,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isNotEmpty ? '没有找到匹配的角色' : '服务器上没有角色',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          if (_searchQuery.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '点击下方「导入」或「新建」添加角色',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _openApiSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ApiSettingsScreen()),
    );
  }

  void _importCharacter(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ImportScreen()),
    );
  }

  void _createCharacter(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CreateCharacterScreen()),
    );
  }

  void _openChat(BuildContext context, Character character) {
    final provider = context.read<AppProvider>();
    provider.selectCharacter(character);
    Navigator.of(context).pushNamed('/chat');
  }

  void _showSettingsMenu(BuildContext context, AppProvider provider) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Icon(
                provider.isConnected ? Icons.wifi : Icons.wifi_off,
                color: provider.isConnected ? Colors.green : Colors.red,
              ),
              title: Text(provider.isConnected ? '已连接' : '未连接'),
              subtitle: Text(provider.config.serverUrl),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('重新连接'),
              onTap: () {
                Navigator.pop(ctx);
                provider.connect().then((_) {
                  if (provider.isConnected) {
                    provider.loadCharacters();
                  }
                });
              },
            ),
            ListTile(
              leading: Icon(
                Icons.memory_outlined,
                color: provider.useDirectApi
                    ? theme.colorScheme.primary
                    : null,
              ),
              title: const Text('AI 后端配置'),
              subtitle: Text(
                provider.useDirectApi
                    ? '直连: ${provider.directApiConfig.typeName}'
                    : '使用 SillyTavern 后端',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: 0.5),
                ),
              ),
              trailing: provider.useDirectApi
                  ? Icon(Icons.check_circle,
                      size: 18, color: Colors.green)
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                _openApiSettings(context);
              },
            ),
            // 多用户登出
            if (provider.config.isMultiUser)
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.orange),
                title: const Text('切换账号',
                    style: TextStyle(color: Colors.orange)),
                onTap: () {
                  Navigator.pop(ctx);
                  provider.logout();
                  Navigator.of(context).pushReplacementNamed('/login');
                },
              ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('修改服务器地址'),
              onTap: () {
                Navigator.pop(ctx);
                provider.disconnect();
                Navigator.of(context).pushReplacementNamed('/login');
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// 角色卡片组件
class _CharacterCard extends StatelessWidget {
  final Character character;
  final String? avatarUrl;
  final VoidCallback onTap;

  const _CharacterCard({
    required this.character,
    this.avatarUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: () => _showCharacterMenu(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // 头像
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _buildAvatar(60),
              ),
              const SizedBox(width: 14),
              // 角色信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      character.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    if (character.summary != null) ...[
                      Text(
                        character.summary!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  void _showCharacterMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                character.name,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('编辑角色'),
              subtitle: const Text('修改角色设置、人设、开场白等'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CreateCharacterScreen(character: character),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('删除角色', style: TextStyle(color: Colors.red)),
              subtitle: const Text('此操作不可撤销', style: TextStyle(color: Colors.red, fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(context);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除角色'),
        content: Text('确定要删除「${character.name}」吗？\n此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<AppProvider>().deleteCharacter(character.avatarUrl ?? '');
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(double size) {
    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: avatarUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(
          color: Colors.grey.shade200,
          child: const Icon(Icons.person, color: Colors.grey),
        ),
        errorWidget: (_, __, ___) => Container(
          color: Colors.grey.shade200,
          child: const Icon(Icons.person, color: Colors.grey),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.person,
        size: size * 0.5,
        color: Colors.grey.shade400,
      ),
    );
  }
}
