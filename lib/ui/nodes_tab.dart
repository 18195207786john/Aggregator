import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/proxy_node.dart';

class NodesTab extends StatefulWidget {
  final List<ProxyNode> nodes;
  final bool isTesting;
  final int testDone;
  final int testTotal;
  final VoidCallback onTestAll;
  final VoidCallback onRemoveDead;
  final VoidCallback onToggleSelectAll;
  final ValueChanged<ProxyNode> onToggleNode;
  final VoidCallback onClearAll;

  const NodesTab({
    super.key,
    required this.nodes,
    required this.isTesting,
    required this.testDone,
    required this.testTotal,
    required this.onTestAll,
    required this.onRemoveDead,
    required this.onToggleSelectAll,
    required this.onToggleNode,
    required this.onClearAll,
  });

  @override
  State<NodesTab> createState() => _NodesTabState();
}

class _NodesTabState extends State<NodesTab> {
  String _search = '';
  ProxyProtocol? _protocolFilter;
  bool _onlyAlive = false;
  bool _sortByLatency = true;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final filtered = widget.nodes.where((n) {
      if (_protocolFilter != null && n.protocol != _protocolFilter) return false;
      if (_onlyAlive && !n.isAlive) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        if (!n.name.toLowerCase().contains(q) &&
            !n.server.toLowerCase().contains(q) &&
            !n.sourceName.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    if (_sortByLatency) {
      filtered.sort((a, b) {
        final la = a.latencyMs;
        final lb = b.latencyMs;
        if (la != null && la >= 0 && lb != null && lb >= 0) {
          return la.compareTo(lb);
        }
        if (la != null && la >= 0) return -1;
        if (lb != null && lb >= 0) return 1;
        if (la == null && lb == -1) return -1;
        if (la == -1 && lb == null) return 1;
        return 0;
      });
    }

    final availableProtocols = widget.nodes.map((e) => e.protocol).toSet().toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: TextField(
            decoration: InputDecoration(
              hintText: '搜索节点名称、域名或来源...',
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              filled: true,
              fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (v) => setState(() => _search = v.trim()),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              FilterChip(
                label: const Text('仅可用'),
                selected: _onlyAlive,
                onSelected: (v) => setState(() => _onlyAlive = v),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('延迟排序'),
                selected: _sortByLatency,
                onSelected: (v) => setState(() => _sortByLatency = v),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('全部协议'),
                selected: _protocolFilter == null,
                onSelected: (_) => setState(() => _protocolFilter = null),
              ),
              ...availableProtocols.map((p) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(p.label),
                      selected: _protocolFilter == p,
                      onSelected: (_) => setState(
                        () => _protocolFilter = _protocolFilter == p ? null : p,
                      ),
                    ),
                  )),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: widget.isTesting || widget.nodes.isEmpty ? null : widget.onTestAll,
                icon: const Icon(Icons.speed_rounded, size: 18),
                label: Text(
                  widget.isTesting
                      ? '测速 ${widget.testDone}/${widget.testTotal}'
                      : '一键测速',
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: widget.nodes.any((n) => n.latencyMs == -1)
                    ? widget.onRemoveDead
                    : null,
                icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                label: const Text('清理失效'),
              ),
              const Spacer(),
              IconButton(
                tooltip: '全选 / 取消全选',
                onPressed: widget.nodes.isEmpty ? null : widget.onToggleSelectAll,
                icon: const Icon(Icons.select_all_rounded),
              ),
              IconButton(
                tooltip: '清空节点',
                onPressed: widget.nodes.isEmpty ? null : widget.onClearAll,
                icon: Icon(Icons.delete_sweep_rounded, color: cs.error),
              ),
            ],
          ),
        ),
        if (widget.isTesting && widget.testTotal > 0)
          LinearProgressIndicator(
            value: widget.testDone / widget.testTotal,
            minHeight: 3,
          ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    widget.nodes.isEmpty ? '暂无节点，请先在“订阅源”聚合或导入' : '没有匹配的节点',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: filtered.length,
                  itemBuilder: (context, idx) {
                    final node = filtered[idx];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      elevation: 0,
                      color: cs.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: cs.outlineVariant.withValues(alpha: 0.45),
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        leading: Checkbox(
                          value: node.selected,
                          onChanged: (_) => widget.onToggleNode(node),
                        ),
                        title: Text(
                          node.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${node.protocol.label} · ${node.server}:${node.port} · ${node.sourceName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                        trailing: _LatencyBadge(latencyMs: node.latencyMs),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: node.rawUri));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('已复制节点: ${node.name}'),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _LatencyBadge extends StatelessWidget {
  final int? latencyMs;

  const _LatencyBadge({required this.latencyMs});

  @override
  Widget build(BuildContext context) {
    String text;
    Color bg;
    Color fg;

    if (latencyMs == null) {
      text = '未测';
      bg = Colors.grey.withValues(alpha: 0.16);
      fg = Colors.grey.shade700;
    } else if (latencyMs! < 0) {
      text = '超时';
      bg = Colors.red.withValues(alpha: 0.15);
      fg = Colors.red.shade700;
    } else if (latencyMs! < 180) {
      text = '${latencyMs}ms';
      bg = Colors.green.withValues(alpha: 0.16);
      fg = Colors.green.shade800;
    } else if (latencyMs! < 450) {
      text = '${latencyMs}ms';
      bg = Colors.orange.withValues(alpha: 0.16);
      fg = Colors.orange.shade800;
    } else {
      text = '${latencyMs}ms';
      bg = Colors.deepOrange.withValues(alpha: 0.16);
      fg = Colors.deepOrange.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
