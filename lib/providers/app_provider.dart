import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/character.dart';
import '../models/chat_message.dart';
import '../services/sillytavern_service.dart';
import '../services/direct_api_service.dart';

/// 搴旂敤鍏ㄥ眬鐘舵€佺鐞?
class AppProvider extends ChangeNotifier {
  // ====================================================================
  // 閰嶇疆
  // ====================================================================
  ApiConfig _config = ApiConfig();
  ApiConfig get config => _config;

  bool _isConfigured = false;
  bool get isConfigured => _isConfigured;

  // ====================================================================
  // 澶氱敤鎴风姸鎬?  // ====================================================================
  List<LoginUserInfo> _availableUsers = [];
  List<LoginUserInfo> get availableUsers => _availableUsers;

  bool _isLoadingUsers = false;
  bool get isLoadingUsers => _isLoadingUsers;

  String? _lastLoginError;
  String? get lastLoginError => _lastLoginError;
  String? _lastError;
  String? get lastError => _lastError;

  // ====================================================================
  // 杩炴帴鐘舵€?  // ====================================================================
  bool _isConnected = false;
  bool get isConnected => _isConnected;

  bool _isConnecting = false;
  bool get isConnecting => _isConnecting;

  String? _connectionError;
  String? get connectionError => _connectionError;

  // ====================================================================
  // 瑙掕壊鍒楄〃
  // ====================================================================
  List<Character> _characters = [];
  List<Character> get characters => _characters;

  bool _isLoadingCharacters = false;
  bool get isLoadingCharacters => _isLoadingCharacters;

  // ====================================================================
  // 褰撳墠鑱婂ぉ
  // ====================================================================
  Character? _currentCharacter;
  Character? get currentCharacter => _currentCharacter;

  List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  bool _isSending = false;
  bool get isSending => _isSending;

  String? _currentChatFile;
  String? get currentChatFile => _currentChatFile;

  // ====================================================================
  // 澶村儚缂撳瓨
  // ====================================================================
  final Map<String, Uint8List> _avatarBytesCache = {};

  /// 涓嬭浇骞剁紦瀛樿鑹插ご鍍忓瓧鑺傦紝杩斿洖 null 鍒欒〃绀哄け璐
  Future<Uint8List?> fetchAvatarBytes(String? avatarUrl) async {
    if (avatarUrl == null || avatarUrl.isEmpty) return null;
    if (_avatarBytesCache.containsKey(avatarUrl)) {
      return _avatarBytesCache[avatarUrl];
    }
    if (_service == null) return null;
    final bytes = await _s.getAvatarImageBytes(avatarUrl);
    if (bytes != null) {
      _avatarBytesCache[avatarUrl] = bytes;
    }
    return bytes;
  }

  /// 鍘绘帀 .png 鍚庣紑锛堟湇鍔＄ API 镐唬绌跨敤锛
  static String stripPngSuffix(String url) {
    if (url.endsWith('.png')) {
      return url.substring(0, url.length - 4);
    }
    return url;
  }

  // ====================================================================
  // 鏈嶅姟瀹炰緥
  // ====================================================================
  SillyTavernService? _service;
  SillyTavernService? get service => _service;
  SillyTavernService get _s => _service!;

  // ====================================================================
  // 鐩存帴 AI API 閰嶇疆锛圓PP 鐩磋繛 LLM锛?  // ====================================================================
  DirectApiConfig _directApiConfig = DirectApiConfig();
  DirectApiConfig get directApiConfig => _directApiConfig;

  bool _useDirectApi = false;
  bool get useDirectApi => _useDirectApi;

  DirectApiService? _directApiService;
  DirectApiService? get directApiService => _directApiService;

  // ====================================================================
  // 鍒濆鍖?  // ====================================================================

  /// 鍔犺浇鐩存帴 API 閰嶇疆
  Future<void> _loadDirectApiConfig() async {
    final prefs = await SharedPreferences.getInstance();
    _useDirectApi = prefs.getBool('direct_api_enabled') ?? false;
    final jsonStr = prefs.getString('direct_api_config');
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final json = jsonDecode(jsonStr) as Map<String, dynamic>;
        _directApiConfig = DirectApiConfig.fromJson(json);
      } catch (_) {
        _directApiConfig = DirectApiConfig();
      }
    }
    _initDirectApiIfNeeded();
  }

  /// 淇濆瓨鐩存帴 API 閰嶇疆
  Future<void> saveDirectApiConfig(DirectApiConfig config,
      {bool enabled = false}) async {
    _directApiConfig = config;
    _useDirectApi = enabled;
    _initDirectApiIfNeeded();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('direct_api_enabled', enabled);
    await prefs.setString('direct_api_config', jsonEncode(config.toJson()));
    notifyListeners();
  }

  /// 鍒囨崲鏄惁浣跨敤鐩存帴 API
  Future<void> toggleDirectApi(bool value) async {
    _useDirectApi = value;
    _initDirectApiIfNeeded();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('direct_api_enabled', value);
    notifyListeners();
  }

  /// 鍒濆鍖?DirectApiService锛堝鏋滈厤缃湁鏁堬級
  void _initDirectApiIfNeeded() {
    _directApiService?.dispose();
    _directApiService = null;
    if (_useDirectApi && _directApiConfig.isValid) {
      _directApiService = DirectApiService(_directApiConfig);
    }
  }

  /// 閲婃斁 DirectApiService
  void _disposeDirectApi() {
    _directApiService?.dispose();
    _directApiService = null;
  }

  /// 浠庢湰鍦板瓨鍌ㄥ姞杞介厤缃?
  Future<void> loadConfig() async {
    await _loadDirectApiConfig();
    final prefs = await SharedPreferences.getInstance();
    final serverUrl = prefs.getString('server_url') ?? '';

    _config = ApiConfig(
      serverUrl: serverUrl,
    );
    _isConfigured = serverUrl.isNotEmpty;

    if (_isConfigured) {
      _service = SillyTavernService(_config);
    }

    notifyListeners();
  }

  /// 淇濆瓨閰嶇疆骞惰繛鎺?
  Future<bool> saveAndConnect(ApiConfig config) async {
    _config = config;
    _isConfigured = true;
    _connectionError = null;
    _lastLoginError = null;

    await _saveServerUrl(config);
    _service?.dispose();
    _service = SillyTavernService(_config);
    notifyListeners();

    // 杩炴帴骞跺垵濮嬪寲 session
    final connected = await connect();
    if (connected) {
      // 鑾峰彇鐢ㄦ埛鍒楄〃
      await loadUserList();
    }
    return connected;
  }

  /// 淇濆瓨鏈嶅姟鍣ㄥ湴鍧€锛堥€氱敤锛?
  Future<void> _saveServerUrl(ApiConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', config.serverUrl);
  }

  /// 澶氱敤鎴风櫥褰?
  Future<bool> multiUserLogin(String handle, String password) async {
    if (_service == null) return false;

    _isConnecting = true;
    _lastLoginError = null;
    notifyListeners();

    try {
      final success = await _s.login(handle, password);
      if (success) {
        _isConnected = true;
        _connectionError = null;
      }
      return success;
    } catch (e) {
      _lastLoginError = e.toString();
      return false;
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  /// 鍒涘缓鏂扮敤鎴凤紙闇€瑕佺鐞嗗憳鏉冮檺锛?
  Future<bool> createUser({
    required String handle,
    required String name,
    String password = '',
    bool isAdmin = false,
  }) async {
    if (_service == null) return false;

    _lastError = null;

    try {
      final ok = await _s.createUser(
        handle: handle,
        name: name,
        password: password,
        isAdmin: isAdmin,
      );
      if (!ok) _lastError = '鍒涘缓鐢ㄦ埛澶辫触';
      return ok;
    } catch (e) {
      _lastError = e.toString();
      return false;
    }
  }

    Future<void> loadUserList() async {
    if (_service == null) return;

    _isLoadingUsers = true;
    notifyListeners();

    try {
      _availableUsers = await _s.getUserList();
    } catch (e) {
      debugPrint('鑾峰彇鐢ㄦ埛鍒楄〃澶辫触: $e');
      _availableUsers = [];
    }

    _isLoadingUsers = false;
    notifyListeners();
  }

  /// 鐧诲嚭锛堝鐢ㄦ埛妯″紡锛?
  Future<void> logout() async {
    try {
      await _service?.logout();
    } catch (_) {}
    _isConnected = false;
    _availableUsers = [];
    _characters = [];
    _currentCharacter = null;
    _messages = [];
    notifyListeners();
  }

  /// 杩炴帴鏈嶅姟鍣?
  Future<bool> connect() async {
    if (_service == null) return false;

    _isConnecting = true;
    _connectionError = null;
    notifyListeners();

    try {
      _isConnected = await _s.checkConnection();
      if (_isConnected) {
        _connectionError = null;
        // 妫€鏌ユ湇鍔＄鐗堟湰
        final info = await _s.getServerInfo();
        debugPrint('SillyTavern 鏈嶅姟绔? $info');
      } else {
        _connectionError = '鏃犳硶杩炴帴鍒版湇鍔″櫒锛岃妫€鏌ュ湴鍧€鏄惁姝ｇ‘';
      }
    } catch (e) {
      _isConnected = false;
      _connectionError = '杩炴帴澶辫触: $e';
    }

    _isConnecting = false;
    notifyListeners();
    return _isConnected;
  }

  /// 鏂紑杩炴帴
  void disconnect() {
    _service?.dispose();
    _service = null;
    _isConnected = false;
    _availableUsers = [];
    _characters = [];
    _currentCharacter = null;
    _messages = [];
    _currentChatFile = null;
    notifyListeners();
  }

  // ====================================================================
  // 瑙掕壊鎿嶄綔
  // ====================================================================

  /// 鍔犺浇瑙掕壊鍒楄〃
  Future<void> loadCharacters() async {
    if (_service == null) return;

    _isLoadingCharacters = true;
    _connectionError = null;
    notifyListeners();

    try {
      _characters = await _s.getCharacters();
      if (_characters.isEmpty) {
        _connectionError = '鏈嶅姟鍣ㄤ笂娌℃湁鎵惧埌瑙掕壊';
      }
    } catch (e) {
      _connectionError = '鍔犺浇瑙掕壊澶辫触: $e';
      _characters = [];
    }

    _isLoadingCharacters = false;
    notifyListeners();
  }

  /// 鍒犻櫎瑙掕壊
  Future<bool> deleteCharacter(String avatarUrl) async {
    if (_service == null) return false;
    try {
      final success = await _s.deleteCharacter(avatarUrl);
      if (success) {
        _characters.removeWhere((c) => c.avatarUrl == avatarUrl);
        notifyListeners();
      }
      return success;
    } catch (e) {
      _connectionError = '鍒犻櫎瑙掕壊澶辫触: $e';
      notifyListeners();
      return false;
    }
  }

  /// 閫夋嫨瑙掕壊锛堝姞杞借亰澶╁巻鍙诧級
  Future<void> selectCharacter(Character character) async {
    _currentCharacter = character;
    _messages = [];
    _currentChatFile = null;
    notifyListeners();

    // 寮傛鍔犺浇鑱婂ぉ鍘嗗彶
    try {
      final rawUrl = character.avatarUrl;
      // SillyTavern 鑱婂ぉ API 闇€瑕佺殑鏄鑹插唴閮ㄦ枃浠跺悕锛堟棤 .png 鍚庣紭锛
final apiAvatarUrl = rawUrl != null ? AppProvider.stripPngSuffix(rawUrl) : null;
      if (apiAvatarUrl != null && apiAvatarUrl.isNotEmpty) {
        final chats = await _s.getChatList(apiAvatarUrl);
        if (chats.isNotEmpty) {
          // 鍙栨渶鏂扮殑鑱婂ぉ
          final latestChat = chats.first;
          final fileName = latestChat['file_name'] as String? ??
              latestChat['file_name']?.toString() ?? '';
          if (fileName.isNotEmpty) {
            _currentChatFile = fileName;
            final messages = await _s.getChatMessages(apiAvatarUrl, fileName);
            _messages = messages;
            notifyListeners();
          }
        }
      }
    } catch (e) {
      debugPrint('鍔犺浇鑱婂ぉ鍘嗗彶澶辫触: $e');
      // 涓嶉樆濉炵敤鎴凤紝璁╃敤鎴峰紑濮嬫柊瀵硅瘽
    }
  }

  /// 杩斿洖瑙掕壊鍒楄〃
  void backToCharacterList() {
    _currentCharacter = null;
    _messages = [];
    _currentChatFile = null;
    notifyListeners();
  }

  // ====================================================================
  // 鑱婂ぉ鎿嶄綔
  // ====================================================================

  /// 鍙戦€佹秷鎭?
  Future<void> sendMessage(String text) async {
    if (_currentCharacter == null || text.trim().isEmpty) return;

    final userMsg = ChatMessage(
      role: 'user',
      content: text.trim(),
      name: '我',
    );
    _messages.add(userMsg);
    _isSending = true;
    notifyListeners();

    try {
      // 鏋勫缓鍘嗗彶娑堟伅锛堜笉鍚垰娣诲姞鐨勮繖鏉★級
      final history = _messages.take(_messages.length - 1).toList();

      // 鍒ゆ柇浣跨敤鐩存帴 API 杩樻槸 SillyTavern 鍚庣
      if (_useDirectApi && _directApiService != null) {
        // ---- 鐩磋繛 LLM API 璺緞 ----
        final character = _currentCharacter!;

        // 鐢ㄨ鑹蹭俊鎭瀯寤虹郴缁熸彁绀鸿瘝
        final systemPrompt = _buildCharacterPrompt(character);

        final reply = await _directApiService!.sendMessage(
          history: history,
          userMessage: text.trim(),
          systemPrompt: systemPrompt,
        );

        _messages.add(ChatMessage(
          role: 'assistant',
          content: reply,
          name: character.name,
        ));
      } else if (_service != null) {
        // ---- 璧?SillyTavern 鍚庣璺緞 ----
        final charData = _currentCharacter!.originalData ??
            _currentCharacter!.toJson();

        final reply = await _s.sendMessage(
          history: history,
          userMessage: text.trim(),
          character: charData,
        );

        _messages.add(ChatMessage(
          role: 'assistant',
          content: reply,
          name: _currentCharacter!.name,
        ));

        // 鑷姩淇濆瓨鑱婂ぉ鍒版湇鍔＄
        await _saveCurrentChat();
      } else {
        throw Exception('鏈厤缃换浣?AI 鍚庣');
      }
    } catch (e) {
      _messages.add(ChatMessage(
        role: 'system',
        content: '鈿狅笍 鍥炲澶辫触: $e',
      ));
    }

    _isSending = false;
    notifyListeners();
  }

  /// 浣跨敤瑙掕壊淇℃伅鏋勫缓绯荤粺鎻愮ず璇嶏紙鐢ㄤ簬鐩磋繛 API锛?
  String _buildCharacterPrompt(Character character) {
    final parts = <String>[];
    parts.add('浣犵幇鍦ㄦ壆婕斾互涓嬭鑹诧紝璇蜂弗鏍间繚鎸佽鑹茶瀹氾紝鐢ㄨ瑙掕壊鐨勮姘斿拰椋庢牸鍥炲銆');
    parts.add('');
    parts.add('=== 瑙掕壊璁惧畾 ===');
    parts.add('鍚嶇О: ${character.name}');

    if (character.description?.isNotEmpty == true) {
      parts.add('鎻忚堪: ${character.description}');
    }
    if (character.personality?.isNotEmpty == true) {
      parts.add('鎬ф牸: ${character.personality}');
    }
    if (character.scenario?.isNotEmpty == true) {
      parts.add('鍦烘櫙: ${character.scenario}');
    }
    if (character.greeting?.isNotEmpty == true) {
      parts.add('寮€鍦虹櫧: ${character.greeting}');
    }
    if (character.firstMessage?.isNotEmpty == true) {
      parts.add('绗竴鏉℃秷鎭? ${character.firstMessage}');
    }

    parts.add('');
    parts.add('濮嬬粓浠ヨ鑹茬殑韬唤鍥炲锛屼笉瑕佽烦鍑鸿鑹茶瀹氥€');

    return parts.join('\n');
  }

  /// 淇濆瓨褰撳墠鑱婂ぉ鍒版湇鍔＄
  Future<void> _saveCurrentChat() async {
    if (_service == null || _currentCharacter == null) return;
    try {
      // 鑱婂ぉ API 闇€瑕佺殑鏄鑹插唴閮ㄦ枃浠跺悕锛堟棤 .png 鍚庣紭锛
final rawUrl = _currentCharacter!.avatarUrl;
      final avatarUrl = rawUrl != null ? AppProvider.stripPngSuffix(rawUrl) : 'none';
      final characterName = _currentCharacter!.name;

      // 鐢熸垚鎴栧鐢ㄨ亰澶╂枃浠跺悕
      final fileName = _currentChatFile ??
          '$characterName - ${DateTime.now().toIso8601String().replaceAll(':', 'h')}m'
              .replaceAll(RegExp(r'[^\w\s\-@\.]'), '');

      await _s.saveChat(
        characterName: characterName,
        fileName: fileName,
        messages: _messages.where((m) => m.role != 'system').toList(),
        avatarUrl: avatarUrl,
      );

      _currentChatFile ??= fileName;
    } catch (e) {
      debugPrint('淇濆瓨鑱婂ぉ澶辫触: $e');
    }
  }

  // ====================================================================
  // AI 鍚庣鎿嶄綔锛堝凡搴熷純锛屼繚鐣欎负绌轰互鍏煎鏃т唬鐮侊級
  // 鐜板湪浣跨敤 [useDirectApi] / [directApiConfig] 浠ｆ浛
  // ====================================================================
  // AI 后端操作：通过 SillyTavern 服务端切换
  // ====================================================================

  List<Map<String, dynamic>> _backends = [];
  List<Map<String, dynamic>> get backends => _backends;

  bool _isLoadingBackends = false;
  bool get isLoadingBackends => _isLoadingBackends;

  String? _currentBackendName;
  String? get currentBackendName => _currentBackendName;

  /// 加载 AI 后端列表（从 SillyTavern 服务端获取）
  Future<void> loadBackends() async {
    if (_service == null) return;
    _isLoadingBackends = true;
    notifyListeners();
    try {
      _backends = await _s.getBackends();
    } catch (e) {
      _backends = [];
      debugPrint('加载后端列表失败: $e');
    }
    _isLoadingBackends = false;
    notifyListeners();
  }

  /// 切换 AI 后端
  Future<bool> switchBackend(String backendId, {String? model}) async {
    if (_service == null) return false;
    try {
      final success = await _s.setBackend(backendId, model: model);
      if (success) {
        _currentBackendName = backendId;
        notifyListeners();
      }
      return success;
    } catch (e) {
      debugPrint('切换后端失败: $e');
      return false;
    }
  }



  // ====================================================================
  // 角色导入/创建操作
  // ====================================================================

  /// 导入角色文件（PNG/JSON）
  Future<Map<String, dynamic>?> importCharacterFile(
      Uint8List fileBytes, String fileName) async {
    if (_service == null) return {'ok': false, 'error': '未连接服务端'};
    try {
      final result = await _s.importCharacterFile(fileBytes, fileName);
      return result;
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  /// 导入角色数据（JSON 内容）
  Future<Map<String, dynamic>?> importCharacterData(
      Map<String, dynamic> charData) async {
    if (_service == null) return {'ok': false, 'error': '未连接服务端'};
    try {
      final result = await _s.importCharacterData(charData);
      return result;
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  /// 创建角色
  Future<Map<String, dynamic>?> createCharacter(
      Map<String, dynamic> data, {Uint8List? avatarFile}) async {
    if (_service == null) return {'ok': false, 'error': '未连接服务端'};
    try {
      final result = await _s.createCharacter(data, avatarFile: avatarFile);
      return result;
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  /// 编辑角色
  Future<Map<String, dynamic>?> editCharacter(
      String avatarUrl, Map<String, dynamic> data, {Uint8List? avatarFile}) async {
    if (_service == null) return {'ok': false, 'error': '未连接服务端'};
    try {
      final result = await _s.editCharacter(avatarUrl, data, avatarFile: avatarFile);
      return result;
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }
}

/// 登录用户信息
