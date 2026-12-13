# AGENTS.md — PinDou 开发与交接说明

开始修改前先读本文件、[`PROGRESS.md`](PROGRESS.md) 与相关测试。保持项目目标聚焦：由用户自己的图片在设备上生成拼豆网格图纸。

## 产品范围与红线

- 应用名 **PinDou**；Android 优先，同时保留 Windows 桌面目标；Android application ID：`com.liquor8486.pindou`。
- 仅处理用户主动选择/拍摄的图片。图片读取、裁剪、主色采样、Lab 匹配和 PNG 输出都在本机完成，不添加图片上传、云端处理、遥测或隐蔽网络请求。
- 不捆绑版权角色、插画、他人图纸或不明授权素材。
- README 只描述已交付行为；未完成项必须标为未实现/路线图。
- MARD 色卡数据来自随项目提供的 `assets/data/mard-221.json`，其上游 CC BY 4.0 说明见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。更新/改写数据时保留来源与许可证信息。

## 技术基线

- Flutter 3.50.2 / Dart 3.14.2，包名 `pindou`。
- UI 使用 `package:material_ui/material_ui.dart`，避免直接从弃用的 `package:flutter/material.dart` 导入。
- `image`：纯 Dart 图像解码、采样与 PNG 编码；`image_picker`：本地相册与 Android 相机；`share_plus`：系统分享面板。
- 处理时尊重 alpha：alpha=0 的格子留空并排除用量；半透明像素先与白色底色合成。
- 主色使用局部采样众数/直方图，不取 RGB 平均值。
- MARD 比较先将 sRGB 转 CIE Lab（D65），以 ΔE76 计算色差；不能退回 RGB 距离。
- 色数上限通过高频候选色压缩，并在最终色板内重新以 Lab 匹配。
- 输出尺寸仅为 29×29、52×52、104×104（可扩展但需同步测试/文档）。

## 目录索引

```text
assets/data/mard-221.json              # MARD 221 色卡
assets/brand/pindou.svg                # README 品牌图标
lib/main.dart                           # 应用入口
lib/src/theme.dart                      # 品牌色与主题
lib/src/domain/bead_color.dart          # 色卡载入/模型
lib/src/domain/pattern_generator.dart   # 主色采样、Lab ΔE 匹配
lib/src/domain/pattern_sheet.dart       # 网格与用量统计
lib/src/domain/pattern_exporter.dart    # 带网格/色号的 PNG 渲染
lib/src/features/home/                  # 首页、图片选择
lib/src/features/crop/                  # 本地裁剪取景框
lib/src/features/pattern/               # 生成设置、图纸、用量和分享
 test/                                   # 算法与集成测试
```

## 验证门禁

每次提交前至少执行：

```powershell
flutter pub get
flutter analyze
flutter test
```

涉及平台工程、清单或分享能力时再执行：

```powershell
flutter build apk --debug
flutter build windows
```

新增图像算法须覆盖：色卡数、透明度、固定网格总数、用量汇总、主色（非平均色）和导出文件可解码。任何计数应满足：`用量总和 == 非透明格数`。

## 版本与文档

每次可见功能/架构变更更新 `CHANGELOG.md` 和 `PROGRESS.md`；用户流程或平台支持变更时同步 README。本文件只记录长期有效的项目规则，不把未实现路线图写成当前功能。

## 最近一次自检（2026-12-13）

- `flutter analyze`：无 issue。
- `flutter test`：5 项全部通过。
- `flutter build apk --release`：成功；APK 清单核对 `com.liquor8486.pindou`、`PinDou`，且不包含 INTERNET 权限。
- `flutter build windows`：成功，输出 `build/windows/x64/runner/Release/pindou.exe`。
- Release APK 当前使用调试签名；公开商店发版前必须换为项目维护者自己的签名配置。
