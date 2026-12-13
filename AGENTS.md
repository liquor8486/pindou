# AGENTS.md — PinDou 开发与交接说明

开始修改前先读本文件、[`PROGRESS.md`](PROGRESS.md) 与相关测试。保持项目目标聚焦：用户图片在设备上生成拼豆网格图纸；只有用户主动启用账号后才同步图纸数据。

## 产品范围与隐私红线

- 应用名 **PinDou**；Android 优先，同时保留 Windows 桌面目标；Android application ID：`com.liquor8486.pindou`。
- 图片选择、裁剪、主色采样、Lab 配色和导出始终在本机完成。禁止上传源图、裁剪图或分享图片；禁止云端图像计算、遥测和隐蔽网络请求。
- 唯一预期网络访问为用户主动使用 Supabase 邮箱认证，以及同步 `patterns` 图纸数据。客户端仅可使用 Project URL 和公开 anon key；服务端高权限密钥不得进入代码、配置模板、构建产物或 Git。
- 未配置 Supabase 时，认证/同步关闭，但全部图纸生成与本地保存能力必须继续可用。
- `supabase.local.json` 保存开发者本地配置，必须保持 Git 忽略；仓库只提交 `supabase.local.json.example`，不得提交真实 URL/key。
- Supabase 表结构/RLS 由 `supabase/migrations/` 的 SQL 维护；用户只能读取和写入 `auth.uid()` 所属的行。同步只包含图纸名、尺寸、色号数组、用量及时间戳。
- 不捆绑版权角色、插画、他人图纸或不明授权素材。
- MARD 色卡数据来自随项目提供的 `assets/data/mard-221.json`，其上游 CC BY 4.0 说明见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。保留来源及许可证信息。

## 技术基线

- Flutter 3.50.2 / Dart 3.14.2；发布版本在 `pubspec.yaml` 中维护。
- UI 使用 `package:material_ui/material_ui.dart`，避免直接从弃用的 `package:flutter/material.dart` 导入（仅测试文件可按需导入 Flutter 基础 Widget）。
- `image`：纯 Dart 图像解码、采样与 PNG 编码；`image_picker`：本地相册与 Android 相机；`share_plus`：系统分享面板。
- `supabase_flutter`：可选邮箱认证和数据 API；`connectivity_plus`：网络恢复后尝试补同步；`path_provider`：应用私有本地图纸 JSON 存储；`uuid`：图纸记录 ID。
- 认证配置通过 `--dart-define-from-file=supabase.local.json` 读取 `SUPABASE_URL` 与 `SUPABASE_ANON_KEY`。Supabase SDK 默认持久化用户会话。
- 处理时尊重 alpha：alpha=0 的格子留空并排除用量；半透明像素先与白色底色合成。
- 主色使用局部采样众数/直方图，不取 RGB 平均值。
- MARD 比较先将 sRGB 转 CIE Lab（D65），以 ΔE76 计算色差；不能退回 RGB 距离。
- 色数上限通过高频候选色压缩，并在最终色板内重新以 Lab 匹配。
- 输出尺寸仅为 29×29、52×52、104×104（可扩展但需同步测试/文档）。
- 图纸数据模型为 `PatternRecord`；`PatternRepository` 统一维护 JSON 本地缓存、用户可见记录、updated_at LWW 合并、失败状态和 deleted_at 软删除。不要在 UI 上传图片数据。

## 目录索引

```text
assets/data/mard-221.json              # MARD 221 色卡
assets/brand/pindou.svg                # README 品牌图标
supabase/migrations/                   # patterns 表 + RLS schema
supabase.local.json.example            # 可提交的配置模板
lib/main.dart                           # 启动、本地模式和服务组装
lib/src/data/pattern_record.dart        # 图纸 DTO 与 JSON 编码
lib/src/data/local_pattern_store.dart   # 应用私有目录 JSON 持久化
lib/src/data/pattern_repository.dart     # 本地/云同步与 LWW 合并
lib/src/services/auth_service.dart      # 邮箱认证与当前用户
lib/src/services/pattern_remote_data_source.dart # Supabase 数据 API
lib/src/services/app_services.dart      # 离线/云服务装配、认证/网络恢复事件
lib/src/features/account/               # 个人中心、邮箱注册与登录
lib/src/features/library/               # 图纸列表、状态、重试、改名、软删除
lib/src/domain/                         # 色卡、配色算法、图纸模型与导出
lib/src/features/home/                  # 首页与本机图片选择
lib/src/features/crop/                  # 本地裁剪取景框
lib/src/features/pattern/               # 生成设置、查看、清单和分享
 test/                                   # 算法、UI、本地与同步逻辑测试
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

新增图像算法须覆盖：色卡数、透明度、固定网格总数、用量汇总、主色（非平均色）和导出文件可解码。新增同步逻辑须用离线 fake 覆盖：新增/补传、LWW、删除墓碑、失败保留本地及用户隔离。任何计数应满足：`用量总和 == 非透明格数`。

## 版本与文档

每次可见功能/架构变更更新 `CHANGELOG.md` 和 `PROGRESS.md`；用户流程或平台支持变更时同步 README。本文件只记录长期有效的项目规则，不把未实现路线图写成当前功能。

## 最近一次自检（2026-12-13）

- `flutter analyze`：No issues found；`flutter test`：14 项全部通过。
- `flutter build apk --release`：通过，包名/应用标签/版本与网络、相机权限已由 APK 工具核验；默认调试签名，仅供本机验证。
- `flutter build windows`：通过；MSVC `/utf-8` 选项用于兼容 connectivity_plus 的 Windows 插件源文件。
- `git diff --check`：通过。真实 Supabase 邮箱、RLS、多设备和离线恢复端到端检查尚待用户提供 Project URL / anon key 并在项目中执行 migration；不得将 fake 测试描述为云端验收。