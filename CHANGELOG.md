# 更新记录

本项目遵循语义化版本。当前源码版本为 `0.2.6+8`。

## [0.2.6] — 2026-12-16

### 修复与优化

- 新增低色数规则像素画检测，估算源像素块尺寸和网格偏移后按对齐网格取众数，减少缩放区域跨边缘取色造成的混色。
- 像素画自动启用保守背景压平：只清理与背景 CIE76 ΔE≤4 且四邻一致的孤立色点；保留高色差主体细节。使用不超过 2 颗且与目标色 ΔE≤3 的近似颜色会合并。
- 普通照片不走像素画网格和孤点清理；两组合成照片风格渐变与 v0.2.5 旧实现的逐格结果摘要一致。
- 添加偏移网格、散点清理、面部细节、稀有色合并和照片回归测试，以及合成样例前后对比图 `docs/screenshots/pixel-art-cleanup-synthetic.png`。
- 应用内更新下载改为 GitHub 安装包直链优先；直链失败自动切换备用镜像，仅用于 APK/ZIP。`SHA256SUMS.txt` 始终从 GitHub 直链读取，镜像内容必须通过 GitHub 清单中的 SHA-256 校验才可继续安装。

### 验证状态

- `flutter analyze` 通过，`flutter test` 46 项通过。
- 像素优化对比图仅为合成兔子+熊样例；真实问题原图与真实照片样片未提供，**真实原图待真机验证**。
- GitHub Actions CI、双平台 Release 构建、同 v0.2.5 Android 签名与 Release/latest 资产验证结果见 `PROGRESS.md`。

## [0.2.5] — 2026-12-16

### 修复与优化

- 裁剪页增加 1×–5× 有界图片缩放与平移，支持双指和滚轮；仅按最长边 2048 解码显示预览，确认裁剪时才在后台解码全分辨率源图并映射原图坐标。
- 图纸与用量清单不再通过左右滑动切页；页签只响应点击。点击图纸格子不再触发颜色选择或高亮。
- 图纸预览改为在后台渲染的固定 PNG，复用导出器的颜色、格线和色号效果；支持 1×–5× 双指缩放/平移，双击恢复适配大小。预览不会改动图纸格数据、生成算法、用量统计或导出结果。
- 预览 PNG 按图纸内容使用有限内存缓存，避免反复滚动/切换时在 UI 线程绘制全部格子。

### 验证

- `flutter analyze`：通过，`No issues found!`。
- `flutter test`：39 项全部通过；新增裁剪缩放边界/四角拖动、大图显示降采样且裁剪仍输出原图分辨率、预览 PNG 与导出字节一致、最大倍率与双击复位、页签无滑动切换测试。
- Android Release APK 与 Windows x64 ZIP 构建完成；APK 与 v0.2.4 使用同一 Debug 签名证书，可覆盖安装。自动化验证与资产摘要见 `PROGRESS.md`。
- v0.2.5 Release 已公开发布为 Latest（非 pre-release）；包含 Android APK、Windows x64 ZIP 与 SHA256SUMS.txt。发布说明、资产 digest、校验文件及 latest 直链完整下载的 SHA-256 三方一致。GitHub Actions CI 通过；Android 设备验收仍**待真机验证**。
- Android 真机录屏及相册/相机实际设备手势：**待真机验证**；本版本明确不视作设备验收。

## [0.2.4] — 2026-12-16

### 新增与修复

- 相册/拍照返回后，在进入裁剪页前使用 Flutter `ImageProvider` 预解码并预缓存图片；裁剪页未就绪时显示跟随主题的加载占位，失败显示非白屏图标。
- 个人中心发现更新时展示 Release 版本与说明；支持 App 内按平台下载 APK / Windows ZIP、显示进度、取消及失败重试。
- 下载到临时文件后，读取同一 GitHub Latest Release 的 `SHA256SUMS.txt` 校验；校验失败自动删除临时文件，成功后才打开 Android 安装流程或 Windows 下载目录。
- Android 增加 FileProvider 与未知应用安装权限引导；Windows 更新包说明采用手动解压覆盖，不会自动覆盖正在运行的程序。
- v0.2.3 及更早的旧版未内置更新器，首次升级到 v0.2.4 仍须手动安装；从 v0.2.4 起的后续版本可使用应用内更新。

### 验证

- Flutter 自动化测试覆盖更新版本说明弹窗、进度/取消/重试、资产 SHA-256 成功与失败清理、裁剪页非纯白加载占位。
- `flutter analyze`、`flutter test`、Android Release 与 Windows Release 构建结果以 `PROGRESS.md` 为准。
- Android 系统安装授权与完整真机录屏：**待真机验证**。

## [0.2.3] — 2026-12-16

### 修复与优化

- GitHub 更新检查超时由 10 秒放宽至 20 秒，失败后自动重试一次。API 无法取版本时回退解析 Releases Latest 的重定向 tag。
- 检查更新错误区分超时、HTTP 状态码、网络不可达；明确提示已是最新版，发现新版本时提供版本号和下载入口。
- 全应用提示集中到统一封装：悬浮圆角、主题适配、成功/失败图标、2.5 秒自动消失、操作按钮主题色和轻微上浮淡入。

### 验证

- Widget/HTTP 测试覆盖 API 成功、重定向回退、双来源失败与一次重试、超时、网络不可达、受信重定向校验及提示外观。
- Windows Widget 测试截图保存在 `docs/screenshots/v0.2.3-*.png`；非 Android 真机验收。
- 完整 `flutter analyze` / `flutter test`、Android/Windows 构建、CI 与 Release 结果以 `PROGRESS.md` 为准。

## [0.2.2] — 2026-12-15

### 新增与优化

- 首页品牌位置使用与应用启动图标一致的 PinDou 图标，移除顶栏隐私提示文字并简化布局。
- 图纸库和账号入口使用带标签、至少 48dp 触控范围的快捷按钮；登录后显示邮箱首字母并进入个人中心。
- 个人中心合并账号、偏好设置和关于分组，包含主题外观、默认网格尺寸、默认颜色上限、版本检查和 GitHub 链接。
- 主题、网格尺寸和颜色上限偏好通过本机持久化存储，默认尺寸应用到后续制图。

### 验证

- Flutter 静态分析与自动化测试结果见 `PROGRESS.md`。
- Android 真机安装、界面截图与完整设备验收：**待真机验证**。
- v0.2.2 已发布为 Latest，非 pre-release；含 Android APK、Windows x64 ZIP 和 SHA256SUMS.txt。资产摘要、CI 与 latest 下载验证见 `PROGRESS.md`。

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
