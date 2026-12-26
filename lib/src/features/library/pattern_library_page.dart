import 'package:material_ui/material_ui.dart';

import '../../data/pattern_record.dart';
import '../../data/pattern_repository.dart';
import '../../domain/bead_color.dart';
import '../../services/app_services.dart';
import '../../services/user_facing_error.dart';
import '../../theme.dart';
import '../../widgets/app_notice.dart';
import '../../widgets/glass_surface.dart';
import '../pattern/pattern_page.dart';
import 'pattern_thumbnail.dart';

class PatternLibraryPage extends StatefulWidget {
  const PatternLibraryPage({required this.services, super.key});

  final AppServices services;

  @override
  State<PatternLibraryPage> createState() => _PatternLibraryPageState();
}

class _PatternLibraryPageState extends State<PatternLibraryPage> {
  PatternRepository get _repository => widget.services.patterns;

  String search = '';
  Future<void> _refresh() async {
    if (!widget.services.supabaseConfigured ||
        widget.services.auth.currentUser == null) {
      if (mounted) {
        showAppNotice(context, '登录后才能同步；本地作品仍可继续使用。', kind: NoticeKind.info);
      }
      return;
    }
    try {
      await _repository.sync();
      if (_repository.lastSyncError != null) {
        throw StateError(_repository.lastSyncError!);
      }
      if (mounted) {
        showAppNotice(context, '图纸列表已同步。');
      }
    } catch (error) {
      if (mounted) {
        showAppNotice(
          context,
          '同步失败，可稍后重试：${userFacingError(error, fallback: '请检查网络连接。')}',
          kind: NoticeKind.error,
          action: (label: '重试', onPressed: _refresh),
        );
      }
    }
  }

  Future<void> _rename(PatternRecord record) async {
    final controller = TextEditingController(text: record.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重命名图纸'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 160,
          decoration: const InputDecoration(labelText: '名称'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      await _repository.rename(record.id, name);
    }
  }

  Future<void> _delete(PatternRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除图纸？'),
        content: const Text('删除会在本地隐藏这张图纸；已登录时会把删除状态同步到云端。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _repository.softDelete(record.id);
  }

  @override
  Widget build(BuildContext context) {
    final subtle = PinDouTheme.subtleInk(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('我的作品空间'),
        actions: [
          GlassIconAction(
            tooltip: '同步',
            onPressed: _refresh,
            icon: Icons.sync_rounded,
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _repository,
          builder: (context, _) {
            final all = _repository.visibleRecords;
            final records = all
                .where(
                  (r) => r.name.toLowerCase().contains(
                    search.trim().toLowerCase(),
                  ),
                )
                .toList();
            return RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SyncBanner(
                            signedIn: widget.services.auth.currentUser != null,
                            configured: widget.services.supabaseConfigured,
                            error: _repository.lastSyncError,
                            onRetry: _refresh,
                          ),
                          GlassSurface(
                            radius: 18,
                            child: TextField(
                              decoration: InputDecoration(
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: subtle,
                                ),
                                hintText: '搜索作品名称',
                              ),
                              onChanged: (v) => setState(() => search = v),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              const PerlerBeadSwatch(
                                color: PinDouTheme.leaf,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '图纸 · ${records.length} 件',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (records.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                        child: GlassSurface(
                          radius: 24,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 34,
                            ),
                            child: Column(
                              children: [
                                const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    PerlerBeadSwatch(
                                      color: PinDouTheme.forest,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    PerlerBeadSwatch(
                                      color: PinDouTheme.amber,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    PerlerBeadSwatch(
                                      color: PinDouTheme.coral,
                                      size: 20,
                                      elevated: true,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  all.isEmpty
                                      ? '完成第一张图纸后，会自动保存在这里。'
                                      : '没有找到匹配的图纸',
                                  style: TextStyle(
                                    color: subtle,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 96),
                      sliver: SliverLayoutBuilder(
                        builder: (_, constraints) => SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount:
                                    (constraints.crossAxisExtent ~/ 175).clamp(
                                      2,
                                      6,
                                    ),
                                mainAxisExtent: 234,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 12,
                              ),
                          delegate: SliverChildBuilderDelegate((context, i) {
                            final record = records[i];
                            return _PatternCard(
                              key: ValueKey(record.id),
                              record: record,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      SavedPatternPage(record: record),
                                ),
                              ),
                              onRename: () => _rename(record),
                              onDelete: () => _delete(record),
                            );
                          }, childCount: records.length),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SyncBanner extends StatelessWidget {
  const _SyncBanner({
    required this.signedIn,
    required this.configured,
    required this.error,
    required this.onRetry,
  });

  final bool signedIn;
  final bool configured;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    final String text;
    final Color color;
    final IconData icon;
    if (error != null) {
      text = error!;
      color = PinDouTheme.coral;
      icon = Icons.cloud_off_rounded;
    } else if (signedIn && configured) {
      text = '已登录 · 下拉刷新同步图纸数据';
      color = dark ? Theme.of(context).colorScheme.primary : PinDouTheme.forest;
      icon = Icons.cloud_done_rounded;
    } else if (signedIn) {
      text = '本地模式 · 配置 Supabase 后可同步';
      color = subtle;
      icon = Icons.cloud_off_rounded;
    } else {
      text = '未登录 · 仅保存在本机';
      color = subtle;
      icon = Icons.phone_android_rounded;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        radius: 18,
        tint: color.withValues(alpha: .12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              if (error != null)
                TextButton(onPressed: onRetry, child: const Text('重试')),
            ],
          ),
        ),
      ),
    );
  }
}

class _PatternCard extends StatelessWidget {
  const _PatternCard({
    super.key,
    required this.record,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  final PatternRecord record;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    final status = _status(context, record);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: dark ? const Color(0x36000000) : const Color(0x102E241C),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: dark
                ? Colors.white.withValues(alpha: .14)
                : Colors.white.withValues(alpha: .92),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF171513)
                          : const Color(0xFFF2EFE8),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: PatternThumbnail(record: record),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 2, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        record.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: '管理作品',
                      iconSize: 19,
                      padding: EdgeInsets.zero,
                      onSelected: (v) =>
                          v == 'rename' ? onRename() : onDelete(),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('重命名')),
                        PopupMenuItem(value: 'delete', child: Text('删除')),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 10, 5),
                child: Text(
                  '${record.width}×${record.height} · ${record.colorCounts.length} 色 · ${record.beadCount} 颗',
                  style: TextStyle(fontSize: 11.5, color: subtle),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 10, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _StatusChip(label: status.$1, color: status.$2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  (String, Color) _status(BuildContext context, PatternRecord record) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (record.syncStatus == PatternSyncStatus.failed) {
      return ('同步失败', PinDouTheme.coral);
    }
    if (record.syncStatus == PatternSyncStatus.pending) {
      return ('待同步', PinDouTheme.coral);
    }
    if (record.syncStatus == PatternSyncStatus.synced) {
      return (
        '已同步',
        dark ? Theme.of(context).colorScheme.primary : PinDouTheme.forest,
      );
    }
    return ('仅本地', PinDouTheme.subtleInk(context));
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          color: color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class SavedPatternPage extends StatefulWidget {
  const SavedPatternPage({required this.record, super.key});

  final PatternRecord record;

  @override
  State<SavedPatternPage> createState() => _SavedPatternPageState();
}

class _SavedPatternPageState extends State<SavedPatternPage> {
  final Future<BeadPalette> _paletteFuture = BeadPalette.load();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final subtle = PinDouTheme.subtleInk(context);
    return StudioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(widget.record.name)),
        body: FutureBuilder<BeadPalette>(
          future: _paletteFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  '色卡载入失败：${userFacingError(snapshot.error!, fallback: '请重启应用后重试。')}',
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (widget.record.width < 1 ||
                widget.record.height < 1 ||
                widget.record.cells.length !=
                    widget.record.width * widget.record.height) {
              return const Center(child: Text('这张图纸的格子数据不完整。'));
            }
            final sheet = widget.record.toSheet(snapshot.data!);
            final entries = widget.record.colorCounts.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            final byCode = {
              for (final color in snapshot.data!.colors) color.code: color,
            };
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                GlassSurface(
                  radius: 18,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        const PerlerBeadSwatch(
                          color: PinDouTheme.forest,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${sheet.width}×${sheet.height} · ${sheet.beadCount} 颗 · ${sheet.inventory.length} 种颜色',
                            style: TextStyle(
                              color: subtle,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: SizedBox(
                      height: 460,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: PatternViewer(sheet: sheet),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const PerlerBeadSwatch(
                      color: PinDouTheme.coral,
                      size: 16,
                      elevated: true,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '用量清单',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final entry in entries) ...[
                  Builder(
                    builder: (_) {
                      final bead = byCode[entry.key];
                      final swatchColor = bead?.color ?? Colors.grey;
                      return Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PerlerBeadSwatch(color: swatchColor, size: 28),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: swatchColor.withValues(alpha: .16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: dark
                                        ? theme.colorScheme.onSurface
                                        : PinDouTheme.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          title: Text(
                            'MARD ${entry.key}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: bead == null
                              ? null
                              : Text(
                                  '${bead.series} 系 · ${bead.hex}',
                                  style: TextStyle(color: subtle),
                                ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (dark
                                          ? theme.colorScheme.primary
                                          : PinDouTheme.forest)
                                      .withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${entry.value} 颗',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: dark
                                    ? theme.colorScheme.primary
                                    : PinDouTheme.forest,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
