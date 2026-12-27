import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/color_merge_strength.dart';
import '../../services/app_services.dart';
import '../../services/app_settings.dart';
import '../../services/app_updates.dart';
import '../../services/auth_service.dart';
import '../../services/update_installer.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';
import 'update_install_dialog.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    required this.services,
    this.updateClientFactory,
    this.updateInstallServiceFactory,
    this.packageVersionLoader,
    super.key,
  });

  final AppServices services;
  final http.Client Function()? updateClientFactory;
  final UpdateInstallService Function()? updateInstallServiceFactory;
  final Future<String> Function()? packageVersionLoader;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _registerMode = false;
  bool _busy = false;
  bool _checkingUpdates = false;
  String? _installedVersion;
  bool _versionUnavailable = false;
  late final Future<String?> _installedVersionFuture = _loadInstalledVersion();

  @override
  void initState() {
    super.initState();
    unawaited(_installedVersionFuture);
  }

  Future<String?> _loadInstalledVersion() async {
    try {
      final version =
          await (widget.packageVersionLoader ?? readInstalledAppVersion)();
      Version.parse(version);
      if (mounted) setState(() => _installedVersion = version);
      return version;
    } catch (_) {
      if (mounted) setState(() => _versionUnavailable = true);
      return null;
    }
  }

  AuthService get _auth => widget.services.auth;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      final message = _registerMode
          ? await _auth.signUp(
              email: _emailController.text,
              password: _passwordController.text,
            )
          : await _auth.signIn(
              email: _emailController.text,
              password: _passwordController.text,
            );
      if (!mounted) return;
      showAppNotice(context, message);
      _passwordController.clear();
    } catch (error) {
      if (mounted) {
        showAppNotice(
          context,
          '账号操作失败：${readableAuthError(error)}',
          kind: NoticeKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await _auth.signOut();
      if (mounted) {
        showAppNotice(context, '已退出登录。');
      }
    } catch (error) {
      if (mounted) {
        showAppNotice(
          context,
          '退出失败：${readableAuthError(error)}',
          kind: NoticeKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePreference(Future<void> save) async {
    try {
      await save;
    } catch (_) {
      if (!mounted) return;
      showAppNotice(context, '无法保存设置，本次使用仍会生效。', kind: NoticeKind.error);
    }
  }

  Future<void> _openLink(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The platform may not have a browser configured.
    }
    if (!mounted) return;
    showAppNotice(context, '无法打开链接，请检查默认浏览器设置。', kind: NoticeKind.error);
  }

  Future<void> _checkUpdates() async {
    if (_checkingUpdates) return;
    setState(() => _checkingUpdates = true);
    final currentVersion = await _installedVersionFuture;
    if (currentVersion == null) {
      if (mounted) {
        showAppNotice(
          context,
          '无法读取本机应用版本，暂时不能安全比较更新。',
          kind: NoticeKind.error,
        );
        setState(() => _checkingUpdates = false);
      }
      return;
    }
    final client = widget.updateClientFactory?.call() ?? http.Client();
    late final LatestRelease latest;
    try {
      latest = await fetchLatestRelease(client);
    } on UpdateCheckException catch (error) {
      if (!mounted) return;
      showAppNotice(
        context,
        '检查更新失败：${error.reason}',
        kind: NoticeKind.error,
        action: (label: '重试', onPressed: _checkUpdates),
      );
      setState(() => _checkingUpdates = false);
      return;
    } finally {
      client.close();
    }
    if (!mounted) return;
    try {
      if (latest.version > Version.parse(currentVersion)) {
        final install = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('发现新版本 v${latest.version}'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('当前版本 v$currentVersion'),
                    const SizedBox(height: 12),
                    const Text(
                      '更新说明',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(latest.notes),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('稍后'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('立即更新'),
              ),
            ],
          ),
        );
        if (install == true && mounted) {
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => UpdateInstallDialog(
              release: latest,
              installService:
                  widget.updateInstallServiceFactory?.call() ??
                  PlatformUpdateInstallService(),
            ),
          );
        }
      } else {
        showAppNotice(context, '已是最新版 v$currentVersion');
      }
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subtle = PinDouTheme.subtleInk(context);
    return StudioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('个人中心')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListenableBuilder(
                listenable: Listenable.merge([_auth, widget.services.settings]),
                builder: (context, _) {
                  final user = _auth.currentUser;
                  final settings = widget.services.settings;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
                    children: [
                      const _SectionTitle('账号', beadColor: PinDouTheme.forest),
                      if (user != null)
                        _SignedInView(
                          email: user.email ?? '已登录账号',
                          configured: widget.services.supabaseConfigured,
                          busy: _busy,
                          onSignOut: _signOut,
                        )
                      else
                        _SignedOutView(
                          formKey: _formKey,
                          emailController: _emailController,
                          passwordController: _passwordController,
                          registerMode: _registerMode,
                          busy: _busy,
                          configured: widget.services.supabaseConfigured,
                          onModeChanged: (register) =>
                              setState(() => _registerMode = register),
                          onSubmit: _submit,
                        ),
                      const SizedBox(height: 22),
                      const _SectionTitle('设置', beadColor: PinDouTheme.slate),
                      _PreferencesCard(
                        settings: settings,
                        onSave: _savePreference,
                      ),
                      const SizedBox(height: 22),
                      const _SectionTitle('关于', beadColor: PinDouTheme.coral),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            ListTile(
                              leading: _AboutBadge(
                                icon: Icons.info_outline_rounded,
                                color: PinDouTheme.forest,
                              ),
                              title: const Text(
                                '版本号',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                'v${_installedVersion ?? (_versionUnavailable ? '不可用' : '读取中')}',
                                style: TextStyle(color: subtle),
                              ),
                            ),
                            ListTile(
                              leading: _AboutBadge(
                                icon: Icons.system_update_alt_rounded,
                                color: PinDouTheme.slate,
                              ),
                              title: Text(
                                _checkingUpdates ? '正在检查…' : '检查更新',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onTap: _checkingUpdates ? null : _checkUpdates,
                            ),
                            ListTile(
                              leading: _AboutBadge(
                                icon: Icons.code_rounded,
                                color: PinDouTheme.coral,
                              ),
                              title: const Text(
                                'GitHub 仓库',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              trailing: Icon(
                                Icons.open_in_new_rounded,
                                size: 18,
                                color: subtle,
                              ),
                              onTap: () => _openLink(repositoryUri),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutBadge extends StatelessWidget {
  const _AboutBadge({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Icon(icon, color: color, size: 19),
  );
}

class _SignedInView extends StatelessWidget {
  const _SignedInView({
    required this.email,
    required this.configured,
    required this.busy,
    required this.onSignOut,
  });

  final String email;
  final bool configured;
  final bool busy;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final subtle = PinDouTheme.subtleInk(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PinDouTheme.forest.withValues(alpha: .14),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    size: 30,
                    color: PinDouTheme.forest,
                  ),
                ),
                const SizedBox(height: 16),
                Text('当前账号', style: TextStyle(color: subtle, fontSize: 12.5)),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  configured
                      ? '已登录，图纸数据会在网络可用时同步。'
                      : '当前仅本地模式，配置 Supabase 后可同步图纸。',
                  style: TextStyle(height: 1.45, color: subtle),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: busy ? null : onSignOut,
          icon: const Icon(Icons.logout_rounded),
          label: Text(busy ? '正在退出…' : '退出登录'),
        ),
      ],
    );
  }
}

class _SignedOutView extends StatelessWidget {
  const _SignedOutView({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.registerMode,
    required this.busy,
    required this.configured,
    required this.onModeChanged,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool registerMode;
  final bool busy;
  final bool configured;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xDD25211E), Color(0xCC271F1B)]
                  : const [
                      Color(0xF0F6F1EA),
                      Color(0xF5FAF8F4),
                      Color(0xEEF4E4D9),
                    ],
            ),
            border: Border.all(
              width: 1.2,
              color: dark
                  ? Colors.white.withValues(alpha: .16)
                  : Colors.white.withValues(alpha: .94),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/brand/pindou.png',
                      width: 44,
                      height: 44,
                      semanticLabel: 'PinDou 图标',
                    ),
                    const Spacer(),
                    Icon(
                      configured
                          ? Icons.cloud_outlined
                          : Icons.cloud_off_rounded,
                      size: 24,
                      color: subtle,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  registerMode ? '创建 PinDou 账号' : '登录 PinDou',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  configured
                      ? '登录后可在手机与 Windows 之间同步图纸；原图不会上传。'
                      : '未登录也可以完整生成和查看图纸。当前尚未配置云端账号服务。',
                  style: TextStyle(height: 1.45, color: subtle),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(
              value: false,
              label: Text('登录'),
              icon: Icon(Icons.login_rounded),
            ),
            ButtonSegment<bool>(
              value: true,
              label: Text('注册'),
              icon: Icon(Icons.person_add_alt_1_rounded),
            ),
          ],
          selected: {registerMode},
          onSelectionChanged: (selection) => onModeChanged(selection.first),
        ),
        const SizedBox(height: 16),
        Form(
          key: formKey,
          child: Column(
            children: [
              TextFormField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: '邮箱'),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty || !email.contains('@')) return '请输入有效邮箱';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: passwordController,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: const InputDecoration(labelText: '密码（至少 6 位）'),
                validator: (value) =>
                    (value?.length ?? 0) < 6 ? '密码至少 6 位' : null,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy ? null : onSubmit,
                  icon: Icon(
                    registerMode
                        ? Icons.person_add_alt_1_rounded
                        : Icons.login_rounded,
                  ),
                  label: Text(
                    busy
                        ? '处理中…'
                        : registerMode
                        ? '注册账号'
                        : '登录',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '图纸生成始终在本机完成；登录后仅同步图纸数据、色号数组和用量统计。',
          style: TextStyle(fontSize: 12, height: 1.5, color: subtle),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.beadColor});

  final String title;
  final Color beadColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          PerlerBeadSwatch(color: beadColor, size: 15),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _PreferencesCard extends StatelessWidget {
  const _PreferencesCard({required this.settings, required this.onSave});

  final AppSettings settings;
  final ValueChanged<Future<void>> onSave;

  @override
  Widget build(BuildContext context) {
    final settings = this.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PreferencePanel(
          icon: Icons.palette_outlined,
          accent: PinDouTheme.forest,
          title: '外观',
          subtitle: '选择更适合当前环境的显示方式。',
          child: InputDecorator(
            decoration: const InputDecoration(labelText: '主题外观'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<ThemeMode>(
                isExpanded: true,
                value: settings.themeMode,
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('跟随系统'),
                  ),
                  DropdownMenuItem(value: ThemeMode.light, child: Text('浅色')),
                  DropdownMenuItem(value: ThemeMode.dark, child: Text('深色')),
                ],
                onChanged: (value) {
                  if (value != null) onSave(settings.setThemeMode(value));
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _PreferencePanel(
          icon: Icons.grid_view_rounded,
          accent: PinDouTheme.slate,
          title: '图纸生成',
          subtitle: '调整近似色的合并幅度，主体尺寸仍由系统自动估算。',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InputDecorator(
                decoration: const InputDecoration(labelText: '颜色合并强度'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ColorMergeStrength>(
                    isExpanded: true,
                    value: settings.colorMergeStrength,
                    items: [
                      for (final strength in ColorMergeStrength.values)
                        DropdownMenuItem(
                          value: strength,
                          child: Text(
                            '${strength.label}（同色系目标 ≤${strength.maxColorsPerHue} 色）',
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        onSave(settings.setColorMergeStrength(value));
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _PreferenceInfoRow(
                icon: Icons.aspect_ratio_rounded,
                title: '图纸尺寸',
                subtitle: '按主体比例与图片复杂度自动估算',
                color: PinDouTheme.slate,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _PreferencePanel(
          icon: Icons.shield_outlined,
          accent: PinDouTheme.coral,
          title: '隐私与同步',
          subtitle: '图片识别在本机完成，原图不会上传。',
          child: _PreferenceInfoRow(
            icon: Icons.cloud_sync_outlined,
            title: '图纸数据同步',
            subtitle: '登录后同步图纸名称、色格与用量；未登录时保存在本机。',
            color: PinDouTheme.forest,
          ),
        ),
      ],
    );
  }
}

class _PreferencePanel extends StatelessWidget {
  const _PreferencePanel({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final subtle = PinDouTheme.subtleInk(context);
    return GlassSurface(
      radius: 23,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AboutBadge(icon: icon, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: subtle,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _PreferenceInfoRow extends StatelessWidget {
  const _PreferenceInfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final subtle = PinDouTheme.subtleInk(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 21, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(color: subtle, fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
