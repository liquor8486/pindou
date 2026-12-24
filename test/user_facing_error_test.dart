import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pindou/src/services/user_facing_error.dart';

void main() {
  test('missing rectangular cloud column is explained in Chinese', () {
    final message = userFacingError(
      const PostgrestException(
        message: "Could not find the 'height' column of 'patterns'",
        code: 'PGRST204',
      ),
    );

    expect(message, contains('云端图纸数据结构'));
    expect(message, contains('作品已保存在本机'));
    expect(message, isNot(contains('PGRST204')));
    expect(message, isNot(contains('height')));
  });

  test('unknown SDK, timeout, and login errors never expose English text', () {
    expect(userFacingError(Exception('internal English detail')), contains('操作失败'));
    expect(userFacingError(TimeoutException('socket timeout')), contains('请求超时'));
    expect(
      userFacingError(const AuthException('Invalid login credentials')),
      contains('邮箱或密码不正确'),
    );
  });
}
