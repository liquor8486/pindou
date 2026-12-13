# PinDou 拼豆图纸生成器

<div align="center">

<img src="assets/brand/pindou.svg" width="76" height="76" alt="PinDou 拼豆图纸生成器图标" />

# PinDou

**v0.1.0 · Android 优先 / Windows · MIT**

把自己的照片变成可数格、可配色的拼豆图纸。所有图片分析均在设备本地完成。

[Android APK 直链（首个 Release 发布后可用）](https://github.com/liquor8486/pindou/releases/latest/download/PinDou-android.apk) · [所有版本](https://github.com/liquor8486/pindou/releases)

[问题反馈](https://github.com/liquor8486/pindou/issues) · [参与贡献](CONTRIBUTING.md) · [更新记录](CHANGELOG.md)

![MIT](https://img.shields.io/badge/License-MIT-blue.svg)
![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B?logo=flutter&logoColor=white)
![Platforms](https://img.shields.io/badge/Platform-Android%20%7C%20Windows-56745F)

</div>

---

## 功能状态

| 功能 | 状态 | 说明 |
| :--- | :---: | :--- |
| 从相册选图 | ✅ 已实现 | Android 与 Windows 本机导入 |
| 拍照 | ✅ 已实现 | Android 相机；Windows 不提供相机入口 |
| 方形裁剪 | ✅ 已实现 | 拖动取景框并调整范围 |
| 29 / 52 / 104 格图纸 | ✅ 已实现 | 输出对应正方形格数 |
| 主色采样与 MARD 配色 | ✅ 已实现 | 每格取众数主色，使用 CIE Lab ΔE76，不以 RGB 距离比较 |
| 颜色数量限制 | ✅ 已实现 | 8–221 色可调 |
| 缩放图纸、格内色号 | ✅ 已实现 | 双指缩放/平移；点色号高亮同色格 |
| 分色用量清单 | ✅ 已实现 | 每色颗数与总数对应非透明格数 |
| 导出并分享 PNG 图纸 | ✅ 已实现 | 图纸内含色号与格线 |
| 云端处理/账号/作品同步 | ⏳ 未实现 | 当前版本不包含，也不会上传图片 |

## 隐私与图案来源

- 图片选取后的裁剪、采样与配色均在本地设备执行；Release APK 不请求 `INTERNET` 权限。Flutter Debug/Profile 构建会按开发工具默认配置加入该权限以支持调试连接，但应用代码没有图片上传流程。
- 项目不捆绑或提供任何受版权保护的角色、插画或图纸。用户只处理自行选择的图片。
- MARD 色卡 JSON 随仓库本地加载。其上游数据说明与 CC BY 4.0 来源见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。屏幕 HEX 值仅作参考，实体拼豆可能有色差。

## 下载

首个 GitHub Release 尚未发布，APK 直链暂不可用；发布后上方直链将指向最新版 `PinDou-android.apk`。目前可从源码构建：

```powershell
cd D:\T3code\pindou
flutter pub get
flutter build apk --release
```

APK 输出位置：`build\app\outputs\flutter-apk\app-release.apk`。当前 Android Release 使用 Flutter 默认调试签名，仅供自行测试；正式商店分发前需配置自己的签名密钥。Windows 桌面目标可通过 `flutter build windows` 构建。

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

图片处理库 [`image`](https://pub.dev/packages/image) 负责本机解码/图像计算；`image_picker` 提供相册与 Android 相机入口；`share_plus` 调用系统分享面板。项目没有联网传图依赖。

## 色差与配色算法

1. 将裁剪图按目标网格划分区域。
2. 对每个区域做采样颜色直方图，选取占比最高色相桶中的真实高频像素作为主色，不对像素 RGB 求平均。
3. 将 sRGB 转换到 CIE Lab（D65），以 ΔE76 欧氏色差匹配 MARD 色号。
4. 先统计最常用的初配色，按用户设置保留不超过 N 种，再在保留色板内以 Lab ΔE76 重新匹配。
5. Alpha 为 0 的格子不计入用量；半透明像素以白色拼豆底色合成后参与配色。

## 路线图

- [x] MVP：相册/拍照、裁剪、三档尺寸、主色 + Lab 配色、色数上限、图纸缩放/高亮、用量清单、PNG 分享。
- [ ] 自定义长宽与网格尺寸。
- [ ] 最近图纸本地保存、重命名与再次编辑。
- [ ] 色卡切换与实体色卡校准辅助。
- [ ] 打印排版、分页与 PDF 导出。
- [ ] 更多无障碍与桌面快捷操作。

路线图未实现项目不会作为现有功能宣传。

## 项目文件

- [更新记录](CHANGELOG.md)
- [贡献指南](CONTRIBUTING.md)
- [开发说明](AGENTS.md)
- [开发进度](PROGRESS.md)
- [第三方数据致谢](THIRD_PARTY_NOTICES.md)
- [MIT 许可证](LICENSE)
