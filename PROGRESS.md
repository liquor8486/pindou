# 当前进度

更新时间：2026-12-15（Asia/Shanghai）

版本：`0.2.0+2`；GitHub v0.2.0 Release 已公开发布，首次 CI 已通过。

## 本轮逐项验证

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
- 测试账号使用不可收信的 `@example.invalid` 临时地址。首轮 HTTP/2 探测在插入后遇到连接 EOF，可能留下一个名为 `Release smoke test grid` 的测试行及两个临时账号；后续 HTTP/1.1 测试通过并清理了自身图纸。无 service-role 权限，无法从客户端管理接口清理首轮可能残留数据。没有把账号凭据写入仓库或文件。
- 后端 Auth / RLS smoke test 通过，但真实 Android App 的会话重启/本地数据清理恢复、Android ↔ Windows 双端同步、离线补传仍需端到端验收；Flutter 未检测到 Android 设备或可用模拟器，须标注“待真机验证”。

## 工作区清理备注

- Gradle daemon 已停止，已运行 `flutter clean` 并重建 Android Release。
- 为保留原缓存后清理而产生的 `android/.gradle.before-release-d89f3c21/` 暂存目录仍留在工作区；删除请求被当前执行环境拦截，未绕过拦截。当前新建的 `android/.gradle/` 是 Release 构建生成的缓存。
- `supabase.local.json` 由 `.gitignore` 忽略；仓库仅包含 example 模板。
