import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'user_facing_error.dart';

class AuthService extends ChangeNotifier {
  AuthService({SupabaseClient? client}) : _client = client {
    _user = client?.auth.currentUser;
    _subscription = client?.auth.onAuthStateChange.listen((state) {
      _setUser(state.session?.user);
    });
  }

  final SupabaseClient? _client;
  late User? _user;
  StreamSubscription<AuthState>? _subscription;

  SupabaseClient? get client => _client;
  bool get isConfigured => _client != null;
  User? get currentUser => _user;
  String? get email => _user?.email;
  Stream<User?> get userChanges =>
      _client?.auth.onAuthStateChange.map((state) => state.session?.user) ??
      const Stream<User?>.empty();

  Future<String> signUp({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
    );
    if (response.session == null) return '注册成功，请查收确认邮件后再登录。';
    return '注册成功，已自动登录。';
  }

  Future<String> signIn({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    return '登录成功。';
  }

  Future<void> signOut() async {
    final client = _requireClient();
    await client.auth.signOut();
  }

  String unavailableMessage() =>
      isConfigured ? '当前账号服务不可用，请稍后重试。' : '尚未配置 Supabase，当前为本地模式。';

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw StateError(unavailableMessage());
    }
    return client;
  }

  void _setUser(User? user) {
    if (_user?.id == user?.id && _user?.email == user?.email) return;
    _user = user;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

String readableAuthError(Object error) {
  return userFacingError(error, fallback: '账号操作失败，请检查网络后重试。');
}
