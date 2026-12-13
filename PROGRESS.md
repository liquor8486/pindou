# 当前进度

更新时间：2026-12-13
当前版本：`0.1.0+1`（首版源码 MVP；尚未发布 GitHub Release）

## MVP 状态与验证

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| Android 优先 + Windows Flutter 工程 | ✅ | `flutter build apk --debug`、`flutter build apk --release` 与 `flutter build windows` 均成功 |
| 包名 `com.liquor8486.pindou` / 应用名 PinDou | ✅ | `aapt dump badging` 确认 APK 包名、版本 `0.1.0`、标签 `PinDou`；Windows 标题栏为 PinDou |
| Release 无网络上传权限 | ✅ | Release APK 清单含相机权限，不含 `android.permission.INTERNET`；Debug/Profile 为 Flutter 调试工具默认加入 |
| MARD 221 色卡资源与加载 | ✅ | asset 测试确认 221 个唯一色号 |
| 相册导入、Android 相机与正方形裁剪 | ✅ | UI 与 Android 权限已配置；由 Android/Windows 构建验证平台工程 |
| 29/52/104 网格生成 | ✅ | 核心测试生成 52×52，透明格与用量合计精确匹配 |
| 主色采样、Lab ΔE 与颜色上限 | ✅ | 测试覆盖主色像素非平均色；代码按 CIE Lab ΔE76 匹配，不使用 RGB 距离 |
| 缩放图纸、格内色号、同色高亮 | ✅ | 支持图纸交互；色号随网格绘制，细网格可放大查看 |
| 用量清单 / PNG 分享 | ✅ | 用量不变量测试通过；PNG 导出可解码且输出尺寸正确 |
| 不上传图片 / 不捆绑版权图案 | ✅ | Release 无 INTERNET 权限、源代码无上传实现；不含图案素材 |
| Issue 模板、README、MIT、贡献文档 | ✅ | 已纳入首版源码 |
| GitHub 公开仓库与首版代码推送 | ✅ | `liquor8486/pindou` 为 Public，`main` 已推送；README 与 Issue 模板已从 GitHub API 核验 |

## 本轮门禁记录

- `flutter analyze`：No issues found。
- `flutter test`：5 项测试全部通过（MARD 数据、52×52 透明格/用量、主色非平均、PNG 导出、首页网格选项）。
- `flutter build apk --debug`：通过。
- `flutter build apk --release`：通过，Release APK 约 49.6 MB；默认调试签名，仅用于本地测试。
- `flutter build windows`：通过，输出 `build/windows/x64/runner/Release/pindou.exe`。
- Release APK 清单：包名、应用标签匹配；没有 INTERNET 权限。

## 算法与隐私决策

- 每格以采样直方图找区域主色：挑选出现最多的量化色桶，再取桶中高频真实像素；不求 RGB 平均。
- alpha=0 格子留空且不计用量；半透明像素按白色底色合成后参与配色。
- sRGB 转 D65 CIE Lab，以 ΔE76 匹配 MARD 色号。色数限制依照初配色频率保留候选，之后在限制色板内重新以 Lab 匹配。
- 用户图片只在设备本地处理，不写入远端服务；Release 不请求 INTERNET 权限。

## 后续

- About 与 `flutter`、`android`、`perler-beads`、`fuse-beads`、`pixel-art` Topics 已在 GitHub 核验。CI workflow 未随首版推送：当前 `gh` 授权不含 `workflow` scope；重新授权后可补加。
- 未来版本可考虑任意网格尺寸、本地图纸保存、色卡切换与打印/PDF。
