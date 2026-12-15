# 更新记录

本项目遵循语义化版本。当前源码版本为 `0.2.1+3`。

## [0.2.1] — 2026-12-15

### 新增

- 图纸列表按本地图纸格子数据渲染独立像素缩略图，保留方格比例和圆角；同步下载的图纸直接复用本地色号数组。
- PNG 预览按图纸 ID 与 `updated_at` 持久缓存、限制最近内存缓存并在后台编码；内容更新时间变化时生成新缓存。

### 修复

- 缩略图无法生成时回退为原网格图标；不完整的旧记录仍能在图纸库中显示。
- 默认标题精简为“52×52 图纸”，卡片最多显示两行。
- 新增缓存、像素色值/透明格、云端记录、缓存复用、版本变更与异常回退回归测试。

### 发布验证

- `flutter analyze` 与 18 项 `flutter test` 均通过，Android 和 Windows 发布包构建完成。Android 安装、登录和图纸列表滚动待真机验证。

## [0.2.0] — 2026-12-15

### 新增

- 邮箱注册、登录、退出与 Supabase Auth 会话持久化；未配置云端仍支持离线生成和本地图纸。
- 图纸 JSON 本地持久化、重命名、删除与个人作品列表。
- Supabase `patterns` schema / RLS migration，按账号隔离用户数据。
- 登录后补传未登录时期的本地图纸；仅上传图纸网格、色号数组和用量统计，不上传任何原图文件。
- 按 `updated_at` 合并的 LWW 同步、`deleted_at` 软删除、联网恢复自动重试、同步状态与手动重试入口。
- `supabase.local.json.example` 本地配置模板与忽略真实配置文件的 Git 规则。
- 本地图纸持久化、云/本地 LWW、软删除、失败重试与登录后补传的自动化测试。
- 发布 Android APK 与 Windows x64 ZIP；Android 包使用 Flutter 默认调试签名。
- 新增 push / pull request CI：运行 `flutter analyze` 与 `flutter test`。

### 文档与安全

- README 更新账号、作品同步、下载直链与隐私说明。
- 提供 Windows 首页、52×52 图纸色号和用量清单截图预览；截图使用本地生成的无版权示例图。
- GitHub Actions 首次 CI（`flutter analyze` 与 `flutter test`）通过；v0.2.0 Release 已公开发布。
- Android 网络权限仅用于 Supabase 认证与图纸数据同步；应用不包含图片上传代码。
- 客户端仅嵌入 Project URL 与 publishable key，不包含服务端高权限密钥。
- 原图不上传；登录后仅同步图纸数据。

## [0.1.0] — 2026-12-13

### 新增

- Flutter Android/Windows 双目标项目与 PinDou 品牌首页。
- MARD 221 色 JSON 色卡加载。
- 相册导入、Android 拍照入口与本地正方形裁剪。
- 29/52/104 格拼豆图纸生成；区域主色采样、CIE Lab ΔE76 色号匹配与可调色数上限。
- 可缩放网格、色号标签、同色高亮、逐色颗数清单及 PNG 分享导出。
- 单元测试与 GitHub Issue 模板。
