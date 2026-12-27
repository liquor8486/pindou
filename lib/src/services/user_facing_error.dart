import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Converts implementation/network errors to short Chinese UI text.
/// Raw SDK messages can contain English, schema internals, or transport data.
String userFacingError(Object error, {String fallback = '操作失败，请稍后重试。'}) {
  if (error is PostgrestException) {
    final diagnostic =
        '${error.message} ${error.details ?? ''} ${error.hint ?? ''}'
            .toLowerCase();
    switch (error.code) {
      case 'PGRST204':
      case '42703':
        for (final entry in const <String, String>{
          'height': '高度',
          'width': '宽度',
          'grid_size': '兼容网格尺寸',
          'cells': '格子数据',
          'color_counts': '用量数据',
          'user_id': '账号归属',
        }.entries) {
          if (diagnostic.contains("'${entry.key}'") ||
              diagnostic.contains('"${entry.key}"')) {
            return '云端图纸表缺少「${entry.value}」字段，请执行 v0.4.4 云端迁移 SQL 后重试；作品已保存在本机。';
          }
        }
        return '云端图纸表缺少 v0.4.4 所需字段，请执行云端迁移 SQL 后重试；作品已保存在本机。';
      case 'PGRST205':
      case '42P01':
        return '云端图纸表尚未就绪，作品已保存在本机；请完成数据库升级后重试同步。';
      case '42501':
        return '云端拒绝了本次操作，请检查账号权限后重试。';
      case '23505':
        return '云端已有相同记录，请刷新图纸列表后重试。';
      case '23514':
        if (diagnostic.contains('patterns_grid_size_check') ||
            diagnostic.contains('patterns_grid_size_range')) {
          return '云端仍限制旧网格尺寸（29、52、104），78×78 自由画布无法同步；请执行 v0.4.4 云端迁移 SQL。作品已保存在本机。';
        }
        if (diagnostic.contains('patterns_width_range')) {
          return '云端图纸宽度范围仍未升级到 256 格，请执行 v0.4.4 云端迁移 SQL。作品已保存在本机。';
        }
        if (diagnostic.contains('patterns_height_range')) {
          return '云端图纸高度范围仍未升级到 256 格，请执行 v0.4.4 云端迁移 SQL。作品已保存在本机。';
        }
        return '云端拒绝了图纸尺寸或格子数量约束，请执行 v0.4.4 云端迁移 SQL 并重试；作品已保存在本机。';
      case '22P02':
        return '图纸数据格式不符合云端要求，请更新应用后重试。';
      default:
        return '云端同步失败，请检查网络后重试。';
    }
  }
  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login') ||
        message.contains('invalid_credentials')) {
      return '邮箱或密码不正确，请检查后重试。';
    }
    if (message.contains('already registered') ||
        message.contains('user already exists')) {
      return '该邮箱已注册，请直接登录。';
    }
    if (message.contains('email not confirmed')) {
      return '邮箱尚未验证，请先查收验证邮件。';
    }
    if (message.contains('rate limit') || message.contains('too many')) {
      return '操作过于频繁，请稍后再试。';
    }
    return '账号服务请求失败，请检查网络和登录信息后重试。';
  }
  if (error is TimeoutException) return '请求超时，请检查网络后重试。';
  if (error is SocketException || error is HttpException) {
    return '网络不可用，请检查连接后重试。';
  }
  if (error is FileSystemException) return '本机文件读写失败，请检查存储空间和权限。';
  if (error is PlatformException) return '系统操作失败，请检查应用权限后重试。';
  if (error is FormatException) {
    final message = error.message;
    return _containsChinese(message) ? message : '数据格式无法识别，请重试。';
  }
  if (error is StateError) {
    return _containsChinese(error.message) ? error.message : fallback;
  }
  return fallback;
}

bool _containsChinese(String value) =>
    RegExp(r'[\u4e00-\u9fff]').hasMatch(value);
