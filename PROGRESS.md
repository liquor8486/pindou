# 当前进度

更新时间：2026-12-18（Asia/Shanghai）

当前源码版本：0.2.8+10。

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
