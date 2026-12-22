import 'package:flutter/material.dart';
import '../models/subscription_source.dart';

class SourcesTab extends StatelessWidget {
  final List<SubscriptionSource> sources;
  final int totalNodes;
  final int aliveNodes;
  final bool isFetching;
  final String statusMessage;
  final VoidCallback onAggregateAll;
  final VoidCallback onAddSource;
  final VoidCallback onImportText;
  final ValueChanged<SubscriptionSource> onToggleSource;
  final ValueChanged<SubscriptionSource> onDeleteSource;
  final ValueChanged<SubscriptionSource> onRefreshSource;

  const SourcesTab({
    super.key,
    required this.sources,
    required this.totalNodes,
    required this.aliveNodes,
    required this.isFetching,
    required this.statusMessage,
    required this.onAggregateAll,
    required this.onAddSource,
    required this.onImportText,
    required this.onToggleSource,
    required this.onDeleteSource,
    required this.onRefreshSource,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabledCount = sources.where((s) => s.enabled).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          elevation: 0,
          color: cs.primaryContainer.withValues(alpha: 0.45),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.hub_rounded, color: cs.primary, size: 28),
                    const SizedBox(width: 10),
                    Text(
                      'Aggregator 本地聚合',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _StatChip(label: '启用源', value: '$enabledCount/${sources.length}'),
                    const SizedBox(width: 10),
                    _StatChip(label: '总节点', value: '$totalNodes'),
                    const SizedBox(width: 10),
                    _StatChip(label: '可用节点', value: '$aliveNodes'),
                  ],
                ),
                if (statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    statusMessage,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: isFetching ? null : onAggregateAll,
                        icon: isFetching
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.sync_rounded),
                        label: Text(isFetching ? '正在聚合...' : '一键聚合更新'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: onImportText,
                      icon: const Icon(Icons.content_paste_go_rounded),
                      label: const Text('粘贴导入'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '订阅源列表',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            TextButton.icon(
              onPressed: onAddSource,
              icon: const Icon(Icons.add_link_rounded, size: 18),
              label: const Text('添加订阅'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (sources.isEmpty)
          Card(
            elevation: 0,
            color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              child: Column(
                children: [
                  Icon(Icons.cloud_off_rounded, size: 44, color: cs.outline),
                  const SizedBox(height: 12),
                  const Text(
                    '暂无订阅源',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '点击右上角“添加订阅”输入 Clash / V2Ray / Gist 订阅链接，或点击“粘贴导入”直接导入节点。',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
          )
        else
          ...sources.map((src) {
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              elevation: 0,
              color: cs.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            src.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Switch(
                          value: src.enabled,
                          onChanged: (_) => onToggleSource(src),
                        ),
                      ],
                    ),
                    Text(
                      src.url,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${src.nodeCount} 节点',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSecondaryContainer,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (src.lastError != null)
                          Expanded(
                            child: Text(
                              '失败: ${src.lastError}',
                              style: TextStyle(fontSize: 11, color: cs.error),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        else if (src.lastUpdated != null)
                          Expanded(
                            child: Text(
                              '更新: ${_formatTime(src.lastUpdated!)}',
                              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                            ),
                          )
                        else
                          const Spacer(),
                        IconButton(
                          tooltip: '单独刷新',
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          onPressed: isFetching ? null : () => onRefreshSource(src),
                        ),
                        IconButton(
                          tooltip: '删除订阅',
                          icon: Icon(Icons.delete_outline_rounded, size: 20, color: cs.error),
                          onPressed: () => onDeleteSource(src),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  static String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.month}/${dt.day} $hh:$mm';
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;

  const _StatChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: cs.surface.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
