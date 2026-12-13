import 'package:material_ui/material_ui.dart';

import '../../services/auth_service.dart';
import '../../services/app_services.dart';
import '../../theme.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({required this.services, super.key});

  final AppServices services;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _registerMode = false;
  bool _busy = false;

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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      if (!_registerMode && _auth.currentUser != null) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('账号操作失败：${readableAuthError(error)}')),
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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已退出登录。')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('退出失败：${readableAuthError(error)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
    return Scaffold(
      appBar: AppBar(title: const Text('个人中心')),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _auth,
          builder: (context, _) {
            final user = _auth.currentUser;
            if (user != null) {
              return _SignedInView(
                email: user.email ?? '已登录账号',
                configured: widget.services.supabaseConfigured,
                busy: _busy,
                onSignOut: _signOut,
              );
            }
            return _SignedOutView(
              formKey: _formKey,
              emailController: _emailController,
              passwordController: _passwordController,
              registerMode: _registerMode,
              busy: _busy,
              configured: widget.services.supabaseConfigured,
              onModeChanged: (register) =>
                  setState(() => _registerMode = register),
              onSubmit: _submit,
            );
          },
        ),
      ),
    );
  }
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Color(0xFFE5EFE1),
                  child: Icon(
                    Icons.person_rounded,
                    color: PinDouTheme.forest,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                const Text('当前账号', style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 5),
                Text(
                  email,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: PinDouTheme.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  configured
                      ? '已登录，图纸数据会在网络可用时同步。'
                      : '当前仅本地模式，配置 Supabase 后可同步图纸。',
                  style: const TextStyle(color: Colors.black54, height: 1.45),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: PinDouTheme.forest,
                  size: 32,
                ),
                const SizedBox(height: 12),
                Text(
                  registerMode ? '创建 PinDou 账号' : '登录 PinDou',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: PinDouTheme.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  configured
                      ? '登录后可在手机与 Windows 之间同步图纸；原图不会上传。'
                      : '未登录也可以完整生成和查看图纸。当前尚未配置云端账号服务。',
                  style: const TextStyle(color: Colors.black54, height: 1.45),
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
        const Text(
          '图纸生成始终在本机完成；登录后仅同步图纸数据、色号数组和用量统计。',
          style: TextStyle(fontSize: 12, height: 1.5, color: Colors.black54),
        ),
      ],
    );
  }
}
