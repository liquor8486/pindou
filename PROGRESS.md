# 当前进度

更新时间：2026-12-14（Asia/Shanghai）

当前源码版本：0.4.13+29。

## v0.4.13 · 内容分辨率与浅色主体轮廓（本次）

- 收尾修正保持生成规则通用：轮廓锁定格不会在后续高对比少数模式清理中被改写；细线判定同时检查水平、垂直和两条对角投影，减少浅色主体轮廓断裂。未按图像、文件名、尺寸或色号写特例。
- 图纸预览和作品空间详情改为使用图纸实际宽高比的容器，不再写死预览高度；横图、竖图和方图均按原比例显示，导出、色号显示/高亮、背景和同步数据不变。
- 自由画布的分区线与坐标标注使用基于当前宽高的确定性整格间隔：小画布少分区，大画布逐步增加分区；方形、圆形、六边形共用该计算，修改宽高后随配置重新绘制。

- 默认长边仍限制在 52–104；改用连续内容评分组合有效色数、边缘密度、显著颜色连通分离度、透明占比与图像结构复杂度。文件像素尺寸不参与评分；相同色数的多个分离主体会提高参考格数。
- 平涂插画/线稿在配色前为格内 10–45% 占比、连通且高 Lab 对比的少数模式预留少量色板中心；浅色主体中的狭长深色模式还须与主体有相对 Lab 明度差并获相邻格支持，之后贯穿空间规则化和孤立色清理锁定。按源图相对色差判断，不按颜色名、文件名或坐标判断。照片不走轮廓锁定，避免把毛发/阴影纹理当描边。
- 本地对照复核 21 张真实图，同输入、同 MARD 色卡及同脚本对照 v0.4.12/当前候选；输出逐图尺寸、色数、豆数、耗时和 21 张总览图留在本机 `D:\T3code\pindou-tools\bench413`，未纳入仓库。熊抱兔子 78×78/12 色变为 72×72/10 色，兔脸/粉色细节及深色脸部特征在候选图可见；pixel_grass 仍为 2 色完整满幅图案，pixel_jenny 横幅由 78×20 调至 91×23。其余人像、猫、风景、食物及像素图逐图尺寸与颜色见本地报告。
- 当前真实基准没有用户指定白猫和企鹅原图。白猫/企鹅合成图只作为通用轮廓、粉色局部和深色小特征压力测试，不能代替指定真机验收。照片仍为网格色块表达，不承诺照片级自然细节；黑白版画排线图仍是已知局限。
- 新增回归：单个/分离同色主体的尺寸差异、格内高对比描边与粉色少数模式在颜色预算下保留、既有像素图与细节行为。`flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=1` 全部 120 项通过；本地同图对照报告和总览图见 `D:\T3code\pindou-tools\bench413`，仍待真机验证。
- 本轮回归：`flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=1` 全部 123 项通过。12 张本地真实基准复核中，当前候选与上一版 v0.4.13 的尺寸、色数和视觉对照无回退；生成耗时仍在本地测试进程测量范围内，照片/版画限制不变。逐图复核及旧版/候选总览仅存本机 `D:\T3code\pindou-tools\bench413`。
- v0.4.13+29 Android/Windows 构建已完成，包内 Supabase URL/公开 key 检查通过、无服务端密钥；APK `versionName=0.4.13`、`versionCode=29`。APK 签名 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5` 与既有发布一致。资产 SHA-256：APK `f30640e0488382dfaaa39e5a5c51fa3ac0feffbb03e3ef01ead0053b42190bbc`；Windows ZIP `d17e942adad07d88fd3f9f3dac947b126b8cc4ca1890a02397ff6070b7710882`；SHA256SUMS.txt `f1a1db71994986f63f4127a129ae0f10965377b40f0d6ceb20f5caa34878ca9b`。提交 `d8d7c5e` 已推送，GitHub Actions run `52741079234` Analyze/Test 通过；v0.4.13 Release 已更新为 Latest、非预发布、三资产齐全，并标注待真机验证。

## v0.4.12 · 内容复杂度尺寸与细节保留（本次）

- 默认结果长边下限/上限改为 52–104；复杂度估算继续基于图像内容，并在高有效颜色丰富度时上调网格参考，界面“更简单/更精细”沿当前长边约增减 6 格。色号开关、高亮和背景处理路径未改。
- 区域量化锁定高对比、紧凑、具格内面积证据的少数模式；低色数图中重复出现的紧凑高对比模式也会在区域聚类合并前受到保护。锁定格贯穿空间规则化和孤立格清理，最终仍纳入色号与用量统计。
- 像素原生网格判断改按加边后的最终长边校验 52–104，避免矩形网格被单边阈值误拒。
- 本机 20 张真实图同输入对照 v0.4.11 与候选（基准素材/诊断输出只留本机 `D:\T3code\pindou-tools\bench412`，不进仓库）。候选尺寸/色数摘要：熊抱兔子 78×78/12 色（基准 42×42/12 色）；pixel_grass 54×54/2 色（基准 42×42/2 色，重复纹理保留到 286 格，基准 164 格）；pixel_jenny 78×20/11 色（基准 68×17/11 色）；coffee 插画 72×48/12 色（基准 48×32/11 色）；pizza 插画 78×59/16 色（基准 68×51/16 色）。完整逐图尺寸/色数/豆数/耗时与对照图只存本机基准目录。
- 针对性回归覆盖高对比少数模式跨清理保护、重复稀疏模式不被区域合并吞掉、有效颜色细节提高尺寸及最终长边限制。`flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=1` 全部 117 项通过；`git diff --check` 通过。
- 真实图基准目录当前没有用户指定的白猫与企鹅素材；熊抱兔子、白猫、企鹅三图逐项前后验收尚未完整完成。不得把本机猫照片结果当作白猫验收，也不得声称真机效果已验证。该项待素材/真机验收。
- GitHub Actions [run 52694914508](https://github.com/liquor8486/pindou/actions/runs/52694914508) Analyze/Test 均通过。Android/Windows Release 构建成功，包内公开 Supabase URL/key 检查通过；APK versionName `0.4.12` / versionCode `27`。APK 证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.11 一致。
- Release 资产：`build/release-v0.4.12/PinDou-android.apk`（63,153,710 字节，SHA-256 `fb7210b294aa612cede65a1080411f0879760b50ca8e574893b79ba486a0f68a`）；`PinDou-windows-x64.zip`（14,306,208 字节，SHA-256 `506bfa66dd829ccac5dc46e478250c043f51c09ccc0568c9a9a7e1ee4c349a27`）；`SHA256SUMS.txt`（176 字节，SHA-256 `d999f258fac4bb2039e72e11ab26db3181c3a62795ecb32f5501af88027b8c91`）。清单内 APK/ZIP 摘要与文件重算及 GitHub Release API digest 一致。
- [v0.4.12 Release](https://github.com/liquor8486/pindou/releases/tag/v0.4.12) 已发布为 Latest、非预发布，三资产齐全，发布说明列出的摘要与资产一致，并标注白猫/企鹅验收素材缺失及 Android 真机待验证。代码提交 `b882a92735ed7724c316431b0c16932a109c521e`；之后仅补发版状态文档。Android 真机视觉验收待验证。

## v0.4.11 · 自由画布操作区整理

- 移除自由画布设置页整块实时预览，板型、尺寸与色系配置保留。
- 编辑画布取消圆角裁剪，方形画布四角可直接点按落豆。
- 撤销、适配、设置从标题栏菜单移至画布下方，改为独立玻璃态横向操作卡；相应操作行为未变。
- 新增 widget 回归：设置页不显示实时预览；编辑页三个操作入口位于画布下方且可用；方形画布左上角能落豆。
- `flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=1` 全部 113 项通过；`git diff --check` 通过。
- Android/Windows Release 构建成功，包内 Supabase 公开配置检查通过；APK versionName `0.4.11` / versionCode `26`。签名证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与既有发布签名一致。
- `build/release-v0.4.11/`：APK（63,120,942 字节）SHA-256 `0065f2e4fbfd03f22aaed76f6f6454218cfe2e1c416797bfaae94299f0770b35`；Windows x64 ZIP（14,296,767 字节）SHA-256 `f668bbde7db8cfc0a6e6632415e047bd0f37e182eae28f01d39c23ab19efc5ef`；`SHA256SUMS.txt` 内两项值已复算匹配。
- GitHub CI 与 Release 状态：待提交推送后核验；Android 真机视觉与四角触控体验待设备验证。

## v0.4.10 · 自由画布编辑页布局优化

- 自由画布预览区改为按画布实际宽高比紧凑布局，去掉上下多余空白边；方形、横向和纵向画布均保持比例，缩放/平移与落豆逻辑不变。
- 标题栏只保留一个“画布工具”入口，撤销、适配画布和画布设置收纳其中；元信息行改为轻量豆数摘要，避免右上角小按钮堆叠。
- 快捷豆色栏改为统一玻璃卡片，快捷色减少为六个代表色并保留当前色与“更多豆色”入口。
- `flutter analyze --no-pub` 通过；全量 `flutter test --no-pub --concurrency=1` 112 项通过；Android 真机视觉效果待验证。
- 本机 APK/Windows Release 构建及包内 Supabase 公开配置检查通过。APK 为 versionName `0.4.10` / versionCode `25`，证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与既有版本一致。
- 资产位于 `build/release-v0.4.10/`：APK（63,120,970 字节）SHA-256 `88cddc4a00082a0fac68394f55ee21eaabc5e87f5a3b715c69cc8ef4dba0df09`；Windows x64 ZIP（14,294,151 字节）SHA-256 `5160fc53f49e95a8dc33d1f61a2099b1405b885904f3a099919c55ea1147229b`；`SHA256SUMS.txt` SHA-256 `3c5520e55cf85326b6e88fb6359f8fcd3e92bce4848c056f48a434fa9aaad89a`，清单内 APK/ZIP 值已复算一致。

## v0.4.9 · 自由画布预览清晰化

- 保留现有画布数据结构、落豆、保存、导出和同步逻辑，只调整自由画布的可视呈现。
- 设置页板型改为独立选择卡，常用尺寸改为 3 列卡片并显示 36×36、52×52、78×78、104×104、156×156、200×200；自定义仍可输入 1–256。
- 实时预览绘制网格、插槽点阵和更清晰的板型轮廓；编辑页绘制细网格、十格分区线和稀疏坐标标记，避免空白画布“什么都看不到”。
- `flutter analyze --no-pub` 通过；全量 `flutter test --no-pub --concurrency=1` 112 项通过；GitHub Actions Analyze/Test 通过。Android 真机视觉效果待验证。

## v0.4.8 · 画布设置与提示栏布局优化（本次）

- 自由画布设置保留原有板型、尺寸、色系和创建流程，仅重排为「选择板型—实时预览—常用尺寸—豆子品牌与色系」的分区式玻璃态布局。
- 实时预览显示板型轮廓、网格点阵、实际宽高与有效豆位；大尺寸预览限制点阵绘制步长，不改变画布数据或落豆逻辑。
- “已是最新版”提示使用专用定位，贴近应用底部导航栏上方；普通成功、错误和信息提示仍使用原有浮动位置。
- 新增画布设置布局与底部导航上方更新提示的 widget 回归测试。
- `flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=1` 全部 112 项通过。
- Android Release APK：`build/release-v0.4.8/PinDou-android.apk`，62,547,530 字节，SHA-256 `d39919b8ac95604081e36786eefaa1131b9340a076e6b3e324cd7cfffb09513b`；包名 `com.liquor8486.pindou`、versionCode `23`、versionName `0.4.8`。Android 真机视觉效果待验证。
- Windows x64 ZIP：`build/release-v0.4.8/PinDou-windows-x64.zip`，14,216,507 字节，SHA-256 `639422df4603fdce13828d0838eb2ab1806b453ba0292d2bc35267401c788c06`；`SHA256SUMS.txt` 自身 SHA-256 `b63bc1e71f4a71c40fea9096faa282fbb93c44ad970883b0f167465ec10f1255`，清单内 APK/ZIP 摘要已与产物复算匹配。
- Android/Windows 本机 Release 构建成功；GitHub Actions [run 52298997669](https://github.com/liquor8486/pindou/actions/runs/52298997669) 与最终文档提交 [run 52299370443](https://github.com/liquor8486/pindou/actions/runs/52299370443) 的 Analyze/Test 均通过。
- [v0.4.8 Release](https://github.com/liquor8486/pindou/releases/tag/v0.4.8) 已发布为 Latest、非预发布，目标提交为本节代码与文档记录提交。APK、Windows ZIP、SHA256SUMS 三资产齐全；GitHub API 的三项资产摘要与本地文件/校验清单一致。Android 真机视觉效果与 Windows 桌面交互仍待验证。

### v0.4.8 打包配置修正版

- **问题根因**：上一版发布命令没有传入 `--dart-define-from-file=supabase.local.json`，所以包内未编译 Supabase Project URL/公开 key，应用启动后按预期进入本地模式；不是登录或同步代码回归。
- 新增 `tool/build_release.ps1` 作为正式发布入口。脚本在构建前强制检查本地 `supabase.local.json` 存在、字段只能是 `SUPABASE_URL` 与 `SUPABASE_ANON_KEY`、URL 为 HTTPS 且 key 为公开 anon/publishable key；缺配置、字段异常或服务端高权限密钥时直接中止，不允许发布。
- APK 与 Windows ZIP 已用同一份本地配置重新构建，并扫描编译产物确认两项公开配置存在；未发现 `service_role` 或 `SUPABASE_SERVICE_ROLE_KEY`。`supabase.local.json` 仍被 Git 忽略，未进入仓库或资产。应用内登录入口不再因缺少编译配置而默认进入本地模式；Android 真机登录仍待验证。
- 本次只修打包配置，未修改 UI、图纸生成、数据同步或更新下载逻辑。
- 本地复核：`flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=1` 全部 112 项通过；Android/Windows Release 构建成功。
- 修正版资产已刷新到同一 v0.4.8 Release：APK `dad64ce859d3fabeb45547507003e14bdbc4f9d85f35ca2cd13446e5a7be37d9`；Windows ZIP `e251e0664cc3f78a1f1883442e868c85a96d14f32aedbe274421e7a4e512c191`；`SHA256SUMS.txt` `d5fcc09add1a52365716aa893e02c73133617b04b5f10cca6333d8eaed9d4af9`，三项均与 GitHub Release API digest 和发布说明一致。

## v0.4.7 · 个人中心信息架构整理（本次）

- 个人中心按「账号—实时摘要—常用功能—现有设置—关于」重新排版，继续使用 PinDou 暖砂玻璃态样式；未加入竞品功能或占位入口。
- 顶部账号卡显示头像占位、邮箱/未登录状态及登录/退出。未登录时邮箱表单保留在页内；顶部登录会将表单滚入视口。
- 摘要从当前可见图纸记录实时计算图纸数、色格总数和实际同步状态；数据仓库变更会刷新摘要，不使用演示数字。
- 作品空间、自由画布、社区和检查更新入口接入现有页面流程与更新校验逻辑。外观、图纸生成、隐私与同步三组偏好及版本/GitHub 信息保留。
- 回归测试覆盖真实图纸/豆数/本地状态与三个页面入口；检查更新沿用原有单测。
- 源码版本升至 `0.4.7+22`。`flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=2` 全部 110 项通过；`git diff --check` 通过。
- Android Release APK：`build/release-v0.4.7/PinDou-android.apk`，63,137,234 字节，SHA-256 `c1604a39284e7c6cd00b498637f78065f49931b6a596b18515cdc524ecc3e251`；包名 `com.liquor8486.pindou`、versionCode `22`、versionName `0.4.7`。签名证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.6 及既有发布签名一致。
- Windows x64 ZIP：`build/release-v0.4.7/PinDou-windows-x64.zip`，14,294,706 字节，SHA-256 `f93c05d0bc1c2fe723708a96473d0f1a3a7be0fdffdcb2011e2fc4b56e036504`。`SHA256SUMS.txt` 为 176 字节，SHA-256 `b14a5051644970c1192da1277290b73ae40163605117475e68dbc661a3885be1`；清单内 APK/ZIP 摘要已与产物重算匹配。
- APK/Windows 本机 Release 构建及 Android 验签已通过；最终文档提交的 GitHub Actions [run 52250259865](https://github.com/liquor8486/pindou/actions/runs/52250259865) Analyze/Test 均通过。
- [v0.4.7 Release](https://github.com/liquor8486/pindou/releases/tag/v0.4.7) 已发布为 Latest、非预发布，目标提交 `4f8623e7fb6dd84a4520d9258a2c6f6c40528c4b`。APK、Windows ZIP、SHA256SUMS 三资产均为 uploaded；GitHub API digest 与本地校验清单及 Release 说明中列出的三项摘要逐项一致。Windows 桌面运行和 Android 真机交互仍**待真机/设备验证**。

## v0.4.6 · 作品广场与设置页整理

- 作品广场移除标题栏刷新图标，改用下拉刷新；错误状态继续在列表内容区显示并支持重试。
- 作品空间同步不再弹出覆盖作品卡片的成功提示；同步状态与失败原因保留在页面内联栏。
- 个人中心设置按外观、图纸生成、隐私与同步分组，保留现有主题外观、颜色合并强度设置，并说明主体尺寸自动估算及本地图片处理/图纸同步范围。
- 清除仅供本地截图导航的临时代码，发布包不包含评审启动参数。
- `flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=2` 全部 109 项通过；`git diff --check` 通过。
- Android Release APK：`0.4.6` / versionCode `21`，包名 `com.liquor8486.pindou`，63,120,806 字节，SHA-256 `f6f3488dd68d0c8050a1f53bed6188fcbf0f348768b536c10a9e3bc4384f3118`。证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.5 一致。
- Windows x64 ZIP：14,292,267 字节，SHA-256 `d76226f00b9d05a01f29e4422805b03897baec731252fee3386982f81a9efb53`。`SHA256SUMS.txt`：176 字节，SHA-256 `9f46217cdb59c7251ae62ca56d2e75427373f969c9ed19dcb2a0fe2a4b360ff2`；清单内两项与本地产物复算一致。
- Android 真机交互待验证。

## v0.4.5 · 作品空间提示布局

- 移除作品空间标题栏右侧的同步按钮；保留下拉刷新及已有自动同步流程。
- 同步失败不再同时触发底部浮动提示，错误原因和“重试”仅留在标题下方的内联状态栏，避免遮住作品缩略图。
- 新增 widget 回归测试覆盖同步按钮移除、下拉刷新保留、失败提示不重复及重试点击。
- `flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=2` 全部 107 项通过；`git diff --check` 通过。
- Android APK `0.4.5` / versionCode `20`，包名 `com.liquor8486.pindou`；签名证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.4 相同。APK 63,120,594 字节，SHA-256 `61e63c40f6046d805ebf52deb9485879a156eb5f7c4067724052a7faaa7f6e73`。
- Windows x64 ZIP 14,293,170 字节，SHA-256 `19bfb3db2810e8751380a618b1e9c9ad6f550e257b59a10b274977bba40cbf90`；`SHA256SUMS.txt` 176 字节，自身 SHA-256 `a8b72c6b8063dd17cc4cba0519c9e85bb0518443b02f586b15d4f1bc3ee92342`，已复算匹配两项资产。
- GitHub Actions [run 52067443629](https://github.com/liquor8486/pindou/actions/runs/52067443629) Analyze/Test 均通过。 [v0.4.5 Release](https://github.com/liquor8486/pindou/releases/tag/v0.4.5) 已发布为 Latest、非预发布，三项资产齐全；GitHub API digest、`SHA256SUMS.txt` 与本地文件摘要一致。三条 Latest 直链均 HTTP 200 完整下载并复算匹配。Android 真机交互待验证。

## v0.4.4 · 全图分格、色号聚焦与自由画布同步

- **生成流程**：不透明图片不再执行背景移除或最大连通主体裁切，完整画面参与区域量化；只有原始 alpha 透明像素留作空格。此策略避免背景判定吞掉白色身体、粉耳朵及其他主体细节；代价是纯色背景会进入图纸并计入色号/用量。`illustration_snark` 黑白版画排线效果仍为已知局限。
- **图纸查看**：预览色号默认隐藏；新增显示开关和底部横向色号条。点击色号后仅该色保持原色、其他豆色淡化，再次点击取消。PNG 分享/导出保持原有带色号行为与格式。
- **版本读取**：个人中心和更新比较都从系统安装包元数据读取当前版本；系统插件读取失败时显示中文不可用状态并暂停版本比较。
- **自由画布**：自定义宽高与缩略图缓存上限提高至 256。新增幂等云端 SQL：`supabase/migrations/202612260001_free_canvas_dimensions_256.sql`，解除旧 29/52/104 `grid_size` 检查并把宽、高及兼容尺寸限制设为 1–256。78×78 载荷回归保留 `grid_size`、`width`、`height` 和空格。SQL 需要在 Supabase SQL Editor 执行；本轮只提供迁移，不声称已在线执行或端到端同步通过。
- **验证**：`flutter analyze --no-pub` 无问题；`flutter test --no-pub --concurrency=2` 全部通过（共 105 项）。合成回归覆盖白色主体、粉色特征与深色眼睛同时存在时仍能保留；不逐张重跑真实图片，自动化同时包含现有算法基准与组件测试。本轮变更仍需用户真机视觉、版本更新提示和实际云端 78×78 同步复核。
- **本地 Release 构建**：Android APK `0.4.4` / versionCode `19`，包名 `com.liquor8486.pindou`；签名证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.3 相同。APK 63,120,742 字节，SHA-256 `fb5d8a18a9642e69839a21c20022def3e68711234814a1a9e36c607dc932c7bd`；Windows x64 ZIP 14,288,077 字节，SHA-256 `a6a412c50324ee8924a7fa8de4102f9bcb52c28dee57119309961afcf4a225e3`；`SHA256SUMS.txt` 自身 SHA-256 `ff235a1d8fe2983db6836954b855c989880c1ad2b744d33e9e2fc7ca0febee3c`，文件内两资产摘要已复算匹配。
- **GitHub CI / Release**：提交 `d48fda665668842e3d7634d566e9023cf88ddb1d` 已推送；GitHub Actions [run 52061191137](https://github.com/liquor8486/pindou/actions/runs/52061191137) Analyze/Test 均通过。[v0.4.4 Release](https://github.com/liquor8486/pindou/releases/tag/v0.4.4) 已发布并确认是 Latest、非预发布，三资产齐全。GitHub API digest 与本地摘要、发布说明 SHA-256 一致；三条 latest 直链均完整下载并复算匹配。发布说明如实标注待真机验证、线上迁移尚未执行以及纯色背景会保留并计入用量。

## v0.4.3 · 自由画布独立编辑流程

- 首页不再直接显示占空间的小画板，改为「自由画布」入口；点击后先选板型、宽高和 MARD 色系，再进入独立全屏编辑页。
- 独立页用更大的可用视口展示画板，支持单指连续落豆、双指缩放/平移、视图复位、擦除、撤销、选色、保存到作品空间；未保存时退出会二次确认。
- widget 测试覆盖：首页无嵌入画板、配置后进入编辑页、取消配置、双指缩放/平移后复位，以及保存矩形/六边形画布。
- `flutter analyze --no-pub`：通过；`flutter test --no-pub --concurrency=2`：99 项通过；`git diff --check`：通过。
- Android APK 和 Windows x64 Release 构建成功。APK 为 `0.4.3` / versionCode `18`，包名 `com.liquor8486.pindou`；Android 签名 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.2 相同。APK 63,153,494 字节，SHA-256 `e0a6a55e94ccc0c9d3539e95abb2feac7e416e7884fe6e63bdd490c4f92962e3`；Windows ZIP 14,291,522 字节，SHA-256 `f43396621d1485f0c7ee4c5d0be43944f94654c0a8bdf60a226d1a73d01e127d`；`SHA256SUMS.txt` 自身 SHA-256 `614dae29b871215dd759214a72b87193454031c10ce829fa95b08ca7b4528c6d`，校验清单已重算核对。
- GitHub Actions CI（[run 51971205358](https://github.com/liquor8486/pindou/actions/runs/51971205358)）Analyze 与 Test 均通过；源码提交 `6d3b70d` 已推送。 [v0.4.3 Release](https://github.com/liquor8486/pindou/releases/tag/v0.4.3) 已发布为 Latest、非预发布，含 APK、Windows x64 ZIP、SHA256SUMS.txt 三资产；GitHub API digest 与本地校验清单一致，三条 Latest 资产直链均返回 HTTP 200。Android 真机交互待验证。
- 本地 Supabase 配置仍被 Git 忽略，未纳入提交。

## v0.4.2 · 完整自由画布

- 自由画布支持方形/正六边形/圆形、52/78/104 常用尺寸与自定义宽高、可用豆位预览及 MARD 色系筛选。
- 支持拖动连续绘制、擦除、撤销、全色卡选色和保存；形状之外的单元格保持为空格，设置变更前保护未保存作品。
- `flutter analyze --no-pub` 无问题；全量测试 99 项通过。GitHub Actions [run 51954345158](https://github.com/liquor8486/pindou/actions/runs/51954345158) 对自由画布代码通过。
- Android Release APK 为 63,153,334 字节，版本 `0.4.2` / versionCode `17`，包名 `com.liquor8486.pindou`。APK 验签通过，签名证书 SHA-256 为 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.1 相同；真机覆盖安装仍待验证。
- Windows x64 ZIP 为 14,286,180 字节。资产位于 `build/release-v0.4.2/`：APK SHA-256 `9a74437c8b2a539238873f5e0454419d3b208ac5f96efb72116dcadf43120f4a`；Windows ZIP SHA-256 `e4114a2cc96da0bec0fbe3992c83ea3587e5ede1e07ce1df78c280a3699f1014`；`SHA256SUMS.txt` 自身 SHA-256 `41b3a5c9bd88a398707aee84afdcf0a967fa35b28f9af61fb33b952ac084a4fc`。校验清单对 APK 和 ZIP 重算一致。
- [v0.4.2 Release](https://github.com/liquor8486/pindou/releases/tag/v0.4.2) 已公开并标为 Latest、非预发布，含上述三资产。GitHub 记录的三项资产 digest 与本地值一致；三个 latest 直链均以 1 字节 Range 请求返回 HTTP 206，未把部分响应描述成完整重下载。Android 真机交互**待真机验证**。

## v0.4.1 · 磨砂琉璃品牌图标与暖砂羊脂界面升级

- 品牌图标升级为磨砂琉璃拼豆底板风格，已同步替换 `assets/brand/pindou.png`、`assets/brand/pindou.svg`、Android `mipmap-mdpi`～`xxxhdpi`（含 `ic_launcher` 与 `ic_launcher_round`）及 Windows `app_icon.ico`。
- 界面统一升级为融入背景的「暖砂羊脂 · 羊绒暖石」同色系磨砂工作室风格（深色模式采用暖咖烟熏曜石）：首页自由画布升级为带立体插销槽与中空拼豆质感的拟物底板及单排莫兰迪 MARD 色盘，作品空间、作品广场、图纸生成用量清单、裁剪页与个人中心同步升级磨砂卡片与立体中空拼豆色块；作品缩略图与图纸预览本身保持不模糊。
- 本地验证：`flutter analyze --no-pub` 无问题，96 项测试通过；构建号 16（`0.4.1+16`）。Android Debug 签名证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.4.0 一致；两项公开 Supabase define 已在编译产物核验，无 `service_role`。
- 发布资产（`build/release-v0.4.1/`）：`PinDou-android.apk`（62,972,726 字节，SHA-256 `eac066475aa16607e3d25f69b43359804d83272ae8c1fcd13254aef6f65dbb6e`）；`PinDou-windows-x64.zip`（13,970,609 字节，SHA-256 `4599df05dc2797e6b47ef9d7fa0ba7f7ad59ca6eefb878474fa2f4269976495f`）；`SHA256SUMS.txt`（174 字节，SHA-256 `304fe489b25c7cf4ddae53c74288c010b4594db20e499ee4b2744b68e858a4a3`）。Android 真机覆盖安装与视觉体验仍**待真机验证**。

## v0.4.0 · 工作室导航与玻璃按键

- 创作、作品空间、社区、我的采用底部四项导航。底部导航、导入入口、同步和刷新采用局部磨砂玻璃；作品缩略图与色格本身不模糊。
- 首页自由画布支持点划上色、撤销、擦除与保存；移除制作流程提示。图片生成、像素网格生成、规则彩色网格识别、公开图片链接导入直接放在画布下。色号图按格底色匹配 MARD 并先核对，不是通用图例文字 OCR；分享页没有公开配图时可改用相册。私人图纸可搜索、等比预览。社区仅在用户确认后发布选中的图纸快照，可单独撤回。
- 发布配置的社区读取接口返回 404；社区迁移已随源码提供，服务端待部署，跨账号联机发布/撤回和 Android 真机视觉效果待验证。

- 本地发版检查：分析无问题，96 项测试通过；构建号 15。安卓真机覆盖安装仍待验证。

## v0.3.2 补充修复（本次发布内容）

- 压缩后仍保留明显色块边界的插画，分类时结合 95% 主色覆盖数量与边缘密度，避免走照片量化路径；平滑低纹理渐变继续归照片，像素画仍走逻辑网格。使用用户所附熊兔原图本机复核：分类为插画、背景移除，39×48、12 色、1,360 颗；用户所附像素图仍分类为像素画，25×32、7 色、478 颗。原图未复制进仓库。
- 图纸查看器使用不受视口约束的原始矩形画布，并按比例包含显示；图纸库缩略图继续 `BoxFit.contain`。矩形预览 widget test 覆盖 3×2 画布比例，避免图纸本身被压成视口的正方形。
- 同步及其他面向用户的异常不再输出原始英文 SDK 文本；更新状态码也用中文说明。用户已确认在 Supabase SQL Editor 执行矩形字段迁移 `supabase/migrations/202612140002_ensure_rectangular_pattern_columns.sql`；本机匿名 REST 复核仍返回 `patterns.height` 缺失，故当前配置对应项目的 schema/cache 尚未可见，云同步恢复与 Android/Windows 端到端仍标为**待验证**，不宣称已验证。
- `flutter analyze --no-pub`：通过。`flutter test --no-pub --concurrency=1`：93 项全部通过。Android 真机未验证。

## v0.3.2 发布验收

- 保留并发布跨图像类型结构一致性与细节采样改动；没有重做前端、数据结构、导出、同步或更新链路。
- 插画、线稿和照片走共享的 CIE Lab 区域量化与四邻格一致性优化；惩罚在平坦区域生效、随强源图边缘衰减。轮廓/细节阶段改色的格子保留原区域根，不被后续空间优化覆盖。
- 像素画保留确定性逻辑格/相位采样和 Lab 聚色；增加重复次色模式的全图支持判据（至少 8 格且跨 3 个象限），孤立次色单点不提升。该重复纹理分支仅在未识别到已分离主体时启用；不依赖指定图片、坐标或色号。
- 新增测试覆盖 near-color 棋盘格收敛、强边缘保留、跨图像类型孤立色清理，以及像素画重复少数色保留/稀疏孤点抑制。`flutter analyze --no-pub` 无问题，全量 `flutter test --no-pub --concurrency=1` 93 项通过。
- 本地回归包含 12 张许可基准图 + 3 张用户提供输入，均走生产生成器；逐图图纸与指标在仓库外 `D:\T3code\pindou-tools\cross-family-review\current-release-candidate\`。14 张前后配对输入的孤立异色格代理计数合计 3,496→1,061（−69.7%），总豆数与尺寸不变；pixel_grass 为 42×42、2 色、1,764 颗（此前 1 色），重复纹理可见。该代理指标不能替代人工视觉判断。
- 前后联系表：`D:\T3code\pindou-tools\cross-family-review\current-final2-comparison.png`。熊的粉色腮红已在对照图确认保留；真人/宠物照片、线稿仍有颗粒与暗部简化，尚不能宣称所有图片都达到同一视觉质量。浅色/白色主体细节的 Android 真机验收由用户执行，状态为**待真机验证**。 `illustration_snark` 的黑白版画排线噪点仍是已知局限。
- 自动化验证：`flutter analyze --no-pub` 无问题；全量测试 93 项通过。Release 将标注待真机验证，不把桌面/合成检查写成真机通过。
- Release 构建：Android APK 与 Windows x64 ZIP 均成功；APK 包名 `com.liquor8486.pindou`、versionName `0.3.2`、versionCode `14`。APK Android Debug 证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.3.1 相同。
- 发布资产（本地构建，目录 `build/release-v0.3.2-final2/`）：APK 61,640,022 字节，SHA-256 `b977f9729babfef698c02e690cd36958f7857213efc7e5406ec33af17552b56c`；Windows ZIP 13,871,830 字节，SHA-256 `ad3418f9f3743c6932d92e39d5a3c4dd10c8eb8de55038ced4ba8b4a91215dfd`；`SHA256SUMS.txt` 自身 SHA-256 `4f02af9eac7f0d399e4b70db5d71425c32e42d474039ef98220b00c48e2ac756`，清单与两项资产匹配。
- GitHub CI：Analyze 与 Test 均通过（[run 51600910021](https://github.com/liquor8486/pindou/actions/runs/51600910021)）。[v0.3.2 Release](https://github.com/liquor8486/pindou/releases/tag/v0.3.2) 已刷新为 Latest、非预发布；含 APK、Windows ZIP、SHA256SUMS.txt 三资产。Release API digest 与本地 SHA-256SUMS 逐项一致；三个 latest 直链均可访问，APK/ZIP 的 Range GET 各返回 4,096 字节，`SHA256SUMS.txt` 完整 GET 为 173 字节且内容匹配。当前环境对两个大二进制完整 GET 偶发连接重置，因此不把 Range 响应称为完整重下载；API digest 与本地构建哈希已逐项核对。
- 本地原图、基准诊断未纳入公开提交或 Release 资产；Android 真机与白色/浅色主体细节仍由用户验收，**待真机验证**。

## v0.3.1 真机验收修复

本轮从已发布 v0.3.0 开始，只修复背景空格、人物对齐/轮廓和用量清单滚动；未重做自适应尺寸、数据结构、导出、同步或更新链路。

### 变更

1. **真机路径与基准路径一致**：`image_picker` 不再传入会触发压缩的 `imageQuality`；默认“使用此裁剪”若覆盖整张图直接返回原始字节，与首页自动生成使用同一输入。
2. **背景空格保真**：主体裁图先转换成 RGBA 再写掩膜；量化时透明采样保持空格，不会回填 H2。主体内部白色仍是有色格。空格语义沿用现有 `PatternSheet`、用量、PNG 和本地/云端 JSON。
3. **人物对齐**：主体场景启用确定性小范围网格相位搜索；以源图边缘/细节覆盖评分选择偏移，区域色块使用一致的候选中心并保留连续轮廓。复杂度从已保留主体估算，并按耐久主色忽略抗锯齿低频颜色。
4. **用量滚动**：`PatternResultTabs` 不再嵌套 `ListView`；用量清单完整展开，由结果页外层唯一纵向 `ListView` 负责滚动，导出按钮位于同一滚动流中。

### 真机同路径（Windows/widget 模拟选择器）验收

输入：`D:\T3code\pindou-tools\real-corpus\illustration-bear.png`，通过 `HomePage → ImagePicker fake → PatternPage → CropPage 默认确认 → 生成`，不是 Android 真机。

| 档位 | 尺寸 | 色数 | 豆数 | 透明空格 | H2 是否出现 | 视觉复核 |
| :--- | :---: | ---: | ---: | ---: | :--- | :--- |
| 默认 | 44×54 | 14 | 1,731 | 645 | 否 | 熊/兔主体居中，兔白区与空格可区分，眼鼻/耳朵可见，棕色成片，角落花朵未保留 |
| 更精细 | 48×60 | 14 | 2,099 | 781 | 否 | 比例保持，细节更密，透明空格仍可见 |

对照图、原图并排图和 metrics 只保存于仓库外 `D:\T3code\pindou-tools\accept031\`，没有提交基准原图或诊断文件。默认裁剪输出与首页自动生成逐格一致；RGB 无 alpha 回归同时断言：空格不计 inventory、PNG 透明、PatternRecord 同步往返保留 `null` 空格。桌面核心五图复核结果（仓库外）为熊兔 44×54/14 色/1,731 颗、pixel_grass 42×42/2 色、pixel_jenny 68×17/10 色、pizza 51×68/14 色、coffee 68×54/12 色；原图不上传。

### 验收状态

| 项目 | 状态 | 结果 |
| :--- | :---: | :--- |
| `flutter analyze --no-pub` | ✅ | `No issues found!` |
| `flutter test --no-pub --concurrency=1` | ✅ | 83 项通过 |
| Android Release APK | ✅ | `build/release-v0.3.1/PinDou-android.apk`；`0.3.1` / versionCode `13`；APK 证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.3.0 一致 |
| Windows Release ZIP | ✅ | `build/release-v0.3.1/PinDou-windows-x64.zip`；包含 Windows Release runner |
| 本地资产校验 | ✅ | APK `55e32f7d557983f13ddba0ac0583e2bc3341aedbb7313dab987cde71b46dd65b`；ZIP `ee952ad5f1726d4e04150a95f190c0e0ba94441d6cdbb276770cc969b654b252`；清单自身 `7e557adff7cd83e86fbd599cf870e31b6c918b406271840a0328fd28861ce4d0` |
| 真机同路径验证 | ⏳ | Windows/widget 选择器模拟已完成；Android 真机录屏待验证 |
| CI | ✅ | [Flutter CI run 51087213366](https://github.com/liquor8486/pindou/actions/runs/51087213366)：Analyze 与 Test 通过 |
| Release v0.3.1 | ✅ | [Latest 非预发布 Release](https://github.com/liquor8486/pindou/releases/tag/v0.3.1)；APK / Windows ZIP / `SHA256SUMS.txt` 三资产齐全，GitHub asset digest 与清单一致；latest 三条直链完整下载并复算一致 |

### v0.3.1 Release 资产

| 资产 | latest 直链 | SHA-256 |
| :--- | :--- | :--- |
| Android APK | [PinDou-android.apk](https://github.com/liquor8486/pindou/releases/latest/download/PinDou-android.apk) | `55e32f7d557983f13ddba0ac0583e2bc3341aedbb7313dab987cde71b46dd65b` |
| Windows x64 ZIP | [PinDou-windows-x64.zip](https://github.com/liquor8486/pindou/releases/latest/download/PinDou-windows-x64.zip) | `ee952ad5f1726d4e04150a95f190c0e0ba94441d6cdbb276770cc969b654b252` |
| SHA256SUMS | [SHA256SUMS.txt](https://github.com/liquor8486/pindou/releases/latest/download/SHA256SUMS.txt) | `7e557adff7cd83e86fbd599cf870e31b6c918b406271840a0328fd28861ce4d0` |

## v0.3.0 自适应主体图纸收尾

默认生成改为识别主体并依据主体宽高比输出矩形网格；alpha 空格与可靠识别的边框背景保持透明，不计入用量；旧正方形图纸继续兼容。本轮背景决策以边界颜色及前景空间分布综合判断，并写入本地诊断；满幅纹理不会因某个边界主色占比高而误删。仅当置信度足够时执行背景去除和最大连通主体保留；不确定的实物照片保留整图。

核心五图结果（本地真实图集；基准原图、诊断 JSON 和生成对照图均保留在仓库外 `D:\T3code\pindou-tools\benchmark-v030\results-core5-spatial-20261214-02`）：

| 样例 | 尺寸 | 色数 | 豆数 | 耗时 | 去背景 | 四项空间诊断：边界主色占比 / 前景触边率 / 最大连通块占比 / 前景包围盒面积比 |
| :--- | :---: | ---: | ---: | ---: | :---: | :--- |
| 熊抱兔子 | 44×54 | 14 | 2,376 | 707 ms | 是 | 0.529 / 0.053 / 0.909 / 0.963 |
| pixel_grass | 42×42 | 2 | 1,764 | 551 ms | 否 | 0.922 / 0.063 / 0.003 / 1.000 |
| pixel_jenny | 68×17 | 16 | 1,156 | 84 ms | 否 | 0.466 / 0.238 / 0.213 / 0.994 |
| pizza | 51×68 | 16 | 3,468 | 745 ms | 否 | 0.119 / 0.415 / 0.943 / 1.000 |
| coffee | 68×54 | 13 | 3,672 | 597 ms | 否 | 0.093 / 0.265 / 0.976 / 1.000 |

熊兔边界四侧与背景色近似覆盖率为 top 0.949、right 0.888、bottom 0.949、left 1.000；主体前景不触边，主连通块占比 0.909；最终去除了边框背景和两个与主体分离的底角花朵。pixel_grass 虽然边界主色占比 0.922，但前景不成单一连通块（0.003），因此判为满幅纹理并完整保留。coffee / pizza 边界色分散、背景置信度不足，保留整图避免误挖主体；杯碟和披萨仍完整可辨。五张对照已逐图检查，满幅绿色纹理可见、横幅比例保留。逐图数值见上述本地 metrics 文件。

| 项目 | 状态 | 结果 |
| :--- | :---: | :--- |
| 主体 / 满幅纹理回归测试 | ✅ | 熊兔走去背景路径，pixel_grass 走整图保留路径；含四项空间诊断字段断言。 |
| `flutter analyze --no-pub` | ✅ | `No issues found!`。 |
| `flutter test --no-pub --concurrency=1` | ✅ | 80 项通过。 |
| 核心五张视觉门禁 | ✅ | 熊兔、pixel_grass、pixel_jenny、pizza、coffee 均复核；真实照片与线稿等非阻断类型限制不宣传成插画级干净。 |
| Android APK | ✅ | `build/release-v0.3.0/PinDou-android.apk`，61,427,030 字节；`com.liquor8486.pindou` / `0.3.0` / versionCode `12`；本地 Supabase URL 与 publishable key 均在负载中，未发现 `service_role`。 |
| Windows ZIP | ✅ | `build/release-v0.3.0/PinDou-windows-x64.zip`，13,842,497 字节；含 `pindou.exe`、Flutter runtime 与资源；本地 Supabase define 已核验。 |
| Android 签名 | ✅ | Android Debug 签名证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.2.9 相同。 |
| SHA-256 | ✅ 本地 | APK `3930202a281a88b054d6e601197c5cc73731a2c3162e2c8bbbc834c7fc2b8915`；Windows ZIP `12b4ac6175ec28b3dd549144a5ba3c8372cced9cbb178360afc56bb4486bb3fe`；SHA256SUMS.txt 自身 `8d1fddce3ac62cc85742c00500ca330624736c05583599fece7cf887b25bc2b8`。清单已重算验证前两项。 |
| Commit / push | ✅ | `7b2ca26` 已推送至 `main`；本地配置文件不在 Git 跟踪列表。 |
| GitHub CI | ✅ | [Flutter CI run 50788051797](https://github.com/liquor8486/pindou/actions/runs/50788051797) 的 Analyze 与 Test 均通过。 |
| GitHub Release | ✅ | [v0.3.0](https://github.com/liquor8486/pindou/releases/tag/v0.3.0) 已公开、Latest、非预发布；APK / Windows ZIP / SHA256SUMS 三资产已上传。 |
| Latest 直链 | ✅ | 三项均完整 GET 成功；下载副本大小分别为 61,427,030 / 13,842,497 / 174 字节。下载 APK 与 ZIP SHA-256 均匹配 SHA256SUMS，发布资产与本地构建哈希一致。 |
| Android 真机 | ⏳ | **待真机验证**；未把桌面图像基准或自动化测试当作设备验收。 |

## v0.2.9 最终候选发布收尾

用户接受当前候选，不再调参或更改架构。正式版本保留通用紧凑高对比细节锁定和已验证的 Lab 缓存/预计算/早停性能优化。固定 12 图本机语义评估：29×29 命中 61/66，52×52 命中 64/66；纹理感知平坦区异色率 ≥15% 为 0/24；104×104 中位耗时 650 ms。29×29 个别小细节可能被合并，后续可手动编辑补正。基准原图、语义标注、诊断代码未纳入仓库。

| 项目 | 状态 | 结果 |
| :--- | :---: | :--- |
| 版本与文档 | ✅ | `pubspec.yaml` 升至 0.2.9+11；README、CHANGELOG、PROGRESS 已记录算法变化、基准结果和 29 格小细节限制。 |
| `flutter analyze --no-pub` | ✅ | `No issues found!`。 |
| `flutter test --no-pub --concurrency=1` | ✅ | 全部 62 项通过。 |
| Android Release APK | ✅ | 使用本地 `supabase.local.json` 构建，61,804,398 字节；包名 `com.liquor8486.pindou`、应用名 PinDou、版本 `0.2.9` / versionCode `11`。两项 Supabase define 均在 APK 编译负载中；未发现 `service_role` 字符串。配置文件未跟踪。 |
| Windows Release ZIP | ✅ | 使用同一未跟踪本地配置构建，13,877,425 字节；ZIP 内含 `pindou.exe` 与 `data/app.so`，两项 Supabase define 均在编译负载中；未发现 `service_role` 字符串。 |
| Android 同签名 | ✅ | APK 使用 Android Debug 签名；证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.2.8 APK 相同。实际覆盖安装仍待真机验证。 |
| Release 资产 SHA-256 | ✅ 本地 | APK `eae36bc8e70fcf3151b0af3f197517c60e99ee9f47abd2c6c9c2e33e678a0b31`；Windows ZIP `413c790c33054e467cbd2d71304e2e63a7d7958b44fb0f6580bace324d9cc193`；SHA256SUMS.txt 自身 `d779bd0da54d78aa7faf10e49f916174ae4dcfeed43ea54aa1923f922d2b8f6c`。清单包含并匹配 APK/ZIP 的重算值。 |
| GitHub CI | ✅ | [Flutter CI run 50640288287](https://github.com/liquor8486/pindou/actions/runs/50640288287) 对当前文档提交 `55f9e43` 的 analyze 与 test 均通过；算法/版本提交 `56d3d64` 的 CI 也通过。 |
| GitHub Release | ✅ | [v0.2.9](https://github.com/liquor8486/pindou/releases/tag/v0.2.9) 已公开、Latest、非预发布；保留 v0.2.8，APK/Windows ZIP/SHA256SUMS 三资产已上传。GitHub asset digest 与本地 SHA256SUMS/构建资产的三项摘要一致。 |
| Latest 直链下载复核 | ⚠️ 部分验证 | `SHA256SUMS.txt` latest 直链完整 GET 返回 HTTP 200，174 字节且哈希匹配。APK 和 Windows ZIP 的 latest 直链 Range 请求均返回 HTTP 206、4,096 字节；完整 GET 在本机网络中连接重置/超时，未能完整重下。GitHub 已确认两项资产 uploaded，资产大小与 API digest 均匹配本地构建值；不把 Range 响应冒充完整下载验证。 |
| Android 真机 | ⏳ | **待真机验证**；未把桌面构建或自动化测试当作设备验收。 |

## v0.2.9 第二阶段三轮 A/B（2026-12-14；停止，未发布）

保留既有未提交候选作为基线；针对低频高对比细节经过最多三轮单变量 A/B。三轮结束后未达到发布线，因此没有改版本号、构建、提交、推送或发布。所有原图和派生图均在 D 盘 D:\T3code\pindou-tools\bench28\ 外部工具目录，未放入仓库。

| A/B | 单变量 | 结果（12 张 / 24 个网格） | 结论 |
| :--- | :--- | :--- | :--- |
| R1 | 将紧凑高对比次模式证据扩展为跨层保护 | 细节代理 29：27/51、52：57/100；入色数目标 10/24；≥15% 平坦异色网格 9/24；杂点 17/36；104 中位 682 ms。当前候选基线为 28/51、57/100、8/24、9/24、17/36、650 ms。 | 色数略回升但细节未改善，不保留。 |
| R2 | 次模式证据只用于末端稀有色与连通域清理 | 细节 27/51、57/100；入目标 10/24；超标网格 9/24；杂点 17/36；104 中位 721 ms。 | 较 R1 汇总无改善，不保留。 |
| R3 | 显著性次模式进入色板选择 | 细节 27/51、57/100；入目标 10/24；超标网格 9/24；杂点 16/38；104 中位 656 ms。 | 29 网格杂点少 1，但 52 网格多 2，细节不变，不保留。 |

当前候选仍有 52 格细节 57/100（发布线 ≥84/100）、平坦异色 ≥15% 网格 9/24（要求 ≤4/24）；熊兔 29 格虽有可见黑眼，鼻/脸仍不稳定。R3 未通过视觉和指标验收，停止调参，不发布。

详细同集汇总、逐图逐网格表、A/B 收益与副作用、对照图、阈值口径及诊断边界见本机报告 D:\T3code\pindou-tools\bench28\phase2\REPORT.md。对照图为同一 4 个样本的 v0.2.8 / 当前候选 / R3 三列，位于 phase2-comparison.png。自动细节代理不是人工格级参考；本轮没有逐格输出 sampled/cleanup/spatial/final 锚点存活计数，也没有高细节孤立格的独立指标，故均不宣称通过。

最终算法文件恢复到本阶段开始时快照 phase2/base.dart，SHA-256 E54F29C7B19BBECC1DA7768061F74CD4D4854545FED3F6DAC754139F7DED15CF，保留用户既有候选；其他本地改动保留。最终快照验证：flutter analyze --no-pub 输出 No issues found!；flutter test --no-pub --concurrency=1 共 61 项通过。v0.2.8 Latest 未更改。

## v0.2.9 细节保护三轮收尾（2026-12-14；仍未发布）

本轮没有重做或撤销既有本地候选，只针对“色块变干净但小细节被过度合并”做了三轮通用调整。最终保留了：原图紧凑高对比主色簇的持久保护掩码、平滑前原始区域回退、以及带 Lab 距离门槛的稀有色合并。基准原图和派生图仍只在 `D:\T3code\pindou-tools\bench28\`，没有复制进仓库。

### 层级定位

| 层级 | 熊兔 29×29 观察 | 结论 |
| :--- | :--- | :---: |
| 采样前平滑 | 原始图中混合深色簇在 `protectDetail=false` 时被平滑采样替换；会吞掉眼/鼻候选。 | 参与原因 |
| 色号聚类/预算 | 初始候选中黑色细节仍能进入 sampled 阶段，但部分小色号没有稳定占用色板名额。 | 次要原因 |
| 空间惩罚 | 诊断阶段黑色格在 spatial 阶段仍存在，说明该单格的直接消失不是空间迭代主因；最终候选已对保护格豁免。 | 非主因 |
| 连通域/稀有色清理 | 诊断中黑色格从 sampled → cleaned → spatial 都存在，complete 阶段被 `_mergeRareColors` 合并消失。 | 直接主因 |

### 三轮同集对照

指标为 12 张真实图、29/52 两种网格的自动代理；平坦区异色率/杂点越低越好，细节保留越高越好。完整逐样本 JSON、PNG 和对照图在 `D:\T3code\pindou-tools\bench28\v029-r3-final\`。

| 版本 | 29 色号均值 | 52 色号均值 | 29 平坦异色率均值 | 52 平坦异色率均值 | 29/52 细节保留 | 背景杂点 29/52 | 104 中位耗时 |
| :--- | ---: | ---: | ---: | ---: | :--- | ---: | ---: |
| 当前源码基线 | 9.75 | 13.50 | 13.43% | 12.10% | 26/51、58/100 | 17 / 35 | 563 ms |
| 第 1 轮：放宽次级簇保护 | 12.58 | 19.58 | 16.48% | 15.64% | 26/51、58/100 | 28 / 115 | 660 ms |
| 第 2 轮：原始紧凑主色簇持久掩码 | 10.25 | 14.00 | 13.60% | 12.35% | 28/51、57/100 | 17 / 36 | 575 ms |
| 第 3 轮：稀有色 Lab 距离门槛（当前候选） | 10.50 | 14.83 | 13.62% | 12.36% | 28/51、57/100 | 17 / 36 | 650 ms |

当前候选仍未达到验收线：仅 4/24 网格落入 29 格 12–16、52 格 18–24 的色号目标；`illustration_snark`、睡姿猫、`photo_pizza` 等仍有单网格平坦异色率 ≥15%；52×52 细节代理 57/100 低于 v0.2.8 的 84/100，熊兔 29×29 虽已恢复 8/10 个代理细节且肉眼可见黑眼，但兔脸/鼻子仍不稳定。**按要求在第三轮后停止调参，不发布、不提交、不推送，保留本地改动等待确认。**

### 本轮验证

| 项目 | 状态 | 结果 |
| :--- | :---: | :--- |
| 三轮真实图基准 | ✅ | 三轮均使用同一 12 图 / 24 网格，最终 `metrics-v0.2.9-r3-final.json` 已生成。 |
| 熊兔/宠物/头像对照图 | ✅ | 对照 PNG 在 `D:\T3code\pindou-tools\bench28\v029-r3-final\`；熊兔 29/52、宠物 29、头像 29 已复核。 |
| 高对比细节保护实现 | ✅ | 通用原始区域掩码贯穿采样、空间保护、色板占用和后处理；没有写死图像坐标或色号。 |
| `flutter analyze --no-pub` | ✅ | `No issues found!`。 |
| `flutter test --no-pub --concurrency=1` | ✅ | 全部 61 项通过。 |
| 验收与发布 | ❌ | 视觉/逐样本指标未达线；版本仍为 `0.2.8+10`，没有构建、commit、push 或创建 v0.2.9 Release；v0.2.8 Latest 未改动。 |

## v0.2.9 候选验收记录（2026-12-18；未发布）

本地已实现 Lab 双边平滑（像素画仍走网格对齐分支）、八邻域 CIE76 空间优化、细节格保护、孤立边缘点清理及候选预算 16/24/40。**当前不得发版**：真实 12 图对照和肉眼检查均未达到本轮验收，因此版本号保持 0.2.8+10，未构建发布包、未提交、未推送。

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| Lab 保边平滑与像素画分流 | ✅ 单元测试 | 新增 Lab 平滑测试覆盖平坦噪声、强边缘和小型高对比细节；现有像素画网格对齐测试通过。真实插画/照片表现另按下方基准判断。 |
| 八邻域空间一致性与边缘权重 | ✅ 单元测试 | 横纵及对角 Potts 惩罚、交替扫描迭代；覆盖棋盘格收敛、强边缘保留与细节保护。 |
| 色数预算 | ⚠️ 未通过 | 候选自动上限 29/52/104 为 16/24/40；真实集只有 4/24 个结果落在目标区间（29 格 12–16、52 格 18–24）。多图被合并到预算下沿以下。 |
| 同一组 12 张真实图（v0.2.8 对比） | ❌ 未通过 | 候选 r10：平均色数 10.88（v0.2.8 为 19.58）；平坦邻居异色率 11.31%（23.79%）；背景杂点 39（147）；细节代理 82/151（54.3%，v0.2.8 为 127/151、84.1%）。异色率仍有 6/24 网格 ≥15%：Snark 29/52、睡姿猫 29/52、披萨 29/52。逐样本机器指标在开发机 `D:\T3code\pindou-tools\bench28\v029-r10\metrics-v0.2.9.json`；图纸 PNG 留在该本地目录，用户熊兔原图及派生图未复制进仓库。 |
| 视觉质量 | ❌ 未通过 | 本地熊兔 29×29 对照仍出现轮廓/五官简化过度，不能以指标改善宣称肉眼合格；插画与照片细节代理也有明显回落。需要继续调整通用算法并重做整套对照。 |
| 104×104 性能 | ✅ 本机实测 | portrait_woman 960×960，中度合并预热 1 次、测 3 次取中位数 690 ms；相对 v0.2.8 的 451 ms 为 1.53×，满足 ≤2×。 |
| `flutter analyze` / `flutter test` | ✅ 自动化 | Flutter 3.50.2 / Dart 3.14.2；候选最终检查结果以本轮终端输出为准，完整 61 项测试通过。 |
| 版本、签名、构建、CI、Release | ⏸ 未执行 | 因真实基准和视觉验收未通过，未升 pubspec 版本、未构建 APK/Windows ZIP、未生成正式校验清单、未 commit/push，也未创建 v0.2.9 Release；v0.2.8 Latest 未改动。 |

## v0.2.8 验收记录（2026-12-18）

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| Lab 色板与空间一致性 | ✅ 自动化 | CIE Lab 确定性聚类映射 MARD 后，以四邻域 CIE76 代价迭代；输入强边缘降低惩罚，细节格保护。包含棋盘格收敛、强边缘和显著细节预算保护测试。 |
| 色数预算与合并 | ✅ 自动化 | 默认 29/52/104 格上限为 20/28/48 色，手动偏好优先；真实图集 24 个网格都未超上限，网格总颗数守恒测试通过。 |
| 12 张真实来源样本对照 | ✅ 自动指标 | 插画、头像、宠物、风景、像素画、照片各 2 张，共 24 个 29/52 网格。平均色数 28.46→19.58；平坦区邻居异色率 37.47%→23.79%；孤立非细节格率 0.82%→0.42%；背景杂点合计 308→147；高对比细节代理加权保留率 75.50%→84.11%。逐样本数值及差异见 `docs/benchmarks/v0.2.8/REPORT.md`。 |
| 熊兔与宠物细节 | ✅ 自动代理 / ⚠️ 局部回落 | 熊兔 29 格 7/10→8/10，52 格 14/14→13/14；两张猫图在 29/52 格均持平或改善。细节代理少量单格回落与候选判定阈值见报告。熊兔原图及派生图未提交。 |
| 真实图片对照图 | ✅ | 报告含公有领域插画、CC BY 2.0 猫图、CC BY 4.0 风景图的 52 格前后对照。已核对图片文件存在并保留署名许可信息。 |
| 人工格级一致率 | ⏳ 待人工参考 | 12 张图没有人工逐格标注参考图；本轮仅报告可复现自动代理指标，不声称人工一致率或任意图片泛化通过。 |
| 104×104 生成性能 | ✅ 本机实测 | 相同真实人像样本预热 1 次、测量 3 次取中位数：v0.2.7 248 ms，v0.2.8 451 ms，1.82×，在不超过 2× 的目标内。 |
| `flutter analyze` / `flutter test` | ✅ | Flutter 3.50.2 / Dart 3.14.2：`flutter analyze --no-pub` 输出 `No issues found!`；完整 `flutter test --no-pub --concurrency=1` 共 60 项全部通过。 |
| Android Release APK | ✅ | 使用本地 `supabase.local.json` 构建，61,394,798 字节；包名 `com.liquor8486.pindou`、versionName `0.2.8`、versionCode `10`。已确认 URL 与公开 anon key 编入包内，未发现 `service_role` 字符串。 |
| Windows Release ZIP | ✅ | Windows Release 构建成功；ZIP 13,835,426 字节、23 个文件，包含 `pindou.exe` 与 `data/app.so`。已确认 URL 与公开 anon key 编入包内，未发现 `service_role` 字符串。 |
| Android 同签名 | ✅ | APK Debug 证书 SHA-256 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.2.7 同一证书；设备覆盖安装仍待真机验证。 |
| SHA256SUMS | ✅ 本地 | APK `dda3747b7bc853f887ad7811323c187a8ffa6898aa99a3ef7a1b96b185b63acc`；Windows ZIP `2e51d99a1f41df90972882b5263fab58ffb6f029862fe4329a659534cd455e81`。本地 `build/release-v0.2.8/SHA256SUMS.txt` 与资产重算一致。 |
| Commit / push / CI | ✅ | `89c4f38b5c4ed805de488a2c426ff9909073b5e2` 已推送 `main`；GitHub Actions [run 50295993684](https://github.com/liquor8486/pindou/actions/runs/50295993684) Analyze / Test 均成功。 |
| Release / Latest | ✅ | [v0.2.8 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.8) 已公开，Latest、非 pre-release，目标提交为 `89c4f38`；包含 APK、Windows x64 ZIP 和 SHA256SUMS.txt 三项资产。 |
| 哈希三方核对 | ✅ | APK `dda3747b7bc853f887ad7811323c187a8ffa6898aa99a3ef7a1b96b185b63acc`；Windows ZIP `2e51d99a1f41df90972882b5263fab58ffb6f029862fe4329a659534cd455e81`。两项与本地 SHA256SUMS、Release notes、GitHub asset digest 完全一致；校验文件 SHA-256 `19253875b1118c8ebb32e9fbea5139a758d77ad0e69e23326ade705f6e388c38` 与 API digest 一致。 |
| Latest 直链下载 | ✅ | APK（61,394,798 B）、Windows ZIP（13,835,426 B）、SHA256SUMS（176 B）分别从 latest 直链完整下载到 D 盘并复算 SHA-256，均与本地资产一致。 |
| Android 真机 | ⏳ | **待真机验证**。 |

## v0.2.7 验收记录（2026-12-17）

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 全覆盖采样与边缘面积 | ✅ 自动化 | 非像素画每格遍历全部覆盖源像素，以几何重叠比例加权统计；主色由 4-bit RGB 众数桶和逐通道中位数确定。透明像素不计权，半透明像素按白底合成。 |
| 高对比细节 / 噪点区分 | ✅ 合成测试 | 次级颜色候选要求 CIE76 ΔE≥24、权重≥max(2 源像素, 格面积 2.5%)、空间相邻度≥0.20、紧凑度≥0.20、触边数≤2；单像素黑点被压制、2×2 高对比簇保留。阈值是通用启发式，不保证涵盖所有图像。 |
| 背景压平与阴影保留 | ✅ 合成测试 | 边框背景占比至少 40% 才启用背景估计；仅清理低 Lab 色差的边框杂色、四邻背景内点和至多 0.3% 网格面积的小型封闭低差异组件。合成背景散点被清、4×4 连片灰影保留；真实水印/渐变表现待真实样片复验。 |
| 颜色合并档位 | ✅ 自动化 | 个人中心新增轻度/中度/强度，默认中度；SharedPreferences 持久化并传入后台 isolate；按 Lab 色差和感知色系合并，清单颗数来自格子数组。档位测试覆盖强度差异与颗数守恒。 |
| 10 类 × 29/52 合成基准 | ✅ 自动化 | 使用冻结 v0.2.6 生成器作对照，共 20 个已知构造标签用例；一致率逐项未降，孤立背景错格和色号数逐项未增加。平均一致率 99.08%→100.00%；孤立错格 75→0；平均用色 5.25→4.40。逐项表、指标定义和对比图见 `docs/benchmarks/v0.2.7/REPORT.md` 与 `synthetic-v0.2.7-before-after.png`。**样本全为程序合成，构造标签不等于人工参考图。** |
| 104×104 性能 | ✅ 本机实测 | 312×312 合成扁平插画，同机各预热 1 次后测 3 次中位数：旧版 2352 ms，新版 2519 ms，1.07×（约 +7.1%）；在测试设定的 1.5×非显著退化门槛内。 |
| 人工参考格 / 真实图片基准 | ⏳ 待样片 | 尚未收到 10 张授权真实图片及人工逐格参考图。因此真人照片、真实宠物/风景/插画的准确率改善**未验证**，不能由合成集结果外推到任意图片。 |
| `flutter analyze` | ✅ | Flutter 3.50.2 / Dart 3.14.2：`No issues found!`。 |
| `flutter test` | ✅ | 全部 51 项通过；含新增全覆盖结果、细节簇/单像素噪点、背景压平/阴影、合并档位、20 项合成对照和 104×104 性能门槛。 |
| Android 真机 / 样片主观验收 | ⏳ | **待真机验证**；本轮没有真机或用户真实样片输入。 |
| Android APK / Windows ZIP | ✅ | 使用本地 `supabase.local.json` 完成 Release 构建。APK `61,345,646` B；Windows ZIP `13,817,946` B。包内检测到 Project URL 与 publishable key，未发现 `service_role` 标记。 |
| Android 同签名 | ✅ | APK 为 `com.liquor8486.pindou`、PinDou、versionName `0.2.7`、versionCode `9`；`apksigner` SHA-256 指纹 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.2.6 及既有 v0.2.x Debug 签名一致。 |
| SHA256SUMS | ✅ | APK `96948fe28f6c4832d23b973c80f015e366858f7ff8eeb0dd566765e05ee0cfa8`；Windows ZIP `9c0478d942701e6f32efa7a3a88837e672095e398fd7a3b1475eddda3aa600fc`；清单自身 `67c719466bbeb1b2df6447fa642393108a7c116f29de76a6b54f37da4da654296`。 |
| Commit / push / CI | ✅ | 代码及基准提交 `14b7de39b862069f4c940fc176bf830f94e46144` 已推送 `main`；GitHub Actions [run 50067769224](https://github.com/liquor8486/pindou/actions/runs/50067769224) Analyze / Test 均成功。最终验收记录随后的提交会再次触发 CI。 |
| Release / Latest | ✅ | [v0.2.7 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.7) 已公开发布、非 pre-release、Latest；v0.2.6 资产与 Release 保留。含 APK（61,345,646 B）、Windows x64 ZIP（13,817,946 B）、SHA256SUMS（176 B）。 |
| Release 哈希三方校验 | ✅ | APK `96948fe28f6c4832d23b973c80f015e366858f7ff8eeb0dd566765e05ee0cfa8`；ZIP `9c0478d942701e6f32efa7a3a88837e672095e398fd7a3b1475eddda3aa600fc`；SHA256SUMS 自身 `67c719466bbe1b2df6447fa642393108a7c116f29de76a6b54f37da4da654296`。Release 正文哈希、清单和 GitHub API 资产 digest 相同。 |
| latest 下载直链 | ✅ | 匿名完整下载 APK、Windows ZIP、清单；APK / ZIP 分段下载后按顺序组装并校验完整长度，SHA-256 分别与清单及 Release digest 完全相符；清单下载 176 B，与本地逐字相同。三条 GitHub latest URL 均解析至 v0.2.7。 |
| 安装与真机 | ⏳ | APK 与 v0.2.6 使用相同 Debug 签名、包名和 versionCode 顺增；本地未发现 Android 设备/模拟器，**安装覆盖、登录/真机图纸体验待真机验证**。真实样片基准也待用户提供。 |

## v0.2.6 发布验收（2026-12-16）

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 像素画检测与网格对齐 | ✅ 自动化 | 对低色数、规则块图像自动搜索色块尺寸与 X/Y 偏移；按估计源网格取众数，再映射到目标格。合成 4px 色块、非零偏移的 29×29 兔子+熊图，逐格对比全部 841 格一致。 |
| 背景散点清理 | ✅ 自动化 | 自动模式默认启用。仅当某格与背景 CIE76 ΔE≤4，且四邻都与背景 ΔE≤4 时压平；其他孤立点要求四邻一致且颜色接近。阈值选得保守，并只改孤立点，避免把相邻眼睛/轮廓串联抹除。合成低对比波点样例保留眼睛、腮红，背景点清除。 |
| 极少用色合并 | ✅ 自动化 | 出现不超过 2 颗且与另一已用色 CIE76 ΔE≤3 时合并；这比孤立点门槛更严格，只合并近乎不可分辨的色差。合并后用量总和仍等于非透明格数。 |
| 照片路径回归 | ✅ 对比 | 普通照片不触发像素画对齐和背景去点，继续旧主色采样；两组程序生成的照片风格渐变输出 SHA-256 与 v0.2.5 旧实现逐项相同。未提供真实照片文件，真实照片主观观感仍待样片复验。 |
| 合成前后对比图 | ✅ | [合成兔子+熊 29×29 对比图](docs/screenshots/pixel-art-cleanup-synthetic.png)：红框标出注入的背景散点；以像素网格理想图为基准，旧采样 9 格不符，新采样清理后 0 格不符。此图为合成素材，不是用户原图。 |
| `flutter analyze` | ✅ | Flutter 3.50.2 / Dart 3.14.2：`No issues found!`（像素优化最终代码验证）。 |
| `flutter test` | ✅ | 46 项全部通过；含偏移网格逐格对齐、背景点清理、眼睛/腮红保留、近似稀有色合并、颗数守恒、两组旧实现照片回归摘要及安装包镜像回退/清单来源校验。 |
| 真实问题原图验收 | ⏳ | 尚未收到用户提到的原始兔熊/波点图与照片样片；真实输入效果待复验，未据合成样例声称真图已验证。 |
| 安装包镜像回退 | ✅ 自动化 | 检查确认此前未实现；更新器现先请求 GitHub 安装包直链，失败后只对 APK/ZIP 回退 gh-proxy.com。SHA256SUMS 始终经 GitHub 直链获取，并对镜像资产按该清单严格校验；测试断言请求顺序与 Host。 |
| Android 同签名 | ✅ | 首轮构建发现 Android 用户目录选到了不同证书，未用于发布；改用 D 盘构建目录中的 v0.2.5 对应 Debug 证书后重建。最终 APK 指纹 `6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`，与 v0.2.5 相同；包名 `com.liquor8486.pindou`、版本 `0.2.6`、应用名 PinDou。 |
| Android APK / Windows ZIP | ✅ | 两端均以本地 `supabase.local.json` 构建；APK 61,345,646 字节，Windows ZIP 13,808,149 字节。已扫描两个产物：均包含当前 Project URL 与公开 publishable key，不含 `service_role` 标记。打包目录 `build/release/`。 |
| Release 校验文件 | ✅ | `SHA256SUMS.txt` 已按最终产物生成（176 字节）；APK `9a9bf89cf907be461da21183d404faf5f2334e62b4ddf24e42ffcce2514f1bba`，Windows ZIP `c7da5b30b1a5ea7a1b15a579e0840351a7299a0cef70b8c552a6c0f566ebd89b`；校验文件自身 SHA-256 `b8e2403f47c3e475d1dc4190e1ca017b23e343b85849ce0c743f8311fc495b79`。 |
| Commit / push / CI | ✅ | 功能、测试、文档及合成对比图已提交并推送 `main`，代码提交 `fc11aaf5607dc9e2d3fd1511aaeaf73db977157e`；GitHub Actions [run 49828282770](https://github.com/liquor8486/pindou/actions/runs/49828282770) 的 Analyze 与 Test 均通过。 |
| Release / SHA-256 / latest 下载 | ✅ | [v0.2.6 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.6) 公开、Latest、非 pre-release，v0.2.5 保留。含 APK（61,345,646 B）、Windows ZIP（13,808,149 B）、SHA256SUMS（176 B）。发布说明哈希、校验文件、GitHub asset digest 和本地构建件一致：APK `9a9bf89cf907be461da21183d404faf5f2334e62b4ddf24e42ffcce2514f1bba`；ZIP `c7da5b30b1a5ea7a1b15a579e0840351a7299a0cef70b8c552a6c0f566ebd89b`；校验文件自身 `b8e2403f47c3e475d1dc4190e1ca017b23e343b85849ce0c743f8311fc495b79`。三条 latest 直链均匿名 HTTP 200 完整下载并复算一致；ZIP 首次传输停在约 95.5%，通过 Range 断点续传完整取得并验证。 |
| 像素优化真图验收 | ⏳ | 发布说明注明：像素优化以合成图验证；真实原图待真机验证。 |

## v0.2.5 发布验收（2026-12-16）

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 裁剪页图片缩放边界 | ✅ 自动化 | 图片缩放限制 1×–5×；双指倍率和滚轮值均 clamp 到范围内；Widget 测试覆盖最小/最大倍率及取景框四角拖动，区域始终处于裁剪视口内。 |
| 大图裁剪显示与精度 | ✅ 自动化 | 页面仅读取图片尺寸元数据并将预览解码限制为最长边 2048；确认时在后台解码原图，裁剪映射仍使用源图坐标。Widget 测试以 2600×1800 源图验证预览受限、裁剪结果仍大于 1000×1000 且正方形。 |
| 图纸点击与页签 | ✅ 自动化 | 图纸为不可点击交互的固定 PNG；移除横向分页视图，改用 `IndexedStack` 和可点击 TabBar。Widget 测试验证左右滑动不切页、点击页签可以切换。 |
| 图纸预览和缩放 | ✅ 自动化 | 后台复用导出器生成带格色/格线/色号的 PNG；缓存最多 3 份图像。测试验证预览 PNG 与导出 PNG 字节一致、缩放不超过 5×、双击复位，图纸数据和清单生成逻辑未改。 |
| `flutter analyze` | ✅ | Flutter 3.50.2：`No issues found!`。 |
| `flutter test` | ✅ | 39 项全部通过；包括本节新增的裁剪缩放、角落拖动、大图坐标映射、静态图纸预览及页签手势测试。 |
| Android 设备录屏 | ⏳ | **待真机验证**：`flutter devices` 只检测到 Windows desktop 和 Edge，没有 Android 真机/模拟器；未以 Widget 测试冒充真机录屏。 |
| Android 签名兼容 | ✅ | v0.2.4 Release APK 与本轮 APK 均为 Android Debug 签名，apksigner 证书 SHA-256 相同：`6aa19a71e070c27ea065013e5e8d40aea3477e965018d1b787b53ea30661e3a5`；可覆盖安装（设备端待真机验证）。 |
| Android Release APK | ✅ | `supabase.local.json` defines 构建成功；61,149,038 字节，包名 `com.liquor8486.pindou`、versionName `0.2.5`、versionCode `7`、应用名 PinDou；配置文件保持 Git 忽略。 |
| Windows x64 ZIP | ✅ | Release 构建与 ZIP 完整性检查通过；13,798,653 字节，23 个文件，含根目录 `pindou.exe`（72,704 字节）与 `data/app.so`。 |
| SHA-256 | ✅ | APK `31161bb01089c5da7cef346b6765d97afd33af2bdd85612c7c11dac6272fe81b`；Windows ZIP `ac2e16c03a8b5db86cc8dfc267386d8d70e4b4be7dbbebaa68bc6f66a1e8464c`；SHA256SUMS 自身 `928d51e9da12bb8773d31d3ff5c2a7aa8179bf2828b269b75d8c1e23f6ef3e6f`。 |
| Commit / push / CI | ✅ | `46e93f179b6a32b1eaf9c2c162a11a1060bb2807` 已推送到 `main`；GitHub Actions run [49786882253](https://github.com/liquor8486/pindou/actions/runs/49786882253) 的 Analyze 与 Test 均通过。 |
| Release / 哈希 / latest 直链 | ✅ | [v0.2.5 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.5) 公开、Latest、非 pre-release；三项资产上传。发布说明哈希、`SHA256SUMS.txt`、GitHub API digest、本地构建件与 latest 直链完整下载复算一致：APK `31161bb01089c5da7cef346b6765d97afd33af2bdd85612c7c11dac6272fe81b`（61,149,038 字节）；Windows ZIP `ac2e16c03a8b5db86cc8dfc267386d8d70e4b4be7dbbebaa68bc6f66a1e8464c`（13,798,653 字节）；SHA256SUMS `928d51e9da12bb8773d31d3ff5c2a7aa8179bf2828b269b75d8c1e23f6ef3e6f`（174 字节）。三条 latest URL 均完整 GET 成功并逐项复算相同。 |

## v0.2.4 验收

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 裁剪图片预加载 | ✅ | 相册与相机共用入口；进入裁剪页前 `precacheImage(MemoryImage)`，页面复用同一 Provider。图片等待时使用主题色底与进度指示，解码失败使用图标占位。Widget 测试覆盖非白屏回退。 |
| Release 信息与更新弹窗 | ✅ | Latest API 解析 tag 和更新说明；已是最新版/失败仍走各自提示，新版弹窗展示版本说明并提供「立即更新」。Widget 测试模拟 Release API 与安装服务。 |
| 应用内下载/进度/取消/重试 | ✅ | Android APK / Windows ZIP 均通过 GitHub Latest 直链流式下载；显示进度和百分比，超时、HTTP、断网区分；提供取消和重试。Widget/HTTP 测试覆盖进度、取消、重试。 |
| SHA-256 安全校验 | ✅ | 下载为 `.part`；读取该 Latest Release 的 SHA256SUMS.txt 后比较资产摘要；测试覆盖匹配成功与不匹配时删除文件。 |
| Android 系统安装 | ⏳ | APK 已构建且 Android 原生 FileProvider/权限桥接编译通过；**安装未知来源授权、系统安装器接续与更新签名兼容待真机验证**。当前无 Android 设备/模拟器。 |
| Windows 更新处理 | ⏳ | 已实现下载到用户 Downloads 目录、校验后用 Explorer 打开文件夹并提示解压覆盖；真实桌面文件夹打开/覆盖/重启流程未做人工 GUI 验收。 |
| `flutter analyze` | ✅ | Flutter 3.50.2 / Dart 3.14.2：`No issues found!`。 |
| `flutter test` | ✅ | 34 项全部通过（默认并发及 `--concurrency=1` 均通过）；覆盖裁剪占位、Release 更新信息、下载校验、错误清理、进度/取消/重试及既有图纸/同步测试。 |
| APK / Windows 构建 | ✅ | 使用本地 `supabase.local.json` 构建：APK 61,165,382 字节；`aapt` 核对应用名 PinDou、包名 `com.liquor8486.pindou`、版本 `0.2.4`、versionCode `6`，`apksigner` 核对 Android Debug 签名且证书 SHA-256 与 v0.2.3 APK 相同。Windows ZIP 13,806,925 字节，27 项，含 `pindou.exe` 与 `data/app.so`。包内核对包含本地 Supabase URL/公开 key，未发现 service-role 标记。 |
| 本地资产哈希 | ✅ | `PinDou-android.apk`：`e38113eedccecb4cd79490a43d150dfdca971ad06106547c9fe7f3ff726e8e47`；`PinDou-windows-x64.zip`：`1752fd5fcf0892d50e96b605ee59f01f739a3ae5b05b09edcff9a79a757bf013`。`SHA256SUMS.txt` 为 176 字节，逐项与本地资产复算一致。 |
| 首次旧版迁移 | ⚠️ | v0.2.3 及更早包没有本轮新增的应用内更新器，首次升级到 v0.2.4 需从 GitHub 手动安装；只有 v0.2.4 起的后续版本可走内置下载/校验流程。 |
| GitHub Release / latest 直链 | ✅ | [v0.2.4 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.4) 已公开、Latest、非 pre-release；v0.2.3 保留。三项资产均上传。两个资产本地 SHA-256、`SHA256SUMS.txt`、Release 说明和 GitHub API asset digest 一致。latest APK/ZIP Range GET 均 HTTP 206 / 4,096 字节；SHA256SUMS GET HTTP 200 / 176 字节，内容与本地一致。 |
| Commit / push / CI | ✅ | `fe83dcec8ab9397f224820135e298e2dfd3b7adf` 已推送 `main`；GitHub Actions [run 49720294199](https://github.com/liquor8486/pindou/actions/runs/49720294199) Analyze/Test 均 success。 |
| 真机/模拟录屏 | ⏳ | **待真机验证**：当前仅发现 Windows 与 Edge，没有 Android 设备/模拟器；不以 Widget 测试冒充设备录屏。 |

v0.2.4 发布资产 SHA-256：

```text
e38113eedccecb4cd79490a43d150dfdca971ad06106547c9fe7f3ff726e8e47  PinDou-android.apk
1752fd5fcf0892d50e96b605ee59f01f739a3ae5b05b09edcff9a79a757bf013  PinDou-windows-x64.zip
```

## v0.2.3 验收

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 更新检查 API | ✅ | API JSON tag 解析；20 秒超时；两来源均失败时整组自动重试一次。Mock HTTP 测试覆盖正常响应、状态码、网络异常、超时及请求次数。 |
| Releases Latest 降级 | ✅ | API 失败时读取 HTTPS GitHub releases/latest 的 Location，验证 host/path 后解析 tag；测试覆盖回退成功及拒绝非仓库重定向。 |
| 更新结果提示 | ✅ | 已是最新版显示「已是最新版 v0.2.3」；新版显示版本号及「查看下载」入口；失败消息包含 API 和发布页具体原因。Widget 截图证明三个状态。 |
| 全局提示 | ✅ | 所有功能页迁移至 showAppNotice；悬浮、16px 圆角、主题背景和文字、图标同行、2.5 秒时长、重试主题色、220ms 上浮淡入。Widget 测试覆盖成功/失败及浅/深主题。 |
| 截图 | ✅ | Windows Widget PNG：v0.2.3-notice-success.png、v0.2.3-notice-failure.png、v0.2.3-update-current.png、v0.2.3-update-new-version.png、v0.2.3-update-failure.png。更新结果用模拟 HTTP，不是 Android 真机截图。README 中所有这些路径均确认存在。 |
| flutter analyze | ✅ | Flutter 3.50.2 / Dart 3.14.2：No issues found!。 |
| flutter test | ✅ | flutter test --reporter expanded：27 项全部通过（All tests passed!）。覆盖提示外观、更新 API/回退/分类/重试以及现有算法、同步和缩略图测试。 |
| Android Release APK | ✅ | 使用本地 supabase.local.json 构建成功；60,935,466 字节。aapt 确认包名 com.liquor8486.pindou、版本 0.2.3、versionCode 5、应用名 PinDou；APK 内有本地 Supabase URL 和 publishable key，无 service_role 标记；apksigner 确认 Android Debug 调试签名。 |
| Windows ZIP | ✅ | 使用本地 Supabase defines 的 Windows Release 构建及 ZIP 解压完整性检查通过；ZIP 13,753,132 字节，主程序 pindou.exe 72,704 字节。data/app.so 含 Supabase URL/公开 key，未发现 service_role 标记。 |
| 哈希 / Release / latest 直链 | ✅ | [v0.2.3 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.3) 公开可访问、Latest、非 pre-release；v0.2.2 保留。SHA256SUMS、发布说明、资产 digest 三方一致：APK ccb7ca73c9baca910b8eef8d3a8b80d7a5c7ff88c573b86cba8eadc88f89d33e；Windows ZIP b480c064b6477f182ed171fe2b94ae54de67f97008a42874519d1c61750874ed。三个 latest 下载直链匿名 HTTP 200 完整下载，APK 60,935,466 字节、ZIP 13,753,132 字节、SHA256SUMS 176 字节，下载哈希匹配。 |
| Commit / push / CI | ✅ | 源码提交 ba2796a7c837f56617ea2dfc7ab8e82072aadef7 已推送 main；GitHub Actions run 49703349404 的 Analyze/Test 均通过。CI 仅有 actions/checkout Node.js 20 运行时弃用提示。 |
| Android 真机安装与检查更新 | ⏳ | **待真机验证**；本次以 Windows Widget 截图和自动化测试代替截图验收，不宣称已做真机验证。 |

## v0.2.2 验收

| 项目 | 状态 | 验证结果 |
| :--- | :---: | :--- |
| 首页图标与快捷入口 | ✅ | 首页改用 PinDou 品牌图标；隐私提示不再占据顶栏；「图纸」「登录/个人中心」入口带标签且目标尺寸 56×56。Widget 测试确认图标、标签和旧提示移除。 |
| 个人中心分组 | ✅ | 账号、设置、关于显示于同一页；包括主题、默认网格、默认颜色上限、版本、更新检查与仓库链接。Widget 测试覆盖分组。 |
| 偏好持久化 | ✅ | `shared_preferences` 保存主题、网格尺寸和颜色上限；测试覆盖写入、重载与无效值边界回退。 |
| `flutter analyze` | ✅ | Flutter 3.50.2 / Dart 3.14.2：`No issues found!`。 |
| `flutter test` | ✅ | 19 项全部通过；含首页入口、个人中心分组和偏好持久化测试。 |
| Windows Release | ✅ | 使用 `supabase.local.json` 构建成功；主程序 `pindou.exe` 72,704 字节。 |
| Windows ZIP | ✅ | `build/release/PinDou-windows-x64.zip`，13,744,777 字节；SHA-256 `FCB93F91DC5979DE0AA4019B704F6B1D43870AAD6B565506220141C7688C4002`。 |
| Android Release APK | ✅ | 用户允许使用现有 Gradle 缓存后，执行 `flutter build apk --release --dart-define-from-file=supabase.local.json` 成功；APK 60,935,390 字节。包内校验 application ID `com.liquor8486.pindou`、版本 `0.2.2`、Project URL 与 publishable key；未发现 service-role 标记。签名证书为 Android Debug。 |
| Android 真机验收/截图 | ⏳ | **待真机验证**；当前没有设备，桌面 UI 或 Widget 测试不代替真机结果。 |
| Commit / push | ✅ | `51c75c29669cae52726ffe3bd179931b1763d147` 已推送到 `main`；本地 Supabase 配置未跟踪。 |
| GitHub Actions CI | ✅ | run [49574872441](https://github.com/liquor8486/pindou/actions/runs/49574872441) 对应本轮源码提交，Flutter CI success。 |
| 发布资产哈希 | ✅ | APK `3433394791d38844dfc57f6ade8c45286d26555536f75778fd6860a315dedd5e`；Windows ZIP `fcb93f91dc5979de0aa4019b704f6b1d43870aad6b565506220141c7688c4002`。SHA256SUMS.txt 内容与两者一致；其 SHA-256 为 `0c2b329bad21b662061716749638d88c89945a01b78b65a4abb49a483b9d9d23`。发布说明、校验文件和 GitHub asset digest 三方核对一致。 |
| v0.2.2 Release | ✅ | [公开 Release](https://github.com/liquor8486/pindou/releases/tag/v0.2.2)，已发布、Latest、非 pre-release；APK/ZIP/SHA256SUMS.txt 三项资产均上传。既有 v0.2.1 保留。 |
| latest 下载直链 | ✅ | APK 与 ZIP latest 直链分别返回 HTTP 206（Range 4,096 字节）；校验文件返回 HTTP 200（176 字节），其哈希内容匹配两项 Release 资产 digest。 |

发布资产位于 Git 忽略的 `build/release/`。构建只使用了用户允许的 C 盘 Gradle 缓存；没有清理或删除 C 盘文件。Android 真机截图与安装验收仍待设备验证。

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
