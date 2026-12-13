# 当前进度

更新时间：2026-12-13
当前版本：`0.2.0+2`（代码已完成，尚未发布 GitHub Release）

## 本轮交付与逐项验证

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 邮箱注册/登录/退出 UI 与 Supabase Auth 接线 | ✅ 代码完成 | 账号页、表单校验、邮箱确认提示与登出逻辑已实现；真实新账号注册/登录待 Supabase URL/anon key 配置后实测 |
| 登录会话持久化 | ✅ 代码完成 | Supabase Flutter Auth session 持久化开启；杀进程重开后的真实设备验证待有效项目配置 |
| 未登录完整本地使用 | ✅ | 本地 JSON 数据源与无 Supabase 服务模式已实现；账号页离线入口 widget test 通过 |
| 本地图纸自动保存/列表/改名/删除 | ✅ | 只保存名称、网格、色号数组、用量和时间字段；删除为 `deleted_at` 软删除；单元测试通过 |
| patterns 表与 RLS | ⚠️ migration 已准备 | SQL 已定义字段、索引、RLS、按 `auth.uid()` 的读写策略及 LWW 保护触发器；尚未连接用户 Supabase 项目执行 |
| 登录后补传、列表拉取与联网恢复重试 | ✅ 代码完成 | Repository / connectivity 事件已接线；fake remote 覆盖补传、失败保留本地与重试；实际 Supabase 网络验证待配置 |
| `updated_at` LWW 合并 | ✅ 本地逻辑验证 | 测试覆盖云端较新、本地较新及并发情况下较新云端版本获胜；服务端触发器已纳入 migration，未在真实数据库执行 |
| 用户数据隔离 | ⚠️ 代码策略完成 | 客户端按当前用户过滤；migration 含 SELECT/INSERT/UPDATE/DELETE RLS；两个真实账号互不可见尚未在 Supabase 验证 |
| 原图不上传 | ✅ 代码检查 | 云端 DTO 仅编码图纸数据；没有 source image/file/path 上传字段或图片存储调用 |
| Git 凭据/本地配置隔离 | ✅ | `supabase.local.json` 与本地变体已加入 `.gitignore`；仓库只保留 example 模板；当前未收到项目凭据，未创建真实本地配置 |
| README / CHANGELOG / AGENTS | ✅ | 功能状态、隐私描述、配置步骤、未完成的外部验收条件已记录 |

## 本轮门禁与构建

- `flutter analyze`：No issues found。
- `flutter test`：14 项全部通过，包括 52×52 用量不变量、账号离线页、本地图纸保存、LWW、软删除、失败保留本地和补传。
- `flutter build apk --release`：最终源码构建通过，APK 56.9 MB；Release APK 当前使用 Flutter 默认调试签名，仅用于本机验证。
- Android APK `aapt` 核验：包名 `com.liquor8486.pindou`、版本 `0.2.0`、标签 `PinDou` 正确；包含 Supabase 网络所需 INTERNET 与相机 CAMERA 权限。
- `flutter build windows`：最终源码构建通过，输出 `build/windows/x64/runner/Release/pindou.exe`；为兼容 connectivity_plus UTF-8 源文件，Windows CMake 编译选项已加 `/utf-8`。
- `git diff --check`：通过，无 whitespace 错误。

## 外部 Supabase 验收待办

用户尚未提供 Project URL / anon key，也尚未在真实项目执行迁移。因此以下不得标记为已验收：

1. 新邮箱注册、邮箱确认策略、退出、重新登录与杀进程后会话恢复。
2. 手机生成后数据库出现记录；清理本地数据后登录拉回。
3. 两个账号互相看不到对方图纸（真实 RLS）。
4. 手机 Android 与 Windows 同账号的创建、重命名、拉取及 LWW 冲突。
5. 离线建图后重新联网自动补传。

收到项目 URL 与公开 anon key 后，创建被 Git 忽略的 `supabase.local.json`，执行 migration 并逐项完成上述真实端到端检查。不要提供或配置服务端高权限 key。

## 原有 MVP 验证

- MARD 221 色数据测试、52×52 非透明格/用量合计测试、主色非平均采样测试和 PNG 可解码测试继续通过。
- Android/Windows 平台目标保留；原图的裁剪、采色、Lab ΔE76 匹配与导出继续本地执行。
- 不捆绑受版权保护的图案。默认正式商店签名仍需项目维护者配置。
