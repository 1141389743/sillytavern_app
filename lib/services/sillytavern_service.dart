import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/character.dart';
import '../models/chat_message.dart';

/// 浼氳瘽鐘舵€侊細缁存姢 cookies 鍜?CSRF token
class _SessionState {
  String csrfToken = '';
  List<Cookie> cookies = [];
  String? currentHandle;
}

/// SillyTavern 1.18.0 API 鏈嶅姟灞?///
/// 澶氱敤鎴锋ā寮忥紙enableUserAccounts: true锛?///   - GET /csrf-token 鈫?CSRF token + session cookie
///   - POST /api/users/login锛坽handle, password}锛夆啋 璁よ瘉鐢ㄦ埛鍒?session
///   - 鍚庣画璇锋眰鎼哄甫 X-CSRF-Token + session cookie锛堝惈鐢ㄦ埛涓婁笅鏂囷級
///
/// 娉ㄦ剰锛氭墍鏈?API 绔偣鍧囦负 POST锛堝寘鎷鑹插垪琛級
class SillyTavernService {
  final ApiConfig _config;
  late final http.Client _client;
  final _session = _SessionState();
  bool _initialized = false;
  bool _loggedIn = false;

  SillyTavernService(this._config) {
    _client = http.Client();
  }

  /// 鑾峰彇 base URL
  String get _baseUrl => _config.baseUrl;

  /// 鏄惁宸茬櫥褰曪紙澶氱敤鎴锋ā寮忥級
  bool get isLoggedIn => _loggedIn;

  /// 褰撳墠鐧诲綍鐢ㄦ埛 handle
  String? get currentUserHandle => _session.currentHandle;

  /// 鍏抽棴 HTTP 瀹㈡埛绔?
  void dispose() {
    _client.close();
  }

  // ====================================================================
  // 杩炴帴鍒濆鍖栵紙鑾峰彇 CSRF token + session cookie锛?  // ====================================================================

  /// 鍒濆鍖栦細璇濓細鑾峰彇 CSRF token 骞跺缓绔?session
  /// 鍦ㄥ鐢ㄦ埛妯″紡涓嬶紝涓嶅甫 Basic Auth锛汢asic Auth 妯″紡甯?Basic Auth
  Future<bool> _initSession() async {
    try {
      final url = Uri.parse('$_baseUrl/csrf-token');
      final response = await _client
          .get(url)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return false;

      // 瑙ｆ瀽 CSRF token
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      _session.csrfToken = data['token'] as String;

      // 鎻愬彇 session cookies
      _extractCookies(response);

      _initialized = true;
      return true;
    } catch (_) {
      _initialized = false;
      return false;
    }
  }

  /// 浠庡搷搴斾腑鎻愬彇 Set-Cookie
  void _extractCookies(http.Response response) {
    final setCookieHeaders = response.headers['set-cookie'];
    if (setCookieHeaders != null) {
      // 鍙湁鍦ㄧ湡姝ｆ敹鍒?Set-Cookie 鏃舵墠鏇挎崲 cookies
      // 閬垮厤 checkConnection() 鍏堝垱寤?session 鍚庯紝_initSession() 鍐嶆璇锋眰
      // 浣嗘湇鍔＄鍥?cookie 宸插瓨鍦ㄨ€屼笉鍙?Set-Cookie锛屽鑷?cookies 琚竻绌?      _session.cookies = [];
      final cookieParts = setCookieHeaders.split(',');
      for (final part in cookieParts) {
        final trimmed = part.trim();
        final semicolonIdx = trimmed.indexOf(';');
        final cookieStr = semicolonIdx >= 0
            ? trimmed.substring(0, semicolonIdx)
            : trimmed;
        final eqIdx = cookieStr.indexOf('=');
        if (eqIdx >= 0) {
          _session.cookies
              .add(Cookie(cookieStr.substring(0, eqIdx), cookieStr.substring(eqIdx + 1)));
        }
      }
    }
  }

  /// 鏋勫缓瀹屾暣璇锋眰澶达紙CSRF Token + Content-Type + Cookies + 鍙€夌殑 Basic Auth锛?
  Map<String, String> _buildHeaders() {
    final headers = _buildBaseHeaders();
    headers['Content-Type'] = 'application/json';
    return headers;
  }

  /// 鏋勫缓璇锋眰澶达紙涓嶅惈 Content-Type锛屼緵 multipart 璇锋眰浣跨敤锛?  /// Dart http 鍖呯殑 MultipartRequest.finalize() 浼氳嚜鍔ㄨ缃纭殑
  /// multipart/form-data Content-Type锛屾墜鍔ㄨ缃細鍐茬獊
  Map<String, String> _buildMultipartHeaders() {
    return _buildBaseHeaders();
  }

  /// 鍏变韩鍩虹璇锋眰澶达紙CSRF Token + Cookies锛?
  Map<String, String> _buildBaseHeaders() {
    final headers = <String, String>{};
    if (_session.csrfToken.isNotEmpty) {
      headers['X-CSRF-Token'] = _session.csrfToken;
    }
    if (_session.cookies.isNotEmpty) {
      headers['Cookie'] = _session.cookies
          .map((c) => '${c.name}=${c.value}')
          .join('; ');
    }
    return headers;
  }

  /// 纭繚浼氳瘽宸插垵濮嬪寲
  Future<void> _ensureSession() async {
    if (!_initialized) {
      final ok = await _initSession();
      if (!ok) {
        throw SillyTavernException('鏃犳硶杩炴帴鏈嶅姟鍣紝璇锋鏌ユ湇鍔″櫒鍦板潃');
      }
    }
  }

  // ====================================================================
  // 澶氱敤鎴风櫥褰?鐧诲嚭
  // ====================================================================

  /// 鑾峰彇宸插惎鐢ㄧ殑鐢ㄦ埛鍒楄〃锛堝鐢ㄦ埛妯″紡锛?  /// POST /api/users/list  鈫?杩斿洖 [{handle, name, password, avatar}]
  Future<List<LoginUserInfo>> getUserList() async {
    try {
      await _ensureSession();

      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/users/list'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List;
        return data
            .map((e) => LoginUserInfo.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鑾峰彇鐢ㄦ埛鍒楄〃澶辫触: $e');
    }
  }

  /// 澶氱敤鎴风櫥褰?  /// POST /api/users/login body: {handle, password} 鈫?{handle}
  /// 鎴愬姛鍚庯紝session 涓細淇濆瓨褰撳墠鐢ㄦ埛 identity
  Future<bool> login(String handle, String password) async {
    try {
      await _ensureSession();

      final body = jsonEncode({
        'handle': handle,
        'password': password,
      });
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/users/login'),
            headers: _buildHeaders(),
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        // 鐧诲綍鎴愬姛鍚庢湇鍔＄鍙兘鏇存柊 session cookie
        _extractCookies(response);
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _session.currentHandle = data['handle'] as String?;
        _loggedIn = true;
        return true;
      }

      // 瑙ｆ瀽閿欒淇℃伅
      if (response.body.isNotEmpty) {
        try {
          final err = jsonDecode(response.body) as Map<String, dynamic>;
          final errorMsg = err['error'] as String? ?? '鐧诲綍澶辫触';
          throw SillyTavernException(errorMsg);
        } catch (_) {}
      }
      return false;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鐧诲綍澶辫触: $e');
    }
  }

  /// 鐧诲嚭
  /// POST /api/users/logout  鈫?娓呴櫎鏈嶅姟绔?session
  Future<bool> logout() async {
    try {
      if (!_initialized) return true;

      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/users/logout'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 10));

      _session.currentHandle = null;
      _loggedIn = false;
      return response.statusCode == 204;
    } catch (e) {
      debugPrint('鐧诲嚭澶辫触: $e');
      _session.currentHandle = null;
      _loggedIn = false;
      return false;
    }
  }

  /// 鍒涘缓鏂扮敤鎴凤紙闇€瑕佺鐞嗗憳鏉冮檺锛?  /// POST /api/users/create  鈫? {handle, name, password, admin}
  Future<bool> createUser({
    required String handle,
    required String name,
    String password = '',
    bool isAdmin = false,
  }) async {
    http.Response? response;
    try {
      await _ensureSession();

      final body = jsonEncode({
        'handle': handle,
        'name': name,
        'password': password,
        'admin': isAdmin,
      });

      response = await _client
          .post(
            Uri.parse('$_baseUrl/api/users/create'),
            headers: _buildHeaders(),
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return true;
      }

      // 瑙ｆ瀽鏈嶅姟绔敊璇俊鎭?
      if (response.body.isNotEmpty) {
        try {
          final err = jsonDecode(response.body) as Map<String, dynamic>;
          final errorMsg =
              err['error'] as String? ?? '鍒涘缓鐢ㄦ埛澶辫触 (${response.statusCode})';
          // 鐢?SillyTavernException 浼犻€掗敊璇紝璁╁灞?catch 鎹曡幏
          throw SillyTavernException(errorMsg);
        } on FormatException {
// JSON 瑙ｆ瀽澶辫触锛屽拷鐣?
        }
      }
      return false;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鍒涘缓鐢ㄦ埛澶辫触: $e');
    }
  }

  /// 鑾峰彇褰撳墠鐧诲綍鐢ㄦ埛淇℃伅
  /// GET /api/users/me 鈫?{handle, name, avatar, admin, password, created}

    Future<Map<String, dynamic>?> getCurrentUser() async {
    try {
      await _ensureSession();

      final response = await _client
          .get(
            Uri.parse('$_baseUrl/api/users/me'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      debugPrint('鑾峰彇鐢ㄦ埛淇℃伅澶辫触: $e');
      return null;
    }
  }

  // ====================================================================
  // 杩炴帴鐘舵€佹娴?  // ====================================================================

  /// 妫€娴嬫湇鍔″櫒鏄惁鍙揪
  /// 澶氱敤鎴锋ā寮忎笅鏃犻渶 Basic Auth
  Future<bool> checkConnection() async {
    try {
      // 澶氱敤鎴锋ā寮忎笅 /csrf-token 鏄叕寮€绔偣锛堣繑鍥?200锛夛紝/version 杩斿洖 403
      final url = Uri.parse('$_baseUrl/csrf-token');
      final response = await _client
          .get(url)
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 鑾峰彇鏈嶅姟绔増鏈俊鎭?
  Future<Map<String, dynamic>?> getServerInfo() async {
    try {
      final url = Uri.parse('$_baseUrl/version');
      final response = await _client
          .get(url)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ====================================================================
  // 瑙掕壊鎺ュ彛
  // ====================================================================

  /// 鑾峰彇鎵€鏈夎鑹诧紙SillyTavern 1.18: POST /api/characters/all锛?
  Future<List<Character>> getCharacters() async {
    try {
      await _ensureSession();

      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/characters/all'),
            headers: _buildHeaders(),
            body: '{}',
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List) {
          return Character.fromList(data);
        } else if (data is Map<String, dynamic>) {
          return Character.fromApiResponse(data);
        }
      }
      return [];
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鑾峰彇瑙掕壊鍒楄〃澶辫触: $e');
    }
  }

  /// 鑾峰彇瑙掕壊澶村儚 URL
  /// SillyTavern 1.18: GET /characters/{avatarName}.png 锛堟棤 /api/ 鍓嶇紑锛?
  String? getCharacterAvatarUrl(String? avatarUrl) {
    if (avatarUrl == null || avatarUrl.isEmpty) return null;
    if (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://')) {
      return avatarUrl;
    }
    // 纭繚 URL 浠?.png 缁撳熬锛岀鍚堟湇鍔＄鏂囦欢璺緞鏍煎紡
    final name = avatarUrl.endsWith('.png') ? avatarUrl : '$avatarUrl.png';
    return '$_baseUrl/characters/$name';
  }

  /// 鐢ㄥ凡璁よ瘉鐨?
  Future<Uint8List?> getAvatarImageBytes(String? avatarUrl) async {
    final url = getCharacterAvatarUrl(avatarUrl);
    if (url == null) return null;
    try {
      await _ensureSession();
      final response = await _client
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  // ====================================================================
  // 鑱婂ぉ鎺ュ彛
  // ====================================================================

  /// 鍒犻櫎瑙掕壊
  /// POST /api/characters/delete body: {"avatar_url":"瑙掕壊鍚?png"}
  Future<bool> deleteCharacter(String avatarUrl) async {
    try {
      await _ensureSession();

      final body = jsonEncode({'avatar_url': avatarUrl});
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/characters/delete'),
            headers: _buildHeaders(),
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      return response.statusCode == 200;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鍒犻櫎瑙掕壊澶辫触: $e');
    }
  }

  /// 鑾峰彇瑙掕壊鐨勮亰澶╁垪琛?  /// POST /api/characters/chats body: {"avatar_url":"瑙掕壊鍚?png"}
  Future<List<Map<String, dynamic>>> getChatList(String avatarUrl) async {
    try {
      await _ensureSession();

      final body = jsonEncode({'avatar_url': avatarUrl});
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/characters/chats'),
            headers: _buildHeaders(),
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List) {
          return data.cast<Map<String, dynamic>>();
        }
      }
      return [];
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鑾峰彇鑱婂ぉ鍒楄〃澶辫触: $e');
    }
  }

  /// 鑾峰彇鑱婂ぉ鍘嗗彶娑堟伅
  /// POST /api/chats/get body: {"avatar_url":"瑙掕壊鍚?png","file_name":"鏂囦欢鍚?}
  Future<List<ChatMessage>> getChatMessages(
      String avatarUrl, String fileName) async {
    try {
      await _ensureSession();

      final body = jsonEncode({
        'avatar_url': avatarUrl,
        'file_name': fileName,
      });
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/chats/get'),
            headers: _buildHeaders(),
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List) {
          return data
              .map((e) => ChatMessage.fromSillyTavernJson(
                  e as Map<String, dynamic>))
              .toList();
        }
      }
      return [];
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鑾峰彇鑱婂ぉ鍘嗗彶澶辫触: $e');
    }
  }

  /// 淇濆瓨鑱婂ぉ鍒版湇鍔＄
  /// POST /api/chats/save body: {ch_name, file_name, chat: [...], avatar_url}
  Future<bool> saveChat({
    required String characterName,
    required String fileName,
    required List<ChatMessage> messages,
    required String avatarUrl,
  }) async {
    try {
      await _ensureSession();

      final chatData = messages
          .map((m) => m.toSillyTavernJson())
          .toList();

      final body = jsonEncode({
        'ch_name': characterName,
        'file_name': fileName,
        'chat': chatData,
        'avatar_url': avatarUrl,
      });

      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/chats/save'),
            headers: _buildHeaders(),
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      return response.statusCode == 200;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('淇濆瓨鑱婂ぉ澶辫触: $e');
    }
  }

  // ====================================================================
  // AI 鐢熸垚鎺ュ彛锛圫illyTavern 1.18: /api/backends/chat-completions/generate锛?  // ====================================================================

  /// 鍙戦€佹秷鎭苟鑾峰彇 AI 鍥炲锛堥潪娴佸紡锛?  /// POST /api/backends/chat-completions/generate
  ///
  /// 鍙戦€佹秷鎭悗锛孲illyTavern 鏈嶅姟绔細浣跨敤宸查厤缃殑 AI 鍚庣鐢熸垚鍥炲锛?  /// 杩斿洖 OpenAI 鍏煎鏍煎紡鐨勫搷搴斻€?  ///
  /// [character] 涓哄綋鍓嶈鑹插璞★紝鐢ㄤ簬浼犲叆瑙掕壊涓婁笅鏂囥€?  /// [overrideParams] 鍙€夛紝瑕嗙洊 SillyTavern 鐨勯粯璁ょ敓鎴愬弬鏁般€?
  Future<String> sendMessage({
    required List<ChatMessage> history,
    required String userMessage,
    Map<String, dynamic>? character,
    Map<String, dynamic>? overrideParams,
  }) async {
    try {
      await _ensureSession();

      // 鏋勫缓 OpenAI 鍏煎鐨勬秷鎭暟缁?
      final messages = <Map<String, dynamic>>[
        if (history.isNotEmpty)
          ...history.map((m) => m.toApiJson()),
        {'role': 'user', 'content': userMessage},
      ];

      final body = jsonEncode({
        'messages': messages,
        if (character != null) 'char': character,
        if (overrideParams != null) ...overrideParams,
      });

      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/backends/chat-completions/generate'),
            headers: _buildHeaders(),
            body: body,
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
        // 灏濊瘯鐩存帴鑾峰彇 message 瀛楁
        if (data['message'] != null) {
          return data['message'].toString();
        }
        return '锛堟棤鍥炲锛';
      } else {
        final errBody = response.body.isNotEmpty ? response.body : '鏈煡閿欒';
        throw SillyTavernException('API璇锋眰澶辫触: ${response.statusCode} $errBody');
      }
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鍙戦€佹秷鎭け璐? $e');
    }
  }

  /// 娴佸紡鍙戦€佹秷鎭?(SSE)
  Stream<String> sendMessageStream({
    required List<ChatMessage> history,
    required String userMessage,
    Map<String, dynamic>? character,
    Map<String, dynamic>? overrideParams,
  }) async* {
    try {
      await _ensureSession();

      final messages = <Map<String, dynamic>>[
        if (history.isNotEmpty)
          ...history.map((m) => m.toApiJson()),
        {'role': 'user', 'content': userMessage},
      ];

      final body = jsonEncode({
        'messages': messages,
        'stream': true,
        if (character != null) 'char': character,
        if (overrideParams != null) ...overrideParams,
      });

      final request = http.Request(
        'POST',
        Uri.parse('$_baseUrl/api/backends/chat-completions/generate'),
      );
      request.headers.addAll(_buildHeaders());
      request.body = body;

      final streamedResponse =
          await _client.send(request).timeout(const Duration(seconds: 60));

      if (streamedResponse.statusCode == 200) {
        await for (final chunk
            in streamedResponse.stream.transform(utf8.decoder)) {
          // 澶勭悊 SSE 鏁版嵁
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
                // 璺宠繃鏃犳硶瑙ｆ瀽鐨勬暟鎹潡
              }
            }
          }
        }
      } else {
        throw SillyTavernException(
            '娴佸紡璇锋眰澶辫触: ${streamedResponse.statusCode}');
      }
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('娴佸紡鍙戦€佹秷鎭け璐? $e');
    }
  }

  /// 鍒犻櫎鑱婂ぉ鍘嗗彶
  /// POST /api/chats/delete body: {avatar_url, chatfile?}
  Future<bool> deleteChat(String avatarUrl, String chatfile) async {
    try {
      await _ensureSession();

      final body = jsonEncode({
        'avatar_url': avatarUrl,
        'chatfile': chatfile,
      });
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/chats/delete'),
            headers: _buildHeaders(),
            body: body,
          )
          .timeout(const Duration(seconds: 15));
      return response.statusCode == 200;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鍒犻櫎鑱婂ぉ澶辫触: $e');
    }
  }

  // ====================================================================
  // AI 后端接口——通过用户 settings 读取/切换后端
  // ====================================================================

  /// 获取已配置的 AI 后端列表
  /// 从 POST /api/settings/get 解析 main_api 字段
  /// SillyTavern 没有独立的 /api/backends/ 端点
  Future<List<Map<String, dynamic>>> getBackends() async {
    try {
      await _ensureSession();
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/api/settings/get'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final settingsStr = data['settings'] as String?;
        String currentBackend = 'openai'; // 默认
        if (settingsStr != null) {
          try {
            final settings = jsonDecode(settingsStr) as Map<String, dynamic>;
            currentBackend = settings['main_api'] as String? ?? 'openai';
          } catch (_) {}
        }

        return [
          {'id': 'openai', 'name': 'OpenAI', 'active': currentBackend == 'openai'},
          {'id': 'kobold', 'name': 'KoboldAI', 'active': currentBackend == 'kobold'},
          {'id': 'novel', 'name': 'NovelAI', 'active': currentBackend == 'novel'},
          {'id': 'textgenerationwebui', 'name': 'TextGen WebUI', 'active': currentBackend == 'textgenerationwebui'},
          {'id': 'claude', 'name': 'Claude', 'active': currentBackend == 'claude'},
          {'id': 'chat-completions', 'name': 'Chat Completions', 'active': currentBackend == 'chat-completions'},
        ];
      }
      // 如果会话过期(401)，尝试刷新 session 后重试
      if (response.statusCode == 401) {
        _initialized = false;
        await _ensureSession();
        // 重试
        final retryResponse = await _client
            .post(
              Uri.parse('$_baseUrl/api/settings/get'),
              headers: _buildHeaders(),
            )
            .timeout(const Duration(seconds: 10));
        if (retryResponse.statusCode == 200) {
          // 复制相同的解析逻辑
          final retryData = jsonDecode(retryResponse.body) as Map<String, dynamic>;
          final retrySettingsStr = retryData['settings'] as String?;
          String retryBackend = 'openai';
          if (retrySettingsStr != null) {
            try {
              final retrySettings = jsonDecode(retrySettingsStr) as Map<String, dynamic>;
              retryBackend = retrySettings['main_api'] as String? ?? 'openai';
            } catch (_) {}
          }
          return [
            {'id': 'openai', 'name': 'OpenAI', 'active': retryBackend == 'openai'},
            {'id': 'kobold', 'name': 'KoboldAI', 'active': retryBackend == 'kobold'},
            {'id': 'novel', 'name': 'NovelAI', 'active': retryBackend == 'novel'},
            {'id': 'textgenerationwebui', 'name': 'TextGen WebUI', 'active': retryBackend == 'textgenerationwebui'},
            {'id': 'claude', 'name': 'Claude', 'active': retryBackend == 'claude'},
            {'id': 'chat-completions', 'name': 'Chat Completions', 'active': retryBackend == 'chat-completions'},
          ];
        }
      }
      return [];
    } catch (e) {
      debugPrint('获取后端列表失败: $e');
      return [];
    }
  }

  /// 切换 AI 后端
  /// 通过 POST /api/settings/get → 改 main_api → POST /api/settings/save
  /// SillyTavern 没有独立的 /api/backends/set-backend 端点
  Future<bool> setBackend(String backendId, {String? model}) async {
    try {
      await _ensureSession();

      // 1. 读取当前 settings
      final getResponse = await _client
          .post(
            Uri.parse('$_baseUrl/api/settings/get'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 10));

      if (getResponse.statusCode != 200) return false;

      final getData = jsonDecode(getResponse.body) as Map<String, dynamic>;
      final settingsStr = getData['settings'] as String?;
      if (settingsStr == null) return false;

      // 2. 修改 main_api
      final settings = jsonDecode(settingsStr) as Map<String, dynamic>;
      settings['main_api'] = backendId;

      // 3. 保存 settings
      final saveResponse = await _client
          .post(
            Uri.parse('$_baseUrl/api/settings/save'),
            headers: _buildHeaders(),
            body: jsonEncode(settings),
          )
          .timeout(const Duration(seconds: 10));

      return saveResponse.statusCode == 200;
    } catch (e) {
      debugPrint('切换后端失败: $e');
      return false;
    }
  }

  // ====================================================================
  // 瑙掕壊瀵煎叆/鍒涘缓鎺ュ彛
  // ====================================================================

  /// 瀵煎叆瑙掕壊锛堟枃浠朵笂浼犳柟寮忥級
  /// POST /api/characters/import multipart/form-data
  /// 涓婁紶鍘熷 PNG/JSON 鏂囦欢锛岃鏈嶅姟绔В鏋?  /// 鏈嶅姟绔?multer 鍗曟枃浠跺瓧娈靛悕涓?'avatar'锛岄渶瑕佸悓鏃舵惡甯?file_type 瀛楁
  Future<Map<String, dynamic>?> importCharacterFile(
      Uint8List fileBytes, String fileName) async {
    try {
      await _ensureSession();

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/api/characters/import'),
      );
      request.headers.addAll(_buildMultipartHeaders());
      // 鏈嶅姟绔?multer.single('avatar') 闇€瑕佸瓧娈靛悕 'avatar'
      request.files.add(
        http.MultipartFile.fromBytes('avatar', fileBytes,
            filename: fileName),
      );
      // 鏈嶅姟绔渶瑕?file_type 鏉ョ‘瀹氬鍏ユ牸寮?
      final ext = fileName.toLowerCase().split('.').last;
      final fileType = (ext == 'json' || ext == 'png') ? ext : 'png';
      request.fields['file_type'] = fileType;

      final streamedResponse = await request.send().timeout(
            const Duration(seconds: 30),
          );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        return {'ok': true, ...decoded};
      }
      debugPrint('瀵煎叆澶辫触: status=${response.statusCode} body=${response.body}');
      return null;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('瀵煎叆瑙掕壊澶辫触: $e');
    }
  }

  /// 浠庤В鏋愬悗鐨?JSON 鏁版嵁瀵煎叆瑙掕壊锛堝鐢級
  /// POST /api/characters/import multipart/form-data
  ///
  /// 鏈嶅姟绔?/api/characters/import 瑕佹眰:
  /// 1. request.file锛坢ulter 瀛楁鍚?'avatar'锛?  /// 2. request.body.file_type锛?json' / 'png' 绛夛級
  ///
  /// 鍥犳闇€瑕佸皢 JSON charData 搴忓垪鍖栦负鏂囦欢瀛楄妭锛屼互鏂囦欢褰㈠紡涓婁紶銆?
  Future<Map<String, dynamic>?> importCharacterData(
      Map<String, dynamic> charData) async {
    try {
      await _ensureSession();

      // 灏?JSON 搴忓垪鍖栦负瀛楄妭锛屼吉瑁呬负 .json 鏂囦欢涓婁紶
      final jsonString = jsonEncode(charData);
      final jsonBytes = utf8.encode(jsonString);

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/api/characters/import'),
      );
      request.headers.addAll(_buildMultipartHeaders());
      // 鏈嶅姟绔?multer.single('avatar') 闇€瑕佸瓧娈靛悕 'avatar'
      request.files.add(
        http.MultipartFile.fromBytes(
          'avatar',
          jsonBytes,
          filename: 'character.json',
        ),
      );
      // 鏈嶅姟绔渶瑕?file_type 鏉ヨ皟鐢ㄦ纭殑瀵煎叆鍑芥暟
      request.fields['file_type'] = 'json';

      final streamedResponse = await request.send().timeout(
            const Duration(seconds: 15),
          );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        return {'ok': true, ...decoded};
      }
      debugPrint('importCharacterData 澶辫触: status=${response.statusCode} body=${response.body}');
      return null;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('瀵煎叆瑙掕壊澶辫触: $e');
    }
  }

  /// 鍒涘缓鏂拌鑹?  /// POST /api/characters/create
  /// 鏈嶅姟绔叏灞€ multer锛屽繀椤讳娇鐢?multipart/form-data 鏍煎紡
  Future<Map<String, dynamic>?> createCharacter(
      Map<String, dynamic> charData, {Uint8List? avatarFile, String? avatarFileName}) async {
    try {
      await _ensureSession();

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/api/characters/create'),
      );
      request.headers.addAll(_buildMultipartHeaders());
      // 灏嗘墍鏈夊瓧绗︽暟鎹綔涓鸿〃鍗曞瓧娈靛彂閫?
      for (final entry in charData.entries) {
        if (entry.value != null) {
          request.fields[entry.key] = entry.value.toString();
        }
      }
      // 濡傛灉鏈夊ご鍍忔枃浠讹紝闅忚〃鍗曚竴璧蜂笂浼?
      if (avatarFile != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'avatar',
            avatarFile,
            filename: avatarFileName ?? 'avatar.png',
          ),
        );
      }

      final streamedResponse = await request.send().timeout(
            const Duration(seconds: 30),
          );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        // 鏈嶅姟绔繑鍥炵殑鏄ご鍍忔枃浠跺悕锛堢函鏂囨湰锛夛紝渚嬪 response.body = '13.png'
        // 鏈夋椂浼氫互 JSON 瀛楃涓茶繑鍥烇紙甯﹀紩鍙凤級锛屾湁鏃舵槸绾枃鏈?        // 缁熶竴澶勭悊锛氬皾璇?JSON 瑙ｆ瀽锛屽け璐ユ椂鐩存帴鐢ㄥ師濮?body
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            return {'ok': true, ...decoded};
          }
          if (decoded is String) {
            return {'ok': true, 'avatar_name': decoded};
          }
        } catch (_) {
          // JSON 瑙ｆ瀽澶辫触 -> 璇存槑鏄函鏂囨湰锛岀洿鎺ョ敤 body
        }
        return {'ok': true, 'avatar_name': response.body.trim()};
      }
      return null;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('鍒涘缓瑙掕壊澶辫触: $e');
    }
  }

  /// 缂栬緫瑙掕壊
  /// POST /api/characters/edit multipart/form-data
  ///
  /// [internalFileName] 瑙掕壊鐨勫唴閮ㄦ枃浠跺悕锛坅vatarUrl 鍘绘帀 .png 鍚庣紑锛夈€?  /// [charData] 瑙掕壊鍏ㄩ儴瀛楁锛屽繀椤诲寘鍚?'ch_name'銆?  /// [avatarFile] 鍙€夛紝鏂板ご鍍忔枃浠跺瓧鑺傘€?  /// [avatarFileName] 鍙€夛紝鏂板ご鍍忔枃浠跺悕銆?
  Future<Map<String, dynamic>?> editCharacter(
    String internalFileName,
    Map<String, dynamic> charData, {
    Uint8List? avatarFile,
    String? avatarFileName,
  }) async {
    try {
      await _ensureSession();

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/api/characters/edit'),
      );
      request.headers.addAll(_buildMultipartHeaders());
      // 鍐呴儴鏂囦欢鍚嶏紙鏈嶅姟鍣ㄧ敤浜庡畾浣嶇幇鏈夎鑹叉枃浠讹級
      request.fields['file_name'] = internalFileName;
      // 灏嗗叾浠栬鑹叉暟鎹綔涓鸿〃鍗曞瓧娈靛彂閫?
      for (final entry in charData.entries) {
        if (entry.value != null) {
          request.fields[entry.key] = entry.value.toString();
        }
      }
      // 鍙€夌殑鏂板ご鍍忔枃浠?
      if (avatarFile != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'avatar',
            avatarFile,
            filename: avatarFileName ?? 'avatar.png',
          ),
        );
      }

      final streamedResponse = await request.send().timeout(
            const Duration(seconds: 30),
          );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        // 鏈嶅姟绔繑鍥炵函鏂囨湰澶村儚鏂囦欢鍚嶏紙濡?'13.png'锛夛紝缁熶竴澶勭悊
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            return {'ok': true, ...decoded};
          }
          if (decoded is String) {
            return {'ok': true, 'avatar_name': decoded};
          }
        } catch (_) {}
        return {'ok': true, 'avatar_name': response.body.trim()};
      }
      return null;
    } catch (e) {
      if (e is SillyTavernException) rethrow;
      throw SillyTavernException('缂栬緫瑙掕壊澶辫触: $e');
    }
  }
}

/// SillyTavern API 寮傚父
class SillyTavernException implements Exception {
  final String message;
  SillyTavernException(this.message);

  @override
  String toString() => message;
}

/// HTTP Cookie 妯″瀷
class Cookie {
  final String name;
  final String value;
  Cookie(this.name, this.value);
}

