# 当前进度

更新时间：2026-12-15（Asia/Shanghai）

当前源码版本：`0.2.1+3`。

## v0.2.1 验收

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 列表像素缩略图 | ✅ | 按格子 MARD 色号绘制成 PNG，50×50 圆角裁切并保持宽高比；本地及云端 DTO 共用同一渲染路径。 |
| 缩略图缓存 | ✅ | 以图纸 ID + `updated_at` 作磁盘缓存键。自动化测试覆盖缓存复用与更新失效，列表按需构建，PNG 在后台编码。 |
| 旧记录/异常回退 | ✅ | 自动化测试覆盖缺少格子、未知色号或全透明图纸显示占位图标，以及缓存目录不可用时继续生成预览。 |
| 标题 | ✅ | 新图纸默认命名 `52×52 图纸`，列表标题最多两行显示。 |
| `flutter analyze` | ✅ | Flutter 3.50.2 / Dart 3.14.2：`No issues found!`。 |
| `flutter test` | ✅ | 18 项全部通过（含新增像素 RGBA、透明格、云端记录、缓存复用/刷新、异常回退测试）。 |
| Android Release APK | ✅ | 使用本地 Supabase 配置构建完成，`PinDou-android.apk` 为 60,322,987 字节。 |
| Windows Release 与 ZIP | ✅ | 使用本地 Supabase 配置构建；`PinDou-windows-x64.zip` 13,686,065 字节。 |
| Windows 桌面截图 | ✅ | README 展示 Windows 桌面端界面，新增的图纸库截图可区分三张图纸的缩略图。 |
| Android 真机验收 | ⏳ | **待真机验证**：安装、启动、生成 52×52 图纸、登录和图纸库滚动流畅度。此次发布免去真机截图。 |
| Commit / push | ✅ | `87e419d` 已提交并推送到 `main`。真实 Supabase 本地配置未被跟踪。 |
| GitHub Actions CI | ✅ | run [49547735724](https://github.com/liquor8486/pindou/actions/runs/49547735724) 对应提交 `87e419d`，Analyze 与 Test 均 success。 |
| v0.2.1 Release | ✅ | [公开 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.1) 已发布并设为 Latest；非 pre-release；包含 APK、Windows x64 ZIP 和 SHA256SUMS.txt。 |
| 发布资产哈希 | ✅ | APK `e29669db1a135ae731ff321859480e421e8537dfd579d95c45282557ce70cc61`；Windows ZIP `8b289ea96415ee886e7f23b2da9a7b0e17ae495a973f8b30ed040a92e8230912`。发布说明、校验文件及 GitHub 资产 digest 与本地文件逐项核对。 |
| Release latest 下载 | ✅ | latest 页面指向 v0.2.1；APK、ZIP、校验文件的稳定直链均返回 HTTP 200 并完整下载复算 SHA-256。 |

已发布资产 SHA-256（发布说明、SHA256SUMS.txt、GitHub digest 与实际下载资产相符）：

```text
e29669db1a135ae731ff321859480e421e8537dfd579d95c45282557ce70cc61  PinDou-android.apk
8b289ea96415ee886e7f23b2da9a7b0e17ae495a973f8b30ed040a92e8230912  PinDou-windows-x64.zip
```

## v0.2.0 历史验收记录

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| Android Release APK | ✅ | 使用 `--dart-define-from-file=supabase.local.json` 构建成功；文件 60,224,683 字节；已核对包含 Project URL 与 publishable key。 |
| Windows Release | ✅ | 使用同一 Supabase 本地配置构建成功；`pindou.exe` 为 92,672 字节。 |
| Windows x64 ZIP | ✅ | Release 目录已打包，压缩包 13,677,991 字节。 |
| Android 默认签名 | ⚠️ | 当前为 Flutter 默认调试签名，仅适合测试安装；Release 说明需明确这一点。 |
| Supabase Auth / RLS 后端烟测 | ✅ | 新账号注册、退出、重新登录；账号 A 插入并拉取 52×52、2,704 格记录；账号 B 看不到账号 A 的记录；匿名访问被拒或返回空集。烟测记录已清理。 |
| App 本地会话持久化 / 杀进程重开 | ⏳ | 后端 Auth 已验证；Android 真机或模拟器内的 App 级重启验收待做。 |
| 手机生成后上传、清除本地数据后 App 内恢复 | ⏳ | 后端插入与重新登录拉取已验证；App 本地存储与设备端恢复流程尚未实测。 |
| Windows 与 Android 双端同步、离线补传 | ⏳ | 同步逻辑有自动化测试；真实双端和断网恢复验收待做。 |
| Windows 版三张应用截图 | ✅ | Windows Release 模式的自动化入口驱动同一 Flutter UI，渲染首页、52×52 色号图纸和用量清单；离线自动截屏未占用鼠标；图纸为本地生成的非版权示例图。截图已放入 `docs/screenshots/` 并加入 README，引用前检查了文件存在。 |
| `flutter analyze` | ✅ | `No issues found!` |
| `flutter test` | ✅ | 14 项全部通过。 |
| GitHub Actions CI | ✅ | 首次 push run `49326252683` success，Analyze 与 Test 均通过。 |
| GitHub Release | ✅ | [v0.2.0](https://github.com/liquor8486/pindou/releases/tag/v0.2.0) 公开发布、非 Draft、非 pre-release；GitHub latest 指向 v0.2.0；三项资产均已上传。 |
| 发布说明、校验文件、资产 SHA-256 | ✅ | 三方一致：APK `0256c9332178170f2ec057d0302805899f2b51d089208acf3ea4ffb650e2dd4f`；Windows ZIP `4682361a993d324d0fafdbef3f17949fbf6f1cb356a60917e0e1ac5229195cef`。校验文件自身 SHA-256 为 `0dd2bc4a5c3d5a29d227f29fd3947c62794e397cf0ad31b44abcb0bcff357df6`。本地哈希与 GitHub Release API asset digest 一致。 |
| latest 直链下载 | ✅ | 三条 latest 直链逐个跟随两次重定向到 Release 资产；校验文件完整 GET 为 HTTP 200 / 176 字节，APK 与 Windows ZIP 的 Range GET 各返回 HTTP 206 / 4,096 字节；GitHub 资产 SHA-256 digest 与本地构建资产匹配。 |

## 发布资产 SHA-256

`SHA256SUMS.txt`、发布说明、GitHub API 公布的资产摘要与本地构建文件哈希相互一致；latest 直链 GET/Range GET 已逐个验证可取到资产内容。

```text
0256c9332178170f2ec057d0302805899f2b51d089208acf3ea4ffb650e2dd4f  PinDou-android.apk
4682361a993d324d0fafdbef3f17949fbf6f1cb356a60917e0e1ac5229195cef  PinDou-windows-x64.zip
```

## Supabase 烟测说明

- 使用被 Git 忽略的 `supabase.local.json` 与公开 publishable key；没有使用或写入 service-role 密钥。
- Auth、拥有者写入/拉取、账号隔离及匿名拒绝/空集均通过 Supabase HTTP API 实测；云端烟测图纸已删除。
- 测试账号使用不可收信的 `@example.invalid` 临时地址；两轮后端烟测共创建 4 个 Auth 临时账号（仅 anon/publishable key，无法用管理接口删除）。首轮 HTTP/2 探测在插入后遇到连接 EOF，可能残留一行名为 `Release smoke test grid` 的记录；后续 HTTP/1.1 烟测通过并清理了自己创建的图纸。没有把测试凭据写入仓库或文件。
- 后端 Auth / RLS smoke test 通过，但真实 Android App 的会话重启/本地数据清理恢复、Android ↔ Windows 双端同步、离线补传仍需端到端验收；Flutter 未检测到 Android 设备或可用模拟器，须标注“待真机验证”。

## 工作区清理备注

- Gradle daemon 已停止，已运行 `flutter clean` 并重建 Android Release。
- 为保留原缓存后清理而产生的 `android/.gradle.before-release-d89f3c21/` 暂存目录已在发布后清理；当前 `android/.gradle/` 是 Release 构建生成的缓存。
- `supabase.local.json` 由 `.gitignore` 忽略；仓库仅包含 example 模板。
