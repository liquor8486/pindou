# 贡献指南

感谢你愿意帮助改进 PinDou。欢迎提交缺陷报告、算法改进、易用性建议与代码贡献。

## 开发环境

- Flutter 3.50.2 / Dart 3.14.2（或项目 CI 使用的稳定版）
- Android Studio/Android SDK；Windows 桌面构建需 Visual Studio 的 C++ 桌面开发组件
- Android 优先；提交代码时保留 Windows 目标可构建

## 开始开发

```powershell
flutter pub get
flutter analyze
flutter test
```

需要运行时可使用 `flutter run -d windows`，或连接 Android 设备后运行 `flutter devices` 并选择设备 ID。

## 代码约定

- 先阅读 [`AGENTS.md`](AGENTS.md) 与 [`PROGRESS.md`](PROGRESS.md)。
- 图片必须在本地处理；不要增加上传、遥测、广告 SDK 或未明确说明的网络请求。
- 不要捆绑受版权保护的图案、角色素材或未经许可的颜色数据。
- 配色必须在 CIE Lab 中比较 ΔE；不得以 RGB 欧氏距离替代。
- 新增配色、透明度、用量和导出行为时，增加可复现的单元测试。
- UI 文案使用简体中文；明确标记未实现能力，不夸大 README 功能。
- 保持 Android 与 Windows 可运行；平台限制要在 UI 与文档中说明。

## Pull Request 检查清单

- [ ] `flutter analyze` 无错误。
- [ ] `flutter test` 通过，并覆盖新增行为。
- [ ] `flutter build apk --debug` 成功；有 Windows 相关变更时运行 `flutter build windows`。
- [ ] README 与实际已实现功能一致。
- [ ] 未提交密钥、用户图片、生成的个人作品或临时文件。
- [ ] 色卡数据来源与许可证说明保留。

## 提交信息

建议使用简短的 Conventional Commits 前缀，例如 `feat: 支持自定义网格尺寸`、`fix: 修正透明格计数`、`docs: 更新首版使用说明`。
