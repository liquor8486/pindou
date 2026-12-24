import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Converts implementation/network errors to short Chinese UI text.
/// Raw SDK messages can contain English, schema internals, or transport data.
String userFacingError(
  Object error, {
  String fallback = '操作失败，请稍后重试。',
}) {
  if (error is PostgrestException) {
    switch (error.code) {
      case 'PGRST204':
      case '42703':
        return '云端图纸数据结构缺少必要字段（如高度），作品已保存在本机；请升级云端数据库后重试同步。';
      case 'PGRST205':
      case '42P01':
        return '云端图纸表尚未就绪，作品已保存在本机；请完成数据库升级后重试同步。';
      case '42501':
        return '云端拒绝了本次操作，请检查账号权限后重试。';
      case '23505':
        return '云端已有相同记录，请刷新图纸列表后重试。';
      case '23514':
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
