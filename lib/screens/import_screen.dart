import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import '../providers/app_provider.dart';
import '../services/sillytavern_service.dart';

/// 导入角色页面
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final _urlController = TextEditingController();
  bool _isImporting = false;
  String? _statusMessage;
  bool _isSuccess = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  /// 从本地文件选择并导入
  Future<void> _importFromFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['png', 'json'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final path = file.path;
      final name = file.name;
      if (path == null) {
        _showStatus('无法读取文件路径', false);
        return;
      }

      setState(() {
        _isImporting = true;
        _statusMessage = '正在导入...';
        _isSuccess = false;
      });

      if (name.toLowerCase().endsWith('.png')) {
        // PNG 角色卡：直接上传原始文件，让服务端解析
        final bytes = await File(path).readAsBytes();
        await _doImportFile(bytes, name);
      } else if (name.toLowerCase().endsWith('.json')) {
        // JSON：解析后用 form-data 发送
        final bytes = await File(path).readAsBytes();
        final charData = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        await _doImportData(charData);
      }
    } catch (e) {
      _showStatus('导入失败: $e', false);
    }
  }

  /// 从网页链接导入
  Future<void> _importFromUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      _showStatus('请输入网页链接', false);
      return;
    }

    setState(() {
      _isImporting = true;
      _statusMessage = '正在下载文件...';
      _isSuccess = false;
    });

    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        _showStatus('下载失败 (HTTP ${response.statusCode})', false);
        return;
      }

      final bytes = response.bodyBytes;
      final contentType =
          response.headers['content-type'] ?? 'application/octet-stream';

      // 根据 URL 和 content-type 判断
      final isPng = contentType.contains('png') ||
          contentType.contains('image') ||
          url.toLowerCase().endsWith('.png');

      if (isPng) {
        final fileName = url.split('/').last.isNotEmpty
            ? url.split('/').last
            : 'character.png';
        await _doImportFile(bytes, fileName);
      } else {
        // 尝试 JSON
        try {
          final charData = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
          await _doImportData(charData);
        } catch (_) {
          _showStatus('无法解析下载的文件', false);
        }
      }
    } catch (e) {
      _showStatus('链接导入失败: $e', false);
    }
  }

  /// 解析 PNG 角色卡（备用：文件上传失败时本地解析）
  Map<String, dynamic>? _parsePngChunk(Uint8List bytes) {
    for (final keyword in ['chara', 'text', 'ccv2', 'data']) {
      final data = _extractPngChunkText(bytes, keyword);
      if (data != null) {
        try {
          return jsonDecode(data) as Map<String, dynamic>;
        } catch (_) {}
      }
    }
    return null;
  }

  /// 从 PNG 字节中提取指定关键字的 tEXt 块内容
  String? _extractPngChunkText(Uint8List bytes, String keyword) {
    if (bytes.length < 8) return null;
    // PNG signature: 137 80 78 71 13 10 26 10
    if (bytes[0] != 0x89 || bytes[1] != 0x50) return null;

    int offset = 8;
    while (offset + 8 <= bytes.length) {
      // 读取块长度 (4 bytes big-endian)
      final length = (bytes[offset] << 24) |
          (bytes[offset + 1] << 16) |
          (bytes[offset + 2] << 8) |
          bytes[offset + 3];
      offset += 4;

      if (offset + 4 + length > bytes.length) break;

      // 读取块类型 (4 bytes)
      final chunkType =
          String.fromCharCodes(bytes.sublist(offset, offset + 4));
      offset += 4;

      if (chunkType == 'tEXt' || chunkType == 'iTXt') {
        final chunkData = bytes.sublist(offset, offset + length);
        // 查找 null 分隔符
        final nullIdx = chunkData.indexOf(0);
        if (nullIdx >= 0) {
          final chunkKeyword =
              utf8.decode(chunkData.sublist(0, nullIdx));
          if (chunkKeyword == keyword) {
            final textData = chunkData.sublist(nullIdx + 1);
            if (chunkType == 'iTXt') {
              // iTXt: 压缩标志 + 压缩方法 + 语言标签 + 翻译关键字 + 文本
              // 跳过压缩标志、压缩方法、语言标签、翻译关键字
              int pos = 0;
              if (pos >= textData.length) return null;
              pos += 1; // 压缩标志
              if (pos >= textData.length) return null;
              pos += 1; // 压缩方法
              // 跳过语言标签 (null terminated)
              while (pos < textData.length && textData[pos] != 0) pos++;
              pos++; // language tag null
              // 跳过翻译关键字 (null terminated)
              while (pos < textData.length && textData[pos] != 0) pos++;
              pos++; // translated keyword null
              return utf8.decode(textData.sublist(pos));
            } else {
              return utf8.decode(chunkData.sublist(nullIdx + 1));
            }
          }
        }
      }

      offset += length + 4; // +4 for CRC
    }

    return null;
  }

  /// 上传文件方式导入（PNG/JSON 原始文件）
  Future<void> _doImportFile(Uint8List fileBytes, String fileName) async {
    setState(() => _statusMessage = '正在导入到 SillyTavern...');

    final provider = context.read<AppProvider>();
    try {
      final result = await provider.importCharacterFile(fileBytes, fileName);
      if (result?['ok'] == true) {
        _showStatus('✅ 角色导入成功！', true);
        provider.loadCharacters();
      } else {
        final errorMsg = result?['error']?.toString() ?? '';
        debugPrint('importCharacterFile 失败: $errorMsg');
        if (fileName.toLowerCase().endsWith('.png')) {
          setState(() => _statusMessage = '服务端导入失败，尝试本地解析 PNG...');
          final charData = _parsePngChunk(fileBytes);
          if (charData != null) {
            await _doImportData(charData);
          } else {
            _showStatus('❌ 无法解析角色卡片${errorMsg.isNotEmpty ? ': $errorMsg' : ''}，请确认格式正确', false);
          }
        } else {
          _showStatus('❌ 导入失败${errorMsg.isNotEmpty ? ': $errorMsg' : ''}，请检查角色卡格式', false);
        }
      }
    } catch (e) {
      _showStatus('❌ 导入失败: $e', false);
    }
  }

  /// JSON 数据方式导入
  Future<void> _doImportData(Map<String, dynamic> charData) async {
    setState(() => _statusMessage = '正在导入到 SillyTavern...');

    final provider = context.read<AppProvider>();
    try {
      final result = await provider.importCharacterData(charData);
      if (result?['ok'] == true) {
        _showStatus('✅ 角色导入成功！', true);
        provider.loadCharacters();
      } else {
        final errorMsg = result?['error']?.toString() ?? '';
        _showStatus('❌ 导入失败，请检查角色卡格式', false);
      }
    } catch (e) {
      _showStatus('❌ 导入失败: $e', false);
    }
  }

  void _showStatus(String message, bool success) {
    if (mounted) {
      setState(() {
        _isImporting = false;
        _statusMessage = message;
        _isSuccess = success;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('导入角色'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 标题区域
          Text(
            '导入角色卡片',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '支持 PNG 角色卡 (.png) 和 JSON 格式的角色卡片',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 32),

          // --- 从本地文件导入 ---
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _isImporting ? null : _importFromFile,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.folder_open_rounded,
                        color: theme.colorScheme.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '从本地文件导入',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '选择手机中的 .png 或 .json 角色卡',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // --- 从网页链接导入 ---
          Text(
            '或从网页链接导入',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _urlController,
            decoration: InputDecoration(
              hintText: '粘贴角色卡的下载链接...',
              prefixIcon: const Icon(Icons.link),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.3),
            ),
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: _isImporting ? null : _importFromUrl,
              icon: const Icon(Icons.download_rounded),
              label: const Text('从链接导入'),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 32),

          // --- 状态信息 ---
          if (_isImporting)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('正在处理...'),
                  ],
                ),
              ),
            ),

          if (_statusMessage != null && !_isImporting)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isSuccess
                    ? Colors.green.shade50
                    : Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isSuccess
                      ? Colors.green.shade200
                      : Colors.red.shade200,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isSuccess ? Icons.check_circle : Icons.error_outline,
                    color: _isSuccess ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        color: _isSuccess
                            ? Colors.green.shade800
                            : Colors.red.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_isSuccess)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('返回角色列表'),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
