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

    expect(message, contains('高度'));
    expect(message, contains('作品已保存在本机'));
    expect(message, isNot(contains('PGRST204')));
    expect(message, isNot(contains('height')));
  });

  test(
    'legacy free-canvas size constraint is named with an actionable message',
    () {
      final message = userFacingError(
        const PostgrestException(
          message:
              'new row violates check constraint "patterns_grid_size_check"',
          code: '23514',
        ),
      );

      expect(message, contains('29、52、104'));
      expect(message, contains('78×78'));
      expect(message, contains('v0.4.4 云端迁移 SQL'));
    },
  );

  test(
    'size range constraint error says which dimension requires migration',
    () {
      final message = userFacingError(
        const PostgrestException(
          message: 'new row violates check constraint "patterns_width_range"',
          code: '23514',
        ),
      );

      expect(message, contains('宽度'));
      expect(message, contains('256'));
    },
  );

  test('unknown SDK, timeout, and login errors never expose English text', () {
    expect(
      userFacingError(Exception('internal English detail')),
      contains('操作失败'),
    );
    expect(
      userFacingError(TimeoutException('socket timeout')),
      contains('请求超时'),
    );
    expect(
      userFacingError(const AuthException('Invalid login credentials')),
      contains('邮箱或密码不正确'),
    );
  });
}
