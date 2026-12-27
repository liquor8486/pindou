import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/pattern_record.dart';
import '../../services/app_services.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';
import '../library/pattern_library_page.dart';
import '../library/pattern_thumbnail.dart';

class CommunityPage extends StatefulWidget {
  const CommunityPage({
    required this.services,
    required this.onAccount,
    super.key,
  });

  final AppServices services;
  final VoidCallback onAccount;

  @override
  State<CommunityPage> createState() => _CommunityState();
}

class _CommunityState extends State<CommunityPage> {
  bool mine = false, busy = false;
  late Future<List<PatternRecord>> feed = load();
  SupabaseClient get client => widget.services.auth.client!;

  Future<List<PatternRecord>> load() async {
    if (!widget.services.supabaseConfigured) return [];
    var query = client
        .from('community_patterns')
        .select('id,user_id,name,width,height,cells,created_at');
    if (mine) {
      final id = widget.services.auth.currentUser?.id;
      if (id == null) return [];
      query = query.eq('user_id', id);
    }
    final rows = await query.order('created_at', ascending: false).limit(48);
    return rows.map((r) {
      final counts = <String, int>{};
      for (final c in (r['cells'] as List).whereType<String>()) {
        counts.update(c, (n) => n + 1, ifAbsent: () => 1);
      }
      return PatternRecord.fromRemoteJson({
        ...r,
        'updated_at': r['created_at'],
        'color_counts': counts,
      });
    }).toList();
  }

  Future<void> refresh() async {
    final next = load();
    setState(() => feed = next);
    // The FutureBuilder owns the visible loading/error state. Pull-to-refresh
    // should finish quietly instead of stacking a floating success notice.
    try {
      await next;
    } catch (_) {
      // The inline error card offers a retry action.
    }
  }

  Future<void> publish() async {
    final uid = widget.services.auth.currentUser?.id;
    if (uid == null) {
      widget.onAccount();
      return;
    }
    final records = widget.services.patterns.visibleRecords
        .where((r) => r.beadCount > 0 && r.cells.length == r.width * r.height)
        .toList();
    if (records.isEmpty) {
      showAppNotice(context, '先制作并保存一张图纸，再来发布。', kind: NoticeKind.info);
      return;
    }
    final record = await showModalBottomSheet<PatternRecord>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                '选择要公开的作品',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text('只分享这一张图纸的名称、尺寸和色格，不上传原照片。'),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: records.length,
                itemBuilder: (_, i) => ListTile(
                  leading: PatternThumbnail(record: records[i]),
                  title: Text(records[i].name),
                  subtitle: Text(
                    '${records[i].width}×${records[i].height} · ${records[i].beadCount} 颗',
                  ),
                  onTap: () => Navigator.pop(ctx, records[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (record == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('公开这张作品？'),
        content: Text('「${record.name}」将对所有人可见。请只发布你有权分享的图纸；之后可以撤回。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认公开'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || widget.services.auth.currentUser?.id != uid) {
      return;
    }
    await mutate(
      () => client.from('community_patterns').insert({
        'name': record.name,
        'width': record.width,
        'height': record.height,
        'cells': record.cells,
      }),
      '作品已发布',
    );
  }

  Future<void> mutate(Future<void> Function() op, String message) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await op();
      if (mounted) {
        await refresh();
        if (mounted) showAppNotice(context, message);
      }
    } catch (_) {
      if (mounted) {
        showAppNotice(
          context,
          '社区操作失败，请检查连接和社区服务配置后重试。',
          kind: NoticeKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('作品广场')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                18,
                8,
                18,
                96 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: dark
                          ? const [Color(0xDD25211E), Color(0xCC281F1B)]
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
                          : Colors.white.withValues(alpha: .95),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: dark
                            ? const Color(0x36000000)
                            : const Color(0x102E241C),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            PerlerBeadSwatch(
                              color: PinDouTheme.forest,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            PerlerBeadSwatch(
                              color: PinDouTheme.amber,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            PerlerBeadSwatch(
                              color: PinDouTheme.coral,
                              size: 16,
                              elevated: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '把拼好的灵感分享给大家',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '私人图纸不会自动公开。',
                          style: TextStyle(color: subtle, fontSize: 13.5),
                        ),
                        const SizedBox(height: 16),
                        GlassAction(
                          icon: Icons.add_rounded,
                          label: '发布作品',
                          accent: dark ? null : PinDouTheme.forest,
                          onTap: busy ? null : publish,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final option in [false, true])
                      ChoiceChip(
                        label: Text(option ? '我的发布' : '最近作品'),
                        selected: mine == option,
                        onSelected: (_) async {
                          mine = option;
                          await refresh();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                FutureBuilder<List<PatternRecord>>(
                  future: feed,
                  builder: (context, s) {
                    if (!widget.services.supabaseConfigured) {
                      return GlassSurface(
                        radius: 22,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: PinDouTheme.slate.withValues(alpha: .16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.cloud_off_rounded,
                              color: PinDouTheme.slate,
                              size: 20,
                            ),
                          ),
                          title: const Text(
                            '社区尚未连接',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '本地创作和作品空间仍可使用。',
                            style: TextStyle(color: subtle),
                          ),
                        ),
                      );
                    }
                    if (s.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (s.hasError) {
                      return GlassSurface(
                        radius: 22,
                        child: ListTile(
                          title: const Text('暂时无法载入作品'),
                          trailing: TextButton(
                            onPressed: refresh,
                            child: const Text('重试'),
                          ),
                        ),
                      );
                    }
                    final rows = s.data ?? [];
                    if (rows.isEmpty) {
                      return GlassSurface(
                        radius: 22,
                        child: ListTile(
                          title: Text(mine ? '还没有公开的作品' : '还没有人发布作品'),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final r in rows) ...[
                          Card(
                            margin: EdgeInsets.zero,
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                InkWell(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          SavedPatternPage(record: r),
                                    ),
                                  ),
                                  child: Container(
                                    height: 158,
                                    margin: const EdgeInsets.fromLTRB(
                                      10,
                                      10,
                                      10,
                                      0,
                                    ),
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: dark
                                          ? const Color(0xFF171513)
                                          : const Color(0xFFF2EFE8),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: PatternThumbnail(record: r),
                                  ),
                                ),
                                ListTile(
                                  title: Text(
                                    r.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${r.width}×${r.height} · ${r.colorCounts.length} 色 · ${r.beadCount} 颗',
                                    style: TextStyle(color: subtle),
                                  ),
                                  trailing:
                                      r.userId !=
                                          widget.services.auth.currentUser?.id
                                      ? null
                                      : TextButton(
                                          onPressed: busy
                                              ? null
                                              : () async {
                                                  final ok = await showDialog<bool>(
                                                    context: context,
                                                    builder: (ctx) =>
                                                        AlertDialog(
                                                          title: const Text(
                                                            '撤回公开作品？',
                                                          ),
                                                          content: const Text(
                                                            '私人空间中的原作品不会删除。',
                                                          ),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                    ctx,
                                                                  ),
                                                              child: const Text(
                                                                '取消',
                                                              ),
                                                            ),
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                    ctx,
                                                                    true,
                                                                  ),
                                                              child: const Text(
                                                                '撤回',
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                  );
                                                  if (ok == true && mounted) {
                                                    await mutate(
                                                      () => client
                                                          .from(
                                                            'community_patterns',
                                                          )
                                                          .delete()
                                                          .eq('id', r.id),
                                                      '作品已撤回',
                                                    );
                                                  }
                                                },
                                          child: const Text('撤回'),
                                        ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
