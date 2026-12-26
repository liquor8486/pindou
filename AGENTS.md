# AGENTS.md — PinDou 开发与交接说明

开始修改前先读本文件、[`PROGRESS.md`](PROGRESS.md) 与相关测试。保持项目目标聚焦：用户图片在设备上生成拼豆网格图纸；只有用户主动启用账号后才同步图纸数据。

## 产品范围与隐私红线

- 应用名 **PinDou**；Android 优先，同时保留 Windows 桌面目标；Android application ID：`com.liquor8486.pindou`。
- 图片选择、裁剪、主色采样、Lab 配色和导出始终在本机完成。禁止上传源图、裁剪图或分享图片；禁止云端图像计算、遥测和隐蔽网络请求。
- 预期网络访问仅限 Supabase 邮箱认证/同步私人 `patterns` 图纸数据、用户进入社区后浏览或主动发布/撤回 `community_patterns` 公开图纸快照、用户主动粘贴并确认的公开 HTTPS 图片/分享页（仅下载公开配图，无登录凭证），以及用户主动检查更新和下载 GitHub Release 安装包。禁止遥测和隐蔽网络请求。客户端仅可使用 Project URL 和公开 anon key；服务端高权限密钥不得进入代码、配置模板、构建产物或 Git。
- 未配置 Supabase 时，认证/同步关闭，但全部图纸生成与本地保存能力必须继续可用。
- `supabase.local.json` 保存开发者本地配置，必须保持 Git 忽略；仓库只提交 `supabase.local.json.example`，不得提交真实 URL/key。
- Supabase 表结构/RLS 由 `supabase/migrations/` 的 SQL 维护；私人图纸只能读取和写入 `auth.uid()` 所属的行。社区只读公开快照，只有作者能发布和撤回自己的快照。同步只包含图纸名、尺寸、色号数组、用量及时间戳。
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
- v0.3.0 默认先估主体范围与复杂度，再生成最大边长不超过 84 格的矩形图纸；透明空格必须跨数据模型、缩略图、预览、用量、导出和同步保留。背景判定需结合边界与前景空间分布；不确定时保留整图，满幅纹理不得按主色误挖。
- v0.2.9 固定尺寸的 Lab 量化、紧凑细节锁定和空间优化属于历史实现；新主体生成按区域优先分配颜色，像素画继续使用网格对齐路径。所有算法使用 CIE Lab/CIE76，不得退回 RGB 距离或针对单图写死。
- 图纸数据模型为 `PatternRecord`；`PatternRepository` 统一维护 JSON 本地缓存、用户可见记录、updated_at LWW 合并、失败状态和 deleted_at 软删除。不要在 UI 上传图片数据。

## 目录索引

```text
assets/data/mard-221.json              # MARD 221 色卡
assets/brand/pindou.svg                # 矢量品牌图标（README）
assets/brand/pindou.png                # 应用内品牌图标
supabase/migrations/                   # patterns 表 + RLS schema
supabase.local.json.example            # 可提交的配置模板
lib/main.dart                           # 启动、本地模式和服务组装
lib/src/data/pattern_record.dart        # 图纸 DTO 与 JSON 编码
lib/src/data/local_pattern_store.dart   # 应用私有目录 JSON 持久化
lib/src/data/pattern_repository.dart     # 本地/云同步与 LWW 合并
lib/src/services/auth_service.dart      # 邮箱认证与当前用户
lib/src/services/pattern_remote_data_source.dart # Supabase 数据 API
lib/src/services/app_services.dart      # 离线/云服务装配、认证/网络恢复事件
lib/src/services/app_settings.dart      # 本机持久化主题与制图偏好
lib/src/services/app_updates.dart       # GitHub Release 版本检查
lib/src/services/update_installer.dart  # 平台更新下载、SHA-256 校验和系统交付
lib/src/services/pattern_thumbnail_cache.dart # 图纸像素预览的本地缓存、复用与异步编码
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

## 最近一次自检（2026-12-14）

- 图纸库预览缓存由图纸 ID 与 `updated_at` 确定版本，使用应用私有 cache directory；图像编码在后台隔离执行，不上传格子或原图。
- 缺少 `cells`、网格数据异常或含未知色号的记录可回退为网格占位图标。磁盘缓存不可用时仍可尝试生成内存预览。
- 列表采用惰性构建、稳定图纸 ID 键和最近 128 项内存复用；界面缩略图尺寸保持 50×50，`BoxFit.contain` 保持宽高比。
- Flutter 3.50.2 / Dart 3.14.2；当前源码目标为 0.3.0+12。固定五张核心图本地对照及 `flutter analyze --no-pub`、80 项全量测试通过；CI、平台 Release 构建和真机验收状态以 `PROGRESS.md` 为准。不得把桌面视觉复核或自动化测试描述为 Android 真机验收，也不得宣称未执行的 CI / Release 已完成。
- 全局提示统一由 `lib/src/widgets/app_notice.dart` 中的 `showAppNotice` 管理；界面功能页不要直接调用 `ScaffoldMessenger` / `SnackBar`。
- GitHub 版本检查在 `app_updates.dart` 中使用 20 秒请求超时、API 到 Releases Latest Location 回退以及一次重试；测试不得依赖真实网络。
- 相册与相机选择统一通过 `precacheImage` 预解码后再打开裁剪页；裁剪页仍需为未命中缓存或解码失败提供主题化占位。
- 裁剪页仅读取图片尺寸元数据并以最长边 2048 的有界解码预览显示；用户确认时才在后台解码完整源图，并按变换矩形映射取样。显示缩放和拖动必须有界（1×–5×），手势不可让取景框越过可见图像。
- 图纸结果预览复用 `PatternExporter` 在后台生成 PNG 并做有限缓存；预览不改变 `PatternSheet`、用量或分享 PNG 的结果。图纸不响应格子点击；结果页用 `IndexedStack` 与 TabBar 点按切换，禁止横向滑动切页。
- 应用内更新仅下载 GitHub Latest 的 Android APK 或 Windows ZIP；发布包必须先通过同一 Release 的 `SHA256SUMS.txt` 校验。Android 使用 FileProvider 和显式未知应用安装授权；Windows 下载到用户下载目录并打开 Explorer，不自动覆盖运行中的程序。
- v0.2.8 颜色上限默认值为 29 / 52 / 104 格对应 20 / 28 / 48 色。色板使用确定性 CIE Lab 聚类，之后以 CIE76 四邻域空间代价优化；格级显著细节、强边缘应保持，背景和小连通域清理不得跨越受保护格。手动色数优先。
- v0.2.9 最终候选基于用户接受结果发布；固定本机基准语义命中 29×29 61/66、52×52 64/66，104×104 中位耗时 650 ms。29×29 个别小细节可能被合并，实际图片和真机体验仍需如实标注验证范围。
- 真实图基准报告记录每张逐格代理指标及其限制。公开素材须带作者与许可归属；用户提供的熊兔原图和图纸结果只在本机生成指标，不提交原图或派生图。
