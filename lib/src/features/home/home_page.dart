import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/bead_color.dart';
import '../../services/app_services.dart';
import '../../services/app_settings.dart';
import '../../services/app_updates.dart';
import '../../widgets/app_notice.dart';
import '../../theme.dart';
import '../account/account_page.dart';
import '../library/pattern_library_page.dart';
import '../crop/crop_page.dart';
import '../pattern/pattern_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({this.services, super.key});

  final AppServices? services;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppServices get _services => widget.services ?? AppServices.offlineForTests;
  final Future<BeadPalette> _paletteFuture = BeadPalette.load();
  final ImagePicker _picker = ImagePicker();
  int? _selectedSize;
  int get _size => _selectedSize ?? _services.settings.gridSize;
  bool _busy = false;

  Future<void> _chooseImage(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 100,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 30 * 1024 * 1024) {
        throw const FormatException('图片大于 30 MB，请先缩小后再试。');
      }
      final imageProvider = ResizeImage(
        MemoryImage(bytes),
        width: 2048,
        height: 2048,
        policy: ResizeImagePolicy.fit,
      );
      Object? imageDecodeError;
      await precacheImage(
        imageProvider,
        context,
        onError: (error, _) => imageDecodeError = error,
      );
      if (!mounted) return;
      if (imageDecodeError != null) {
        throw FormatException('无法解码图片：$imageDecodeError');
      }
      final cropped = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(
          builder: (_) =>
              CropPage(imageBytes: bytes, imageProvider: imageProvider),
        ),
      );
      if (cropped == null || !mounted) return;
      final palette = await _paletteFuture;
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PatternPage(
            imageBytes: cropped,
            palette: palette,
            initialSize: _size,
            initialMaxColors: _services.settings.colorLimitFor(_size),
            automaticColorLimit: !_services.settings.hasCustomColorLimit,
            mergeStrength: _services.settings.colorMergeStrength,
            repository: _services.patterns,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        showAppNotice(context, '图片处理失败：$error', kind: NoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<BeadPalette>(
          future: _paletteFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text('色卡载入失败：${snapshot.error}'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final paletteCount = snapshot.data!.colors.length;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
                  children: [
                    AnimatedBuilder(
                      animation: _services.auth,
                      builder: (context, _) {
                        final user = _services.auth.currentUser;
                        final email = user?.email;
                        return Row(
                          children: [
                            Image.asset(
                              'assets/brand/pindou.png',
                              width: 44,
                              height: 44,
                              semanticLabel: 'PinDou 应用图标',
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'PinDou',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            _HeaderAction(
                              label: '图纸',
                              icon: const Icon(Icons.photo_library_outlined),
                              onTap: () => Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PatternLibraryPage(services: _services),
                                ),
                              ),
                            ),
                            _HeaderAction(
                              label: user == null ? '登录' : '个人中心',
                              icon: user == null
                                  ? const Icon(Icons.login_rounded)
                                  : CircleAvatar(
                                      radius: 12,
                                      child: email == null || email.isEmpty
                                          ? const Icon(Icons.person, size: 16)
                                          : Text(
                                              String.fromCharCode(
                                                email.runes.first,
                                              ).toUpperCase(),
                                            ),
                                    ),
                              onTap: () async {
                                final previousDefault =
                                    _services.settings.gridSize;
                                await Navigator.of(context).push<void>(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AccountPage(services: _services),
                                  ),
                                );
                                if (mounted &&
                                    previousDefault !=
                                        _services.settings.gridSize) {
                                  setState(() => _selectedSize = null);
                                }
                              },
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    _HeroCard(paletteCount: paletteCount),
                    const SizedBox(height: 26),
                    Text(
                      '开始一张新图纸',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: PinDouTheme.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '先选图纸尺寸，再从相册选图或直接拍照。',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: Colors.black54),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        for (final dimension in AppSettings.gridSizes) ...[
                          Expanded(
                            child: _SizeChoice(
                              size: dimension,
                              selected: _size == dimension,
                              onTap: () =>
                                  setState(() => _selectedSize = dimension),
                            ),
                          ),
                          if (dimension != 104) const SizedBox(width: 10),
                        ],
                      ],
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _chooseImage(ImageSource.gallery),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.photo_library_outlined),
                      label: Text(_busy ? '正在准备图片…' : '从相册选图'),
                    ),
                    if (Platform.isAndroid) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _chooseImage(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('拍一张照片'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PinDouTheme.forest,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    const _PrivacyNote(),
                    const SizedBox(height: 18),
                    const Center(
                      child: Text(
                        '本机生成 · MARD 221 色 · PinDou v$appVersion',
                        style: TextStyle(fontSize: 12, color: Colors.black45),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(56, 56),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      onPressed: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.paletteCount});
  final int paletteCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE5EFE1), Color(0xFFF4EDE3)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    '像素灵感，变成一颗颗豆',
                    style: TextStyle(
                      color: PinDouTheme.forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  '把喜欢的照片，\n做成拼豆图纸。',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: PinDouTheme.ink,
                    height: 1.22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '本地取主色 · Lab 色差配色\n内置 $paletteCount 色 MARD 色卡',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    height: 1.5,
                    color: PinDouTheme.ink.withValues(alpha: .72),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          const _BeadArt(),
        ],
      ),
    );
  }
}

class _BeadArt extends StatelessWidget {
  const _BeadArt();

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFFE98D78),
      Color(0xFFEBCB82),
      Color(0xFF88A987),
      Color(0xFFD9B5AA),
      Color(0xFF8BA7AE),
      Color(0xFFDAD4E8),
      Color(0xFFC68E6A),
      Color(0xFFE7D8BB),
      Color(0xFF56745F),
    ];
    return Transform.rotate(
      angle: -.12,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .74),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A344638),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < 5; row++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var column = 0; column < 5; column++)
                    Container(
                      width: 18,
                      height: 18,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color:
                            colors[(row * 2 + column + (row == 2 ? 1 : 0)) %
                                colors.length],
                        borderRadius: BorderRadius.circular(6),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x1A23342D),
                            blurRadius: 2,
                            offset: Offset(1, 2),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SizeChoice extends StatelessWidget {
  const _SizeChoice({
    required this.size,
    required this.selected,
    required this.onTap,
  });
  final int size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE5EFE1) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? PinDouTheme.forest : const Color(0xFFE8E7DF),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              '$size × $size',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: selected ? PinDouTheme.forest : PinDouTheme.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$size 格',
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: PinDouTheme.forest, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              '原图始终在设备本地处理，不会上传；登录后仅同步图纸数据、色号数组和用量统计。应用不内置任何受版权保护的图案。',
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                color: PinDouTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
