import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/character.dart';
import '../providers/app_provider.dart';

/// 创建/编辑角色页面
class CreateCharacterScreen extends StatefulWidget {
  final Character? character;

  const CreateCharacterScreen({super.key, this.character});

  @override
  State<CreateCharacterScreen> createState() => _CreateCharacterScreenState();
}

class _CreateCharacterScreenState extends State<CreateCharacterScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _greetingController = TextEditingController();
  final _personalityController = TextEditingController();
  final _firstMsgController = TextEditingController();
  final _scenarioController = TextEditingController();
  final _mesExampleController = TextEditingController();
  final _creatorNotesController = TextEditingController();
  final _systemPromptController = TextEditingController();
  final _postHistoryInstructionsController = TextEditingController();
  final _tagsController = TextEditingController();
  final _creatorController = TextEditingController();
  final _creatorNoteController = TextEditingController();
  final _extensionsController = TextEditingController();
  final _groupOnlyController = TextEditingController();
  Uint8List? _avatarBytes;
  bool _isLoading = false;
  bool get _isEditing => widget.character != null;

  @override
  void initState() {
    super.initState();
    if (widget.character != null) {
      final c = widget.character!;
      _nameController.text = c.name;
      _descController.text = c.description ?? '';
      _greetingController.text = c.greeting ?? '';
      _personalityController.text = c.personality ?? '';
      _firstMsgController.text = c.firstMessage ?? '';
      _scenarioController.text = c.scenario ?? '';
      _mesExampleController.text = c.scenario ?? '';
      _creatorNotesController.text = c.creatorNotes ?? '';
      _systemPromptController.text = c.systemPrompt ?? '';
      _postHistoryInstructionsController.text = c.postHistoryInstructions ?? '';
      _tagsController.text = c.originalData?['tags']?.toString() ?? '';
      _creatorController.text = c.creator ?? '';
      _creatorNoteController.text = c.creatorNotes ?? '';

    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _greetingController.dispose();
    _personalityController.dispose();
    _firstMsgController.dispose();
    _scenarioController.dispose();
    _mesExampleController.dispose();
    _creatorNotesController.dispose();
    _systemPromptController.dispose();
    _postHistoryInstructionsController.dispose();
    _tagsController.dispose();
    _creatorController.dispose();
    _creatorNoteController.dispose();
    _extensionsController.dispose();
    _groupOnlyController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _buildFormData() {
    final data = <String, dynamic>{
      'ch_name': _nameController.text.trim(),
      'description': _descController.text.trim(),
      'greeting': _greetingController.text.trim(),
      'personality': _personalityController.text.trim(),
      'first_mes': _firstMsgController.text.trim(),
      'scenario': _scenarioController.text.trim(),
      'mes_example': _mesExampleController.text.trim(),
      'creator_notes': _creatorNotesController.text.trim(),
      'system_prompt': _systemPromptController.text.trim(),
      'post_history_instructions': _postHistoryInstructionsController.text.trim(),
      'tags': _tagsController.text.trim(),
      'creator': _creatorController.text.trim(),
      'creator_comment': _creatorNoteController.text.trim(),
      'character_version': '1.0',
    };
    // avatar bytes are passed separately via provider method
    return data;
  }

  Future<void> _save() async {
    if (_nameController.text.trim().isEmpty) {
      _showError('角色名称不能为空');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final provider = context.read<AppProvider>();
      final data = _buildFormData();

      Map<String, dynamic>? result;
      if (_isEditing) {
        final avatarUrl = widget.character!.avatarUrl ?? '';
        result = await provider.editCharacter(avatarUrl, data, avatarFile: _avatarBytes);
      } else {
        result = await provider.createCharacter(data, avatarFile: _avatarBytes);
      }

      if (!mounted) return;

      if (result != null && result['ok'] == true) {
        await provider.loadCharacters();
        if (mounted) Navigator.pop(context);
      } else {
        _showError(result?['error']?.toString() ?? '保存失败');
      }
    } catch (e) {
      _showError('保存失败: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() => _avatarBytes = bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '编辑角色' : '创建角色'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _save,
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('保存'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 头像选择
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                margin: const EdgeInsets.only(bottom: 16),
                width: double.infinity,
                height: 120,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
                child: _avatarBytes != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _avatarBytes!,
                          width: double.infinity,
                          height: 120,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 36,
                            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '点击选择头像',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            // 角色名称
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '角色名称 *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            // 描述
            TextField(
              controller: _descController,
              decoration: const InputDecoration(
                labelText: '描述',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            // 开场白
            TextField(
              controller: _greetingController,
              decoration: const InputDecoration(
                labelText: '开场白',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            // 第一条消息
            TextField(
              controller: _firstMsgController,
              decoration: const InputDecoration(
                labelText: '第一条消息',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            // 性格
            TextField(
              controller: _personalityController,
              decoration: const InputDecoration(
                labelText: '性格',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            // 场景
            TextField(
              controller: _scenarioController,
              decoration: const InputDecoration(
                labelText: '场景',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            // 对话示例
            TextField(
              controller: _mesExampleController,
              decoration: const InputDecoration(
                labelText: '对话示例',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
            ),
          ],
        ),
      ),
    );
  }
}
