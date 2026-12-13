import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/pattern_record.dart';

abstract interface class PatternRemoteDataSource {
  Future<List<PatternRecord>> fetch({required String userId});
  Future<void> upsert({required PatternRecord record, required String userId});
}

class SupabasePatternRemoteDataSource implements PatternRemoteDataSource {
  SupabasePatternRemoteDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<List<PatternRecord>> fetch({required String userId}) async {
    final rows = await _client
        .from('patterns')
        .select()
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return rows
        .whereType<Map>()
        .map(
          (row) => PatternRecord.fromRemoteJson(Map<String, dynamic>.from(row)),
        )
        .where((record) => record.userId == userId)
        .toList(growable: false);
  }

  @override
  Future<void> upsert({
    required PatternRecord record,
    required String userId,
  }) async {
    await _client
        .from('patterns')
        .upsert(record.toRemoteJson(remoteUserId: userId), onConflict: 'id');
  }
}
