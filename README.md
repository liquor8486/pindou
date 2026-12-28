# PinDou 拼豆图纸生成器

<div align="center">

<img src="assets/brand/pindou.svg" width="76" height="76" alt="PinDou 拼豆图纸生成器图标" />

# PinDou

**v0.4.4 · Android 优先 / Windows · MIT**

把自己的图片变成可数格、可配色的拼豆图纸。原图始终在设备本地处理；登录后仅同步图纸数据。

### v0.4.4：完整画面分格与色号聚焦

不透明输入按完整画面分格配色，不自动挖背景或裁切主体；源图透明区域仍为空格。图纸预览默认隐藏格内色号，可开启显示；点击底部色号可聚焦该色，导出 PNG 仍保留色号。个人中心和更新检查读取系统安装包版本。自由画布支持最高 256×256；云端需执行 `supabase/migrations/202612260001_free_canvas_dimensions_256.sql` 后才能同步更大画布。自动算法不保证每张白色主体与浅色背景都能区分，结果需检查；安卓真机与当前云端迁移状态待验证。

### v0.4.3：自由画布独立编辑流程

首页自由画布改为独立入口：先设置板型、宽高和 MARD 色系，再进入全屏绘制页。编辑页支持单指连续落豆、双指缩放/平移、擦除、撤销、完整色卡选色和保存到作品空间；退出前提示未保存内容。Android 真机交互待验证。

### v0.4.2：自由画布

**创作**可直接在首页自由画布绘制，选择方形、正六边形或圆形，使用常用尺寸或自定义宽高，并按需筛选 MARD 色系；可连续拖动落豆、擦除、撤销、从完整色卡选色后保存。也可从图片、像素画、彩色网格图和公开链接导入。**作品空间**保存和搜索自己的图纸；**社区**浏览和主动分享选定图纸；**我的**管理账号和设置。社区表须先部署仓库新增的 SQL 迁移；私人作品不会自动公开。社区线上发布与撤回、Android 真机体验待验证。

### v0.3.1 真机验收修复

v0.3.1 只修复自适应主体图纸在真实选图流程中的三个问题：选择器与默认裁剪不再重编码输入；主体掩膜以 RGBA 保证背景空格真正留空且不计 H2/豆数；生成时进行确定性的网格相位与轮廓对齐，减少兔耳、眼鼻和描边被格线切碎。结果页用量清单使用单一纵向滚动，最后一项和导出按钮可滚动到并点击。

熊兔本机同路径（选图 → 默认裁剪 → 生成）记录：默认 `44×54 · 14 色 · 1,731 颗`，其中 `645` 个透明空格；“更精细”`48×60 · 14 色 · 2,099 颗`，其中 `781` 个透明空格。四角装饰没有进入主体图纸；预览使用中灰棋盘衬底，PNG 空格保持透明。以上是 Windows/widget 同路径验证，不替代 Android 真机验收；Android 录屏仍**待真机验证**。

### v0.3.0 主体图纸

默认识别主体并按比例生成宽高独立的图纸，不再固定为正方形网格；透明空格不会计入豆数或色号。纯色边框背景和分离的小装饰会在置信度足够时去除；满幅纹理与背景判定不确定的图片则保留整图。图纸库、预览、PNG 导出和同步均支持矩形尺寸及透明空格；旧正方形图纸继续兼容。

核心五图本地基准（桌面算法对照，**非 Android 真机验收**）：

| 样例 | 实际尺寸 | 色数 | 豆数 | 耗时 | 处理结果 |
| :--- | :---: | ---: | ---: | ---: | :--- |
| 熊抱兔子插画 | 44×54 | 14 | 2,376 | 707 ms | 米色边框背景及分离花朵装饰去除 |
| 满幅 pixel_grass | 42×42 | 2 | 1,764 | 551 ms | 整图保留，未误删绿色图案 |
| 横幅 pixel_jenny | 68×17 | 16 | 1,156 | 84 ms | 保持横幅比例 |
| pizza | 51×68 | 16 | 3,468 | 745 ms | 整体保留，主体可辨 |
| coffee | 68×54 | 13 | 3,672 | 597 ms | 背景判定不确定时整图保留，杯碟完整 |

以上为本机五张核心样例的单次运行记录，耗时受设备影响，不代表任意图片质量保证。线稿、真人照片、宠物照片和风景照片属于已知限制场景：主体通常可辨认，但线条连续性、暗部层次或纹理简化可能不如平涂插画；没有宣称达到插画式干净效果。真机体验**待真机验证**。

### Windows 版界面预览

以下为 Windows Release 模式下自动渲染的桌面界面预览（使用与应用相同的 Flutter UI），仅用于展示桌面界面，不代表 Android 真机验收；图纸来自本地生成的非版权示例图。

| 首页选图 | 52 × 52 图纸（含色号） | 用量清单 |
| :---: | :---: | :---: |
| ![PinDou Windows 首页选图](docs/screenshots/01-home.png) | ![PinDou 52 格图纸和色号](docs/screenshots/02-pattern.png) | ![PinDou 拼豆用量清单](docs/screenshots/03-inventory.png) |

下图展示 Windows 桌面端图纸库。

![PinDou Windows 桌面图纸库中的不同作品缩略图](docs/screenshots/04-library-thumbnails.png)

### 像素画优化对比（合成样例）

下图为程序生成的兔子+熊像素画合成样例，用于对比旧采样与网格对齐、背景散点清理结果；**不是用户真实原图，也不代表真实原图验收**。

![合成兔子熊像素画在网格对齐和背景散点清理前后的对比](docs/screenshots/pixel-art-cleanup-synthetic.png)

### v0.2.7 通用算法基准（合成集）

旧版与新版在 10 类程序合成图、29×29/52×52 共 20 个网格上逐格对比。样本有已知构造标签；它们不是人工标注的真实照片或用户原图。

![v0.2.6 与 v0.2.7 通用图纸算法合成样例对比](docs/benchmarks/v0.2.7/synthetic-v0.2.7-before-after.png)

本组合成基准平均格级一致率从 99.08% 到 100.00%，背景孤立错格从 75 降至 0，平均用色从 5.25 降至 4.40。逐样本明细和 104×104 计时见 [`docs/benchmarks/v0.2.7/REPORT.md`](docs/benchmarks/v0.2.7/REPORT.md)。结果只说明这组已知合成样本，**真实图片基准与人工参考图验收待补**。

### v0.2.8 真实图片对照

同一组 12 张授权公开图片和本轮用户提供的熊兔图，分别按 29×29、52×52 运行 v0.2.7 基线与 v0.2.8。下列三张对照来自公开授权图片，原始基准图片不随仓库发布。熊兔原图只在本机参与计算。

| 插画（公有领域） | 宠物（CC BY 2.0） | 风景（CC BY 4.0） |
| :---: | :---: | :---: |
| ![The Hunting of the Snark 52格新旧对照](docs/benchmarks/v0.2.8/snark-52-before-after.png) | ![睡眠猫咪 52格新旧对照](docs/benchmarks/v0.2.8/cat-sleeping-52-before-after.png) | ![Zagedan 湖区 52格新旧对照](docs/benchmarks/v0.2.8/landscape-zagedan-52-before-after.png) |

12 张、24 个网格的对照中，平均用色由 28.46 降至 19.58，平坦区邻居异色率由 37.47% 降至 23.79%，孤立非细节格率由 0.82% 降至 0.42%，背景杂点合计由 308 降至 147。高对比细节代理保留率由 75.50% 升至 84.11%。104×104 中位生成时间 451 ms，v0.2.7 基线 248 ms，1.82 倍。逐格数据、阈值定义、差异说明和授权来源见 [`docs/benchmarks/v0.2.8/REPORT.md`](docs/benchmarks/v0.2.8/REPORT.md)。细节保留值是算法代理指标，缺少人工逐格标注参考图，因此人工一致率仍待验证。

### v0.2.9 生成质量收尾

在 v0.2.8 候选基础上保留通用高对比紧凑细节锁定，并移植 Lab 计算缓存、预计算和早停优化。固定 12 张真实图基准的语义细节命中为 29×29 **61/66**、52×52 **64/66**，纹理感知平坦区异色率达到或超过 15% 的网格为 **0/24**，104×104 生成耗时中位数 **650 ms**。这些是本机基准结果，不替代 Android 真机验收。

已知限制：29×29 在个别图片上仍可能合并小面积细节，后续可用图纸编辑功能手动补正；原图和基准标注不随仓库发布。

[下载 Android APK](https://github.com/liquor8486/pindou/releases/latest/download/PinDou-android.apk) · [下载 Windows x64](https://github.com/liquor8486/pindou/releases/latest/download/PinDou-windows-x64.zip) · [所有版本](https://github.com/liquor8486/pindou/releases)

[问题反馈](https://github.com/liquor8486/pindou/issues) · [参与贡献](CONTRIBUTING.md) · [更新记录](CHANGELOG.md)

![MIT](https://img.shields.io/badge/License-MIT-blue.svg)
![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B?logo=flutter&logoColor=white)
![Platforms](https://img.shields.io/badge/Platform-Android%20%7C%20Windows-56745F)

</div>

---

## v0.2.3 界面验收截图

以下截图由 Windows Flutter Widget 测试渲染，不是 Android 真机截图；版本检查结果使用模拟 HTTP 响应验证。

| 成功提示 | 失败提示 | 已是最新版 |
| :---: | :---: | :---: |
| ![奶油绿主题成功提示](docs/screenshots/v0.2.3-notice-success.png) | ![浅色失败提示与重试入口](docs/screenshots/v0.2.3-notice-failure.png) | ![已是最新版提示](docs/screenshots/v0.2.3-update-current.png) |

| 发现新版本与下载入口 | 更新检查失败并区分 HTTP 原因 |
| :---: | :---: |
| ![发现新版本和查看下载按钮](docs/screenshots/v0.2.3-update-new-version.png) | ![检查更新失败显示 API 与发布页 HTTP 状态](docs/screenshots/v0.2.3-update-failure.png) |

## 功能状态

| 功能 | 状态 | 说明 |
| :--- | :---: | :--- |
| 从相册选图 | ✅ 已实现 | Android 与 Windows 本机导入 |
| 拍照 | ✅ 已实现 | Android 相机；Windows 不提供相机入口 |
| 调整范围 | ✅ 已实现 | 默认使用整张图；可自由拖动和调整宽高比，不强制方形，不调整也可直接生成 |
| 自适应主体图纸 | ✅ 已实现 | 先识别主体及背景，再按主体比例和内容复杂度估算矩形网格；长边不超过 84 格，可用「更简单 / 更精细」微调 |
| 主色采样与 MARD 配色 | ✅ 已实现 | 区域优先分配并使用 CIE Lab ΔE76 映射；透明空格不计色号或用量。像素画按检测到的像素网格对齐 |
| 透明空格 | ✅ 已实现 | 透明 PNG 保持留空；导出 PNG 保持透明；预览用中灰棋盘格衬底 |
| 图纸预览 | ✅ 已实现 | 支持矩形宽高与透明空格；中灰棋盘格衬底；双指缩放/平移、双击还原 |
| 分色用量清单 | ✅ 已实现 | 每色颗数与总数对应非透明格数 |
| 导出并分享 PNG 图纸 | ✅ 已实现 | 图纸内含色号与格线 |
| 本地图纸保存、重命名与删除 | ✅ 已实现 | 图纸数据保存在应用私有目录；删除保留同步墓碑 |
| 图纸库像素缩略图 | ✅ 已实现 | 按 MARD 色号渲染本地/同步网格，按图纸 ID 和更新时间缓存；旧或异常格子回退图标 |
| 品牌首页与快捷入口 | ✅ 已实现 | 使用 PinDou 应用图标；顶栏含带文字标签的「图纸」和「登录/个人中心」入口 |
| 个人中心与偏好设置 | ✅ 已实现 | 账号/退出、主题、默认颜色数上限、颜色合并档位、版本检查与仓库链接分组显示 |
| 邮箱注册、登录、退出与会话保持 | ✅ 已实现 | Supabase Auth；未配置服务时仍可离线使用生成与本地作品 |
| 作品跨设备同步 | ✅ 已实现 | Supabase `patterns` 表；启动、网络恢复、登录后和下拉刷新时同步；按 `updated_at` LWW |
| 同步状态与重试 | ✅ 已实现 | 显示仅本地、待同步、已同步、同步失败；失败时可手动重试 |
| 检查更新 | ✅ 已实现 | GitHub API 失败时回退解析 Releases Latest 跳转；20 秒超时、自动重试一次并显示具体失败原因 |
| 应用内下载更新 | ✅ 已实现 | GitHub Release 直链优先，安装包下载失败自动切备用镜像；校验清单只从 GitHub 直链读取，SHA256 校验通过后启动安装流程 |
| 统一提示条 | ✅ 已实现 | 浮动圆角提示，浅/深色主题适配，成功/失败图标与操作入口统一 |

## 隐私与图案来源

- **原图不上传，登录后仅同步图纸数据**：云端字段包括图纸名称、网格尺寸、色号数组、用量统计及同步时间/软删除时间；不上传源图、裁剪图或导出 PNG。
- 图纸生成、裁剪、主色采样、Lab 配色和 PNG 导出均在本地完成。联网仅用于账号认证、登录后的图纸数据同步，以及用户主动检查/下载 GitHub Release 更新包。
- Supabase 客户端只配置 Project URL 与公开 anon key；不要把任何服务端高权限密钥放入 App。新项目先执行 [`supabase/migrations/202612130001_create_patterns.sql`](supabase/migrations/202612130001_create_patterns.sql)，再执行 [`supabase/migrations/202612140001_rectangular_patterns.sql`](supabase/migrations/202612140001_rectangular_patterns.sql) 增加独立宽高和透明格存储；RLS 限制用户只能访问自己的行。
- 项目不捆绑或提供任何受版权保护的角色、插画或图纸。用户只处理自行选择的图片。
- MARD 色卡 JSON 随仓库本地加载。其上游数据说明与 CC BY 4.0 来源见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。屏幕 HEX 值仅作参考，实体拼豆可能有色差。

## Supabase 配置

1. 在 Supabase 项目启用 Email Auth，并按项目策略设置邮箱确认。
2. 在 Supabase SQL Editor 按顺序执行 [`supabase/migrations/202612130001_create_patterns.sql`](supabase/migrations/202612130001_create_patterns.sql) 与 [`supabase/migrations/202612140001_rectangular_patterns.sql`](supabase/migrations/202612140001_rectangular_patterns.sql)。
3. 将 `supabase.local.json.example` 复制为 `supabase.local.json`，填入 Supabase Project URL 和公开 anon key。真实配置文件已加入 `.gitignore`，不得提交。
4. 使用本地配置运行或构建：

```powershell
Copy-Item supabase.local.json.example supabase.local.json
# 编辑 supabase.local.json 填入 Project URL 与公开 anon key
flutter run --dart-define-from-file=supabase.local.json
```

不配置该文件也可使用图纸生成、保存和查看等本地功能；账号与云同步在完成 Supabase 配置后启用。真实项目上的注册、RLS 和多设备验收需使用项目维护者的 Supabase 环境完成。

**正式发布禁止省略配置**：发布包必须使用仓库内的 `tool/build_release.ps1`，它会在构建前检查 `supabase.local.json` 是否存在且只含 `SUPABASE_URL` 与公开 `SUPABASE_ANON_KEY`，并在构建后检查两个资产是否带入公开配置、未带入 `service_role` 或其他服务端高权限凭据。缺少配置或检查失败时脚本会直接中止，禁止发布本地模式包。

## 下载

可从 [最新 Release](https://github.com/liquor8486/pindou/releases/latest) 下载，也可使用稳定直链：

| 文件 | 下载 |
| :--- | :--- |
| Android APK | [PinDou-android.apk](https://github.com/liquor8486/pindou/releases/latest/download/PinDou-android.apk) |
| Windows x64 | [PinDou-windows-x64.zip](https://github.com/liquor8486/pindou/releases/latest/download/PinDou-windows-x64.zip) |
| SHA-256 校验 | [SHA256SUMS.txt](https://github.com/liquor8486/pindou/releases/latest/download/SHA256SUMS.txt) |

Android APK 使用 Flutter 默认调试签名，安装时需允许安装未知来源应用；请用 `SHA256SUMS.txt` 校验下载文件。构建本地 Supabase 版本的命令：

从 v0.2.4 起，个人中心检查到新版后可在 App 内下载并校验：Android 会请求“允许安装未知应用”权限并打开系统安装界面；Windows 会打开 ZIP 所在下载目录，退出旧版后将 ZIP 解压并覆盖旧版本。v0.2.3 及更早版本尚无应用内更新器，首次升级到 v0.2.4 需手动安装一次。Android 系统权限与安装链路仍待真机验证。

```powershell
cd D:\T3code\pindou
flutter pub get
flutter build apk --release --dart-define-from-file=supabase.local.json
flutter build windows --release --dart-define-from-file=supabase.local.json
# 正式发布（会阻止缺少 Supabase 配置或包含高权限密钥的构建）
.\tool\build_release.ps1 -Version 0.4.8
```

APK 输出位置：`build\app\outputs\flutter-apk\app-release.apk`。正式商店分发前需配置自己的 Android 签名密钥。

## 本地开发

要求 Flutter 3.50+、Dart 3.14+ 与 Android SDK；开发 Windows 桌面版还需 Visual Studio C++ 桌面工作负载。

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d windows
# 或连接 Android 设备后
flutter run -d <设备 ID>
```

图片库 [`image`](https://pub.dev/packages/image) 负责本机解码/图像计算；`image_picker` 提供相册与 Android 相机入口；`share_plus` 调用系统分享面板；`supabase_flutter` 提供可选认证与图纸记录同步。

## 色差与配色算法

1. 将裁剪图按目标网格划分；全覆盖遍历落入每格的像素，边缘像素按与格子的几何重叠比例加权。
2. 以 4-bit RGB 直方图最高权重桶估计主色，通道中位数减弱桶内压缩抖动；Alpha 为 0 不计入，半透明按白底合成。
3. 仅当次级颜色簇至少包含 2 个相邻源像素、面积权重达到格面积 2.5%、与主色 CIE76 ΔE≥24、空间相邻度≥0.20、紧凑度≥0.20 且触及不超过 2 条格边界时，才作为显著细节候选；孤立压缩点通常达不到支撑条件。像素画另进行通用低色数规则网格估计和对齐。
4. 将 sRGB 转换到 CIE Lab（D65），以 ΔE76 匹配 MARD 色号。纯色背景清理要求边框背景占多数，且小色块与背景 Lab 色差在用户选择阈值内；较大的连片阴影不按孤点抹除。
5. 颜色合并档位默认为「中度」；合并只在相近 Lab 色差和相同感知色系内选择已有主色号，用量统计始终来自格子数组，颗数守恒。

阈值是通用启发式而非对所有图片的质量保证。10 类合成图的自动参考标签不能代替真实照片、插画和人工参考格图；该扩展基准尚待取得真实样片后完成。

## 路线图

- [x] MVP：相册/拍照、裁剪、三档尺寸、主色 + Lab 配色、色数上限、图纸固定预览与缩放、用量清单、PNG 分享。
- [x] 本地图纸库、邮箱账号与 Supabase 图纸同步。
- [ ] 自定义长宽与网格尺寸。
- [ ] 色卡切换与实体色卡校准辅助。
- [ ] 打印排版、分页与 PDF 导出。
- [ ] 更多无障碍与桌面快捷操作。

路线图未实现项目不会作为现有功能宣传。

## 项目文件

- [更新记录](CHANGELOG.md)
- [贡献指南](CONTRIBUTING.md)
- [开发说明](AGENTS.md)
- [开发进度与验证记录](PROGRESS.md)
- [第三方数据致谢](THIRD_PARTY_NOTICES.md)
- [MIT 许可证](LICENSE)
- [Supabase schema / RLS migration](supabase/migrations/202612130001_create_patterns.sql)
