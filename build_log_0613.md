# SillyTavern APP 第三次构建 (2026-06-13)

## 问题修复

1. **file_picker 版本兼容性**：从 v11.0.2 降回 v8.3.7，修正 `FilePicker.pickFiles()` → `FilePicker.platform.pickFiles()` 的 API 差异
2. **compileSdk 冲突**：file_picker 8.3.7 硬编码 compileSdk 34，而其依赖 flutter_plugin_android_lifecycle 要求 36。修复方式：修改 pub cache 中 file_picker-8.3.7/android/build.gradle 的 compileSdk 为 36
3. **GeneratedPluginRegistrant 冲突**：删除旧 GeneratedPluginRegistrant.java（Flutter 重建时自动生成）

## 当前功能列表

- 连接 SillyTavern 服务器（已修复 400 错误 → 发送消息时传入角色上下文）
- 切换接入大模型（底部弹窗，调用 /api/backends/ 和 /api/backends/set-backend）
- 导入角色卡片（本地 .png/.json 文件，POST /api/characters/import）
- 创建角色（名字、头像、描述、性格、场景、开场白、第一条消息、系统提示词、示例对话）
- 角色列表页面（底部 FAB、AppBar 模型选择入口）

## 构建结果

- APK 路径：`build/app/outputs/flutter-apk/app-debug.apk`
- Flutter SDK v3.44.2, Android SDK 36
- 已通过微信发送
