# SillyTavern Flutter App: 创建/导入角色修复 (2026-06-17)

## 目标
修复用户反馈的"无法导入角色"和"无法新建角色"两个 Bug。

## 诊断过程

### 服务端验证（全部正常）
通过 Python 脚本和 curl 直接访问 SillyTavern 服务端 API：
- `POST /api/characters/create` — 返回 `200 PythonCreateTest.png`  
- `POST /api/characters/import` — 返回 `200 {"file_name":"PythonImportTest"}`
- 全局 multer 中间件 `app.use(multer({...}).single('avatar'))` 设置于 `server-main.js:269`
- CSRF Token + session cookie 认证均正常工作

### 根因定位
Flutter 服务层 `sillytavern_service.dart` 中：
- **createCharacter()**: 成功时返回 `{'avatar_name': 'TestCreate.png'}`，**不含 `'ok'` 字段**
- **editCharacter()**: 同上有此问题
- **importCharacterFile()/importCharacterData()**: 返回 `{'file_name': '...'}`，**不含 `'ok'` 字段**
- **创建角色 UI** (`create_character_screen.dart`): 检查 `result['ok'] == true` → 永远为 false → 报"保存失败"
- **导入角色 UI** (`import_screen.dart`): 检查 `result != null` → 理论上能通过，但为统一也修复

## 修复内容

**文件**: `C:\Users\LiangZehong\.qclaw\workspace\sillytavern_app\lib\services\sillytavern_service.dart`

共修改 8 处 return 语句，在所有成功路径添加 `{'ok': true, ...}`：

| 方法 | 旧返回 | 新返回 |
|------|--------|--------|
| createCharacter | `{'avatar_name': body}` | `{'ok': true, 'avatar_name': body}` |
| editCharacter | `{'avatar_name': body}` | `{'ok': true, 'avatar_name': body}` |
| importCharacterFile | `jsonDecode(body)` | `{'ok': true, ...jsonDecode(body)}` |
| importCharacterData | `jsonDecode(body)` | `{'ok': true, ...jsonDecode(body)}` |

## APK 构建
- 已构建并发送 `app-debug.apk` (178MB)
- 构建命令: `flutter build apk --debug`
- 构建成功，文件路径: `build/app/outputs/flutter-apk/app-debug.apk`
