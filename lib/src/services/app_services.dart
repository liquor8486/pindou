import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/local_pattern_store.dart';
import '../data/pattern_repository.dart';
import 'app_settings.dart';
import 'auth_service.dart';
import 'pattern_remote_data_source.dart';
import 'user_facing_error.dart';

class AppServices {
  AppServices._({
    required this.auth,
    required this.patterns,
    required this.settings,
    required this.supabaseConfigured,
    this.configurationMessage,
  });

  final AuthService auth;
  final PatternRepository patterns;
  final AppSettings settings;
  final bool supabaseConfigured;
  final String? configurationMessage;
  StreamSubscription<dynamic>? _authSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  static AppServices? _offlineForTests;

  static AppServices get offlineForTests {
    return _offlineForTests ??= AppServices.offline();
  }

  factory AppServices.offline({AuthService? auth, AppSettings? settings}) {
    final account = auth ?? AuthService();
    return AppServices._(
      auth: account,
      patterns: PatternRepository(
        local: MemoryPatternLocalDataSource(),
        currentUserId: () => account.currentUser?.id,
      ),
      settings: settings ?? AppSettings.memory(),
      supabaseConfigured: account.isConfigured,
    );
  }

  static Future<AppServices> create() async {
    final settings = await AppSettings.load();
    final local = await JsonPatternLocalDataSource.open();
    SupabaseClient? client;
    String? configurationMessage;
    final url = const String.fromEnvironment('SUPABASE_URL');
    final anonKey = const String.fromEnvironment('SUPABASE_ANON_KEY');

    if (url.isNotEmpty && anonKey.isNotEmpty) {
      try {
        await Supabase.initialize(
          url: url,
          publishableKey: anonKey,
          authOptions: const FlutterAuthClientOptions(persistSession: true),
        );
        client = Supabase.instance.client;
      } catch (error) {
        configurationMessage =
            '云端服务配置无法初始化，已切换为本地模式：${userFacingError(error)}';
      }
    } else {
      configurationMessage = '未配置 Supabase URL / anon key，当前使用本地模式。';
    }

    final auth = AuthService(client: client);
    final repository = PatternRepository(
      local: local,
      currentUserId: () => auth.currentUser?.id,
      remote: client == null ? null : SupabasePatternRemoteDataSource(client),
    );
    await repository.load();
    final services = AppServices._(
      auth: auth,
      patterns: repository,
      settings: settings,
      supabaseConfigured: client != null,
      configurationMessage: configurationMessage,
    );
    services._authSubscription = auth.userChanges.listen((_) {
      unawaited(repository.handleAuthChanged());
    });
    services._connectivitySubscription = Connectivity().onConnectivityChanged
        .listen((results) {
          if (results.any((result) => result != ConnectivityResult.none) &&
              auth.currentUser != null) {
            unawaited(_syncQuietly(repository));
          }
        });
    unawaited(repository.handleAuthChanged());
    return services;
  }

  Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _connectivitySubscription?.cancel();
    auth.dispose();
    patterns.dispose();
    settings.dispose();
  }
}

Future<void> _syncQuietly(PatternRepository repository) async {
  try {
    await repository.sync();
  } catch (_) {
    // The local copy remains available; the next connectivity event retries.
  }
}
