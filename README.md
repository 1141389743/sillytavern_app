# 酒馆AI 移动客户端 (SillyTavern Mobile Client)

一个 Android / iOS 端 SillyTavern 客户端，连接你的酒馆AI服务端，随时随地和角色聊天。

## 功能

- [x] 连接 SillyTavern 服务端（HTTP Basic Auth + CSRF Token）
- [x] 角色列表浏览与搜索
- [x] 角色头像加载（`/characters/{name}.png`）
- [x] 与角色实时聊天（通过 `/api/backends/chat-completions/generate`）
- [x] 聊天历史记录
- [ ] 流式对话输出
- [ ] 多聊天管理（新建/切换/删除）

## 支持的 SillyTavern API

经实测验证，SillyTavern 1.18.0 的 API 架构：

| 端点 | 方法 | 用途 |
|------|------|------|
| `/version` | GET | 版本检测 |
| `/csrf-token` | GET | 获取 CSRF Token + Session Cookie |
| `/api/characters/all` | POST | 获取角色列表（Body: `{}`） |
| `/characters/{name}.png` | GET | 获取角色头像 |
| `/api/characters/chats` | POST | 获取角色聊天列表 |
| `/api/chats/get` | POST | 获取聊天历史记录 |
| `/api/chats/save` | POST | 保存聊天 |
| `/api/backends/chat-completions/generate` | POST | AI对话生成（OpenAI兼容格式） |

### 鉴权流程

1. **Basic Auth** — 用户名+密码 Base64 编码后作为 `Authorization: Basic ...` 头
2. **CSRF Token** — GET `/csrf-token` 获取 token，后续请求带 `X-CSRF-Token` 头
3. **Session Cookie** — 由 `/csrf-token` 响应设置，后续所有请求必须携带

## 开发环境搭建

### 1. 安装 Flutter SDK

**方式一：从官网下载（推荐）**

1. 访问 https://docs.flutter.dev/get-started/install/windows
2. 下载 Flutter SDK（约 1.8GB）
3. 解压到 `C:\flutter` 或任意目录
4. 将 `C:\flutter\bin` 添加到系统环境变量 PATH
5. 运行 `flutter doctor` 检查环境

**方式二：用 Git 安装**
```powershell
git clone https://github.com/flutter/flutter.git -b stable C:\flutter
# 把 C:\flutter\bin 加入 PATH
```

### 2. 安装 Android Studio（用于编译 APK）

1. 下载安装：https://developer.android.com/studio
2. 启动后安装 Android SDK（在 SDK Manager 中勾选）
3. 配置 Android 模拟器或连接真机

### 3. 确认环境正常
```powershell
flutter doctor
```

### 4. 项目构建

```powershell
cd sillytavern_app
flutter pub get
flutter build apk --release
# APK 生成在: build\app\outputs\flutter-apk\app-release.apk
```

### 5. 安装到手机

```powershell
flutter run
```

## 使用方法

1. 打开 APP，输入 SillyTavern 服务器地址
   - 格式：`http://192.168.1.100:8000`
2. 输入用户名和密码（与 `config.yaml` 中的 `basicAuthUser` / `basicAuthPassword` 一致）
3. 连接成功后，看到角色列表
4. 点击角色进入聊天
5. 发送消息，AI 自动回复

## 配置说明

所有连接信息保存在手机本地 `SharedPreferences` 中，重启 APP 无需重复输入。

SillyTavern 服务端 `config.yaml` 配置：
```yaml
basicAuthUser: admin
basicAuthPassword: your_password
enableCors: true  # 建议开启，方便移动端跨域
```

## 调试技巧

使用 curl 验证 API：
```powershell
# Basic Auth Base64
$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("admin:password"))

# 获取 CSRF Token
curl -H "Authorization: Basic $b64" http://your-server:8000/csrf-token

# 获取角色列表
curl -X POST -H "Authorization: Basic $b64" `
  -H "X-CSRF-Token: <token>" `
  -H "Cookie: <session_cookie>" `
  -H "Content-Type: application/json" `
  -d "{}" http://your-server:8000/api/characters/all
```

## 技术栈

- Flutter 3.x
- Dart 3.x
- Provider（状态管理）
- http（HTTP 请求）
- cached_network_image（头像缓存）
- shared_preferences（本地配置存储）

## 项目结构

```
sillytavern_app/
├── lib/
│   ├── main.dart                     # 应用入口 + 路由
│   ├── config/
│   │   └── api_config.dart           # API 配置（Basic Auth）
│   ├── models/
│   │   ├── character.dart            # 角色数据模型
│   │   └── chat_message.dart         # 聊天消息模型（SillyTavern 格式）
│   ├── services/
│   │   └── sillytavern_service.dart  # SillyTavern API 服务层
│   ├── providers/
│   │   └── app_provider.dart         # 全局状态管理
│   └── screens/
│       ├── login_screen.dart         # 登录页面（服务器地址 + 用户名/密码）
│       ├── character_list_screen.dart # 角色列表页面
│       └── chat_screen.dart          # 聊天页面
├── pubspec.yaml
└── README.md
```
